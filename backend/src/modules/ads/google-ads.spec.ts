import { GoogleAdsPatch, googleAdsForApp, mergeGoogleAds, readGoogleAds, sharedUnit } from './google-ads';

const ID = (n: number) => `ca-app-pub-1234567890123456/000000000${n}`;
const places = { postsGap: 8, tournamentList: true, ownAppOpen: false };

describe('google ads', () => {
  it('is off, and in test mode, until the SuperAdmin says otherwise', () => {
    const g = readGoogleAds({});
    expect([g.on, g.test]).toEqual([false, true]);
    expect(g.banner_off).toContain('chat');
    expect(googleAdsForApp(g, places)).toBeNull();
  });

  it('sends only kinds that are on and have an id', () => {
    let g = mergeGoogleAds(readGoogleAds({}), { on: true, test: false, units: { banner: { id: ID(1) }, native: { id: ID(2) } } });
    g = mergeGoogleAds(g, { units: { native: { on: false } } });
    expect(g.units.native).toEqual({ id: ID(2), on: false });
    expect(googleAdsForApp(g, places)?.units).toEqual({
      banner: ID(1), native: null, interstitial: null, rewarded: null, rewarded_interstitial: null, app_open: null,
    });
  });

  it('needs no ids in test mode, and leaves the start to an own ad', () => {
    const g = mergeGoogleAds(readGoogleAds({}), { on: true });
    expect(googleAdsForApp(g, places)?.units.app_open).toBe('');
    expect(googleAdsForApp(g, { ...places, ownAppOpen: true })?.units.app_open).toBeNull();
  });

  it('explains a wrong id', () => {
    const say = (id: string) => {
      const r = GoogleAdsPatch.safeParse({ units: { banner: { id } } });
      return r.success ? 'ok' : r.error.issues[0].message;
    };
    expect(say(` ${ID(1)} `)).toBe('ok');
    expect(say('')).toBe('ok');
    expect(say('ca-app-pub-1234567890123456~0000000001')).toContain('app ID');
    expect(say('banner')).toContain('does not look like');
  });

  it('finds an id used for two kinds, and refuses an ad after every screen', () => {
    const g = mergeGoogleAds(readGoogleAds({}), { units: { banner: { id: ID(1) }, app_open: { id: ID(1) } } });
    expect(sharedUnit(g)).toEqual(['banner', 'app_open']);
    expect(sharedUnit(readGoogleAds({}))).toBeNull();
    expect(GoogleAdsPatch.safeParse({ every_screens: 1 }).success).toBe(false);
  });
});
