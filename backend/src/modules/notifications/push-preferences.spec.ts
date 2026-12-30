import { allowsPush, PushPreferences } from './push-preferences';

const allOn: PushPreferences = {
  pushEnabled: true,
  notifyNewFollower: true,
  notifyLikes: true,
  notifyFollowedTournament: true,
  notifyLiveRecord: true,
  notifyMessages: true,
};

describe('allowsPush', () => {
  it('sends everything when the user never saved preferences', () => {
    expect(allowsPush('content_like', null)).toBe(true);
  });

  it('sends nothing when the master switch is off', () => {
    expect(allowsPush('content_like', { ...allOn, pushEnabled: false })).toBe(false);
    expect(allowsPush('post_created', { ...allOn, pushEnabled: false })).toBe(false);
  });

  it.each([
    ['new_follower', 'notifyNewFollower'],
    ['content_like', 'notifyLikes'],
    ['tournament_day_results', 'notifyFollowedTournament'],
    ['record_live_started', 'notifyLiveRecord'],
    ['message_request', 'notifyMessages'],
  ] as const)('%s follows %s only', (type, key) => {
    expect(allowsPush(type, { ...allOn, [key]: false })).toBe(false);
    expect(allowsPush('post_created', { ...allOn, [key]: false })).toBe(true);
    expect(allowsPush(type, allOn)).toBe(true);
  });
});
