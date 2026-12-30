import { Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../../../shared/auth/decorators';
import { ZodValidationPipe } from '../../../shared/pipes/zod-validation.pipe';
import { count, oneOf } from '../../../shared/validation/query';
import { mediaUrl } from '../../../shared/validation/media-url';
import {
  AddParticipantSchema,
  CreateTournamentSchema,
  UpdateParticipantSchema,
  type AddParticipantDto,
  type UpdateParticipantDto,
} from '../presentation/tournament.schemas';
import {
  AdminTournamentsService,
  TOURNAMENT_ACTIONS,
  TournamentAction,
  TournamentFilter,
} from './admin-tournaments.service';

const time = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'write it like 14:30');
const name = z.string().trim().min(1).max(80);

const EditSchema = CreateTournamentSchema.extend({
  fly_time: time,
  end_time: time,
  description: z.string().max(5000).nullable(),
  rules: z.string().max(5000).nullable(),
  cover_url: mediaUrl().nullable(),
  organizer_contact: z.string().max(40).nullable(),
}).partial();
const AddLandingSchema = z.object({ day_id: z.string().uuid(), pigeon_name: name, time });
const EditLandingSchema = z.object({ pigeon_name: name, time }).partial();
const ActionSchema = z.object({ note: z.string().trim().max(500).optional() }).default({});

@Roles('superadmin')
@Controller('admin/tournaments')
export class AdminTournamentsController {
  constructor(private readonly svc: AdminTournamentsService) {}

  @Get()
  list(
    @Query('filter') f?: string,
    @Query('q') q?: string,
    @Query('organizer') organizer?: string,
    @Query('offset') o?: string,
    @Query('limit') l?: string,
  ) {
    return this.svc.list({
      filter: oneOf<TournamentFilter>(f, ['all', 'people', 'bots', 'running', 'coming', 'finished', 'deleted'], 'all'),
      q: q?.trim() || undefined,
      organizerId: organizer || undefined,
      offset: count(o, 0, 1e6),
      limit: count(l, 30, 100),
    });
  }

  @Get(':id')
  detail(@Param('id', ParseUUIDPipe) id: string) {
    return this.svc.detail(id);
  }

  @Get(':id/days/:dayId')
  async day(@Param('id', ParseUUIDPipe) id: string, @Param('dayId', ParseUUIDPipe) dayId: string) {
    return { data: await this.svc.day(id, dayId) };
  }

  @Patch(':id')
  @HttpCode(204)
  edit(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(EditSchema)) b: z.infer<typeof EditSchema>,
  ) {
    return this.svc.edit(a.id, id, {
      title: b.title,
      description: b.description,
      rules: b.rules,
      coverUrl: b.cover_url,
      organizerContact: b.organizer_contact,
      pigeonCount: b.pigeon_count,
      flyTime: b.fly_time,
      endTime: b.end_time,
      startDate: b.start_date,
      numDays: b.num_days,
      scheduleType: b.schedule_type,
    });
  }

  @Delete(':id')
  @HttpCode(204)
  remove(@CurrentUser() a: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.svc.act(a.id, id, 'delete');
  }

  @Post(':id/actions/:action')
  @HttpCode(204)
  act(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('action', new ZodValidationPipe(z.enum(TOURNAMENT_ACTIONS))) action: TournamentAction,
    @Body(new ZodValidationPipe(ActionSchema)) b: z.infer<typeof ActionSchema>,
  ) {
    return this.svc.act(a.id, id, action, b.note);
  }

  @Post(':id/changes/:cid/undo')
  @HttpCode(204)
  undo(@CurrentUser() a: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Param('cid', ParseUUIDPipe) cid: string) {
    return this.svc.undo(a.id, id, cid);
  }

  // ---- lofts ----

  @Post(':id/participants')
  addLoft(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(AddParticipantSchema)) b: AddParticipantDto,
  ) {
    return this.svc.addLoft(a.id, {
      tournamentId: id,
      name: b.name,
      photoUrl: b.photo_url,
      contactNo: b.contact_no,
      phone: b.phone,
      address: b.address,
    });
  }

  @Patch(':id/participants/:pid')
  @HttpCode(204)
  editLoft(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('pid', ParseUUIDPipe) pid: string,
    @Body(new ZodValidationPipe(UpdateParticipantSchema)) b: UpdateParticipantDto,
  ) {
    return this.svc.editLoft(a.id, id, pid, {
      name: b.name,
      photoUrl: b.photo_url,
      contactNo: b.contact_no,
      phone: b.phone,
      address: b.address,
    });
  }

  @Delete(':id/participants/:pid')
  @HttpCode(204)
  removeLoft(@CurrentUser() a: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Param('pid', ParseUUIDPipe) pid: string) {
    return this.svc.removeLoft(a.id, id, pid);
  }

  // ---- landings ----

  @Post(':id/participants/:pid/flights')
  addLanding(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('pid', ParseUUIDPipe) pid: string,
    @Body(new ZodValidationPipe(AddLandingSchema)) b: z.infer<typeof AddLandingSchema>,
  ) {
    return this.svc.addLanding(a.id, id, pid, { dayId: b.day_id, pigeonName: b.pigeon_name, time: b.time });
  }

  @Patch(':id/participants/:pid/flights/:fid')
  @HttpCode(204)
  editLanding(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('pid', ParseUUIDPipe) pid: string,
    @Param('fid', ParseUUIDPipe) fid: string,
    @Body(new ZodValidationPipe(EditLandingSchema)) b: z.infer<typeof EditLandingSchema>,
  ) {
    return this.svc.editLanding(a.id, id, pid, fid, { pigeonName: b.pigeon_name, time: b.time });
  }

  @Delete(':id/participants/:pid/flights/:fid')
  @HttpCode(204)
  deleteLanding(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('pid', ParseUUIDPipe) pid: string,
    @Param('fid', ParseUUIDPipe) fid: string,
  ) {
    return this.svc.deleteLanding(a.id, id, pid, fid);
  }
}
