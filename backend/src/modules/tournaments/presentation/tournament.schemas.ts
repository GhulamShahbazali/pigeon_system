import { z } from 'zod';
import { mediaUrl } from '../../../shared/validation/media-url';

const hhmm = z.string().regex(/^\d{2}:\d{2}$/, 'HH:MM');
const ymd = z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'YYYY-MM-DD');

export const CreateTournamentSchema = z.object({
  title: z.string().min(1).max(120),
  rules: z.string().max(5000).optional(),
  description: z.string().max(5000).optional(),
  cover_url: mediaUrl().optional(),
  num_days: z.coerce.number().int().min(1).max(31),
  schedule_type: z.enum(['every_day', 'alternate_days']),
  pigeon_count: z.coerce.number().int().min(1).max(1000),
  fly_time: hhmm,
  end_time: hhmm,
  start_date: ymd,
  organizer_contact: z.string().max(40).optional(),
});
export type CreateTournamentDto = z.infer<typeof CreateTournamentSchema>;

// All fields optional — the organizer may change any subset. Schedule-affecting
// fields (num_days/schedule_type/fly_time/start_date) are only honored before
// the tournament has started (enforced in the use case).
export const UpdateTournamentSchema = CreateTournamentSchema.partial();
export type UpdateTournamentDto = z.infer<typeof UpdateTournamentSchema>;

export const AddParticipantSchema = z.object({
  name: z.string().min(1).max(80),
  photo_url: mediaUrl().optional(),
  contact_no: z.string().max(40).optional(),
  phone: z.string().max(40).optional(),
  address: z.string().max(200).optional(),
});
export type AddParticipantDto = z.infer<typeof AddParticipantSchema>;

// null clears an optional field.
export const UpdateParticipantSchema = z.object({
  name: z.string().min(1).max(80).optional(),
  photo_url: mediaUrl().nullable().optional(),
  contact_no: z.string().max(40).nullable().optional(),
  phone: z.string().max(40).nullable().optional(),
  address: z.string().max(200).nullable().optional(),
});
export type UpdateParticipantDto = z.infer<typeof UpdateParticipantSchema>;

export const RecordFlightSchema = z.object({
  day_id: z.string().uuid(),
  pigeon_name: z.string().min(1).max(80),
  landing_time: z.string().datetime(),
});
export type RecordFlightDto = z.infer<typeof RecordFlightSchema>;

export const UpdateFlightSchema = z.object({
  pigeon_name: z.string().min(1).max(80).optional(),
  landing_time: z.string().datetime().optional(),
});
export type UpdateFlightDto = z.infer<typeof UpdateFlightSchema>;

export const ListQuerySchema = z.object({
  tab: z.enum(['all', 'following', 'mine', 'upcoming', 'ongoing', 'past']).default('ongoing'),
  cursor: z.string().optional(),
  limit: z.coerce.number().int().min(1).max(50).default(20),
});
export type ListQueryDto = z.infer<typeof ListQuerySchema>;
