export interface PushPreferences {
  pushEnabled: boolean;
  notifyNewFollower: boolean;
  notifyLikes: boolean;
  notifyFollowedTournament: boolean;
  notifyLiveRecord: boolean;
  notifyMessages: boolean;
}

/** The settings switch that governs each notification type; types without one follow the master switch only. */
const SWITCH_FOR: Record<string, keyof PushPreferences> = {
  new_follower: 'notifyNewFollower',
  content_like: 'notifyLikes',
  tournament_created: 'notifyFollowedTournament',
  participant_added: 'notifyFollowedTournament',
  tournament_day_results: 'notifyFollowedTournament',
  record_live_started: 'notifyLiveRecord',
  message_request: 'notifyMessages',
};

/** Whether a push of [type] may go out. No saved preferences means everything is on. */
export function allowsPush(type: string, prefs: PushPreferences | null): boolean {
  if (!prefs) return true;
  if (!prefs.pushEnabled) return false;
  const key = SWITCH_FOR[type];
  return key ? prefs[key] : true;
}
