import { Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../../shared/auth/decorators';
import { ZodValidationPipe } from '../../shared/pipes/zod-validation.pipe';
import { mediaUrl } from '../../shared/validation/media-url';
import { ActivityKind, AdminUsersService, UserFilter } from './admin-users.service';
import { AdminPostsService, PostAction, PostFilter, POST_ACTIONS } from './admin-posts.service';

const title = z.string().trim().max(80).nullish();
const body = z.string().trim().max(500).nullish();

const WarnSchema = z.object({
  title,
  body: z.string().trim().min(1, 'Write what they did').max(500),
  reason: z.string().trim().max(80).nullish(),
  push: z.boolean().default(true),
});
const MessageSchema = z.object({ title, body: z.string().trim().min(1).max(500), push: z.boolean().default(false) });
const UpdateSchema = z.object({ title, body, strict: z.boolean().default(false), push: z.boolean().default(false) });
const NotifySchema = z.object({
  title: z.string().trim().min(1).max(80),
  body: z.string().trim().min(1).max(500),
  entity_type: z.enum(['tournament', 'post']).optional(),
  entity_id: z.string().uuid().optional(),
});
const SuspendSchema = z
  .object({
    title,
    message: body,
    /** Sent by the panel before 2026-12-30. */
    reason: body,
    suspended_until: z.string().datetime().nullish(),
    hide_content: z.boolean().optional(),
  })
  .refine((v) => !v.suspended_until || new Date(v.suspended_until) > new Date(), {
    message: 'must be in the future',
    path: ['suspended_until'],
  });
const EditSchema = z
  .object({
    display_name: z.string().trim().min(1).max(60),
    username: z.string().trim().toLowerCase().regex(/^[a-z0-9_.]{3,30}$/, '3 to 30 letters, numbers, _ or .'),
    bio: z.string().trim().max(300).nullable(),
    city: z.string().trim().max(80).nullable(),
    photo_url: mediaUrl().nullable(),
  })
  .partial();
const NoteSchema = z.object({ text: z.string().trim().min(1).max(1000) });
const RemoveSchema = z.object({ username: z.string() });

const oneOf = <T extends string>(v: string | undefined, all: readonly T[], def: T): T =>
  all.includes(v as T) ? (v as T) : def;
const count = (v: string | undefined, def: number, max: number) => {
  const n = Number(v);
  return v !== undefined && Number.isInteger(n) && n >= 0 ? Math.min(n, max) : def;
};

@Roles('superadmin')
@Controller('admin')
export class AdminPeopleController {
  constructor(
    private readonly users: AdminUsersService,
    private readonly posts: AdminPostsService,
  ) {}

  @Get('users')
  list(@Query('filter') f?: string, @Query('q') q?: string, @Query('offset') o?: string, @Query('limit') l?: string) {
    const filter = oneOf<UserFilter>(f, ['people', 'bots', 'suspended', 'all'], 'all');
    return this.users.list(filter, q?.trim() || undefined, count(o, 0, 1e6), count(l, 50, 100));
  }

  @Get('users/:id')
  detail(@Param('id', ParseUUIDPipe) id: string) {
    return this.users.detail(id);
  }

  @Get('users/:id/activity')
  async activity(@Param('id', ParseUUIDPipe) id: string, @Query('kind') k?: string) {
    const kind = oneOf<ActivityKind>(k, ['all', 'tournaments', 'posts', 'records', 'social'], 'all');
    return { data: await this.users.activity(id, kind) };
  }

  @Patch('users/:id')
  @HttpCode(204)
  edit(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(EditSchema)) b: z.infer<typeof EditSchema>,
  ) {
    return this.users.edit(a.id, id, {
      displayName: b.display_name,
      username: b.username,
      bio: b.bio,
      city: b.city,
      photoUrl: b.photo_url,
    });
  }

  @Post('users/:id/warn')
  warn(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(WarnSchema)) b: z.infer<typeof WarnSchema>,
  ) {
    return this.users.sendNotice(a.id, id, 'warning', b);
  }

  @Post('users/:id/message')
  message(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(MessageSchema)) b: z.infer<typeof MessageSchema>,
  ) {
    return this.users.sendNotice(a.id, id, 'message', b);
  }

  @Post('users/:id/ask-update')
  askUpdate(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(UpdateSchema)) b: z.infer<typeof UpdateSchema>,
  ) {
    return this.users.sendNotice(a.id, id, 'update', b);
  }

  @Delete('users/:id/notices/:nid')
  @HttpCode(204)
  cancelNotice(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('nid', ParseUUIDPipe) nid: string,
  ) {
    return this.users.cancelNotice(a.id, id, nid);
  }

  @Post('users/:id/notify')
  @HttpCode(204)
  notify(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(NotifySchema)) b: z.infer<typeof NotifySchema>,
  ) {
    return this.users.sendNotification(a.id, id, {
      title: b.title,
      body: b.body,
      entityType: b.entity_id ? b.entity_type : undefined,
      entityId: b.entity_type ? b.entity_id : undefined,
    });
  }

  @Post('users/:id/suspend')
  @HttpCode(204)
  suspend(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(SuspendSchema)) b: z.infer<typeof SuspendSchema>,
  ) {
    const until = b.suspended_until ? new Date(b.suspended_until) : null;
    return this.users.suspend(a.id, id, {
      title: b.title,
      message: b.message ?? b.reason,
      until,
      // A block always hides their content (A5); for a suspension the admin chooses.
      hideContent: until === null || (b.hide_content ?? false),
    });
  }

  @Post('users/:id/unsuspend')
  @HttpCode(204)
  restore(@CurrentUser() a: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.users.restore(a.id, id);
  }

  @Post('users/:id/sign-out')
  @HttpCode(204)
  signOut(@CurrentUser() a: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.users.signOutEverywhere(a.id, id);
  }

  @Delete('users/:id')
  @HttpCode(204)
  remove(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(RemoveSchema)) b: z.infer<typeof RemoveSchema>,
  ) {
    return this.users.remove(a.id, id, b.username);
  }

  @Post('users/:id/notes')
  addNote(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodValidationPipe(NoteSchema)) b: z.infer<typeof NoteSchema>,
  ) {
    return this.users.addNote(a.id, id, b.text);
  }

  @Delete('users/:id/notes/:nid')
  @HttpCode(204)
  deleteNote(@Param('id', ParseUUIDPipe) id: string, @Param('nid', ParseUUIDPipe) nid: string) {
    return this.users.deleteNote(id, nid);
  }

  // ---- posts ----

  @Get('posts')
  listPosts(
    @Query('filter') f?: string,
    @Query('q') q?: string,
    @Query('author') author?: string,
    @Query('offset') o?: string,
    @Query('limit') l?: string,
  ) {
    return this.posts.list({
      filter: oneOf<PostFilter>(f, ['all', 'people', 'bots', 'reported', 'hidden'], 'all'),
      q: q?.trim() || undefined,
      authorId: author || undefined,
      offset: count(o, 0, 1e6),
      limit: count(l, 30, 100),
    });
  }

  @Post('posts/:id/:action')
  @HttpCode(204)
  actOnPost(
    @CurrentUser() a: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('action', new ZodValidationPipe(z.enum(POST_ACTIONS))) action: PostAction,
  ) {
    return this.posts.act(a.id, id, action);
  }
}
