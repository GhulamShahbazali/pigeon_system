import { coverPhoto, pigeonPhoto, RACING_PHOTO_IDS } from './pigeon-photos';

const isRacing = (url: string) => RACING_PHOTO_IDS.some((id) => url.includes(id));

describe.each([['posts', pigeonPhoto], ['covers', coverPhoto]])('photos for %s', (_name, photo) => {
  const urls = Array.from({ length: 20000 }, () => photo());

  it('are about 5% racing, the rest desi', () => {
    const share = urls.filter(isRacing).length / urls.length;
    expect(share).toBeGreaterThan(0.04);
    expect(share).toBeLessThan(0.06);
  });

  it('do not repeat right away', () => {
    expect(urls.some((u, i) => urls.slice(Math.max(0, i - 5), i).includes(u))).toBe(false);
  });
});
