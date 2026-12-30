export interface CreateTournamentInput {
  organizerId: string;
  title: string;
  rules?: string;
  description?: string;
  coverUrl?: string;
  numDays: number;
  scheduleType: 'every_day' | 'alternate_days';
  pigeonCount: number;
  flyTime: string; // HH:MM
  endTime: string; // HH:MM
  startDate: string; // YYYY-MM-DD
  organizerContact?: string;
  /** Only its organizer sees it, until the SuperAdmin has looked. */
  hidden?: boolean;
}

/** Who writes: the organizer, or the SuperAdmin in the panel (any day that has begun). */
export interface FlightActor {
  id: string;
  admin: boolean;
}

export interface UpdateTournamentInput {
  title?: string;
  rules?: string;
  coverUrl?: string;
  pigeonCount?: number;
  endTime?: string; // HH:MM
  organizerContact?: string;
  hide?: boolean;
  // Schedule-affecting — only applied when `regenerateDays` is true (before start):
  regenerateDays: boolean;
  numDays?: number;
  scheduleType?: 'every_day' | 'alternate_days';
  flyTime?: string; // HH:MM
  startDate?: string; // YYYY-MM-DD
}

export interface AddParticipantInput {
  tournamentId: string;
  name: string;
  photoUrl?: string;
  contactNo?: string;
  phone?: string;
  address?: string;
}

/** Undefined leaves a field alone, null clears it. */
export interface UpdateParticipantInput {
  name?: string;
  photoUrl?: string | null;
  contactNo?: string | null;
  phone?: string | null;
  address?: string | null;
}

export interface RecordFlightInput {
  tournamentId: string;
  participantId: string;
  dayId: string;
  pigeonName: string;
  landingTime: Date;
  by: FlightActor;
}

/** Several landings of one participant on one day. */
export interface RecordFlightsInput {
  tournamentId: string;
  participantId: string;
  dayId: string;
  landings: { pigeonName: string; landingTime: Date }[];
}

export interface UpdateFlightInput {
  tournamentId: string;
  participantId: string;
  flightId: string;
  pigeonName?: string;
  landingTime?: Date;
  by: FlightActor;
}

export interface TournamentSummary {
  id: string;
  organizerId: string;
  pigeonCount: number;
  status: string;
  startDate: Date;
  /** The organizer's: days begin and end by their clock. */
  timezone: string;
}

export interface ITournamentRepository {
  create(input: CreateTournamentInput): Promise<string>; // returns id
  update(id: string, input: UpdateTournamentInput): Promise<void>;
  softDelete(id: string): Promise<void>;
  findSummary(id: string): Promise<TournamentSummary | null>;
  findDetail(id: string, viewerId: string): Promise<any | null>;
  list(
    tab: 'all' | 'following' | 'mine' | 'upcoming' | 'ongoing' | 'past',
    userId: string,
    cursor: string | null,
    limit: number,
  ): Promise<any[]>;
  byOrganizer(organizerId: string, viewerId: string, limit: number): Promise<any[]>;
  addParticipant(input: AddParticipantInput): Promise<any>;
  /** False when the tournament has no such participant. */
  updateParticipant(tournamentId: string, participantId: string, input: UpdateParticipantInput): Promise<boolean>;
  removeParticipant(tournamentId: string, participantId: string): Promise<boolean>;
  /** Moves the release of every day and counts all flight times again. Throws when a landing would be before it. */
  changeFlyTime(id: string, flyTime: string): Promise<void>;
  /** Adds days at the end, or takes empty ones off. Throws when a day to remove has landings. */
  changeNumDays(id: string, numDays: number): Promise<void>;
  /** Atomic: cap-check + insert flight + recompute day/overall stats + positions. Throws PigeonCapExceededError. */
  recordFlight(input: RecordFlightInput): Promise<any>;
  /** Same, in one go and for any day that has begun (bots catching up). */
  recordFlights(input: RecordFlightsInput): Promise<void>;
  updateFlight(input: UpdateFlightInput): Promise<any>;
  deleteFlight(tournamentId: string, participantId: string, flightId: string, by: FlightActor): Promise<void>;
  standings(tournamentId: string): Promise<any[]>;
  participantDays(tournamentId: string, participantId: string): Promise<any>;
  toggleFollow(tournamentId: string, userId: string, follow: boolean): Promise<void>;
  toggleLike(tournamentId: string, userId: string, like: boolean): Promise<void>;
  recordView(tournamentId: string, userId: string): Promise<void>;
}

export const TOURNAMENT_REPOSITORY = Symbol('TOURNAMENT_REPOSITORY');
