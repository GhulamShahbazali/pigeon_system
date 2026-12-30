import { Injectable } from '@nestjs/common';
import { PrismaPostRepository } from './data/prisma-post.repository';
import { EmitService } from '../../shared/socket/emit.service';
import { NotificationsService } from '../notifications/notifications.service';
import { QueueService } from '../../shared/queue/queue.service';
import { QUEUES } from '../../shared/queue/queue.constants';
import { Err, Ok, Result } from '../../shared/result/result';
import { ForbiddenError, NotFoundError } from '../../shared/errors/common-errors';
import { SafetyService } from '../safety/safety.service';

@Injectable()
export class PostUseCases {
  constructor(
    private readonly repo: PrismaPostRepository,
    private readonly emit: EmitService,
    private readonly notifs: NotificationsService,
    private readonly queue: QueueService,
    private readonly safety: SafetyService,
  ) {}

  feed = (tab: 'for_you' | 'following', viewerId: string, limit: number) =>
    this.repo.feed(tab, viewerId, limit);

  byAuthor = (authorId: string, viewerId: string, limit: number) =>
    this.repo.byAuthor(authorId, viewerId, limit);

  async detail(id: string, viewerId: string) {
    const p = await this.repo.getById(id, viewerId);
    // View recording is a side-effect — don't block the response on the write.
    if (p.authorId !== viewerId) void this.repo.view(id, viewerId).catch(() => null);
    return p;
  }

  async create(authorId: string, content?: string, imageUrl?: string): Promise<Result<any>> {
    if (!content && !imageUrl) return Err(new ForbiddenError('Empty post'));
    await this.safety.slowDown(authorId, 'post');
    const caught = await this.safety.check(content);
    const p = await this.repo.create(authorId, content, imageUrl, !!caught);
    // Nobody else sees it, or hears of it, until the SuperAdmin has looked.
    if (caught) {
      await this.safety.flagText(caught, 'post', p.id, authorId, content);
      return Ok(p);
    }
    this.emit.toRoom('feed:global', 'post.new', { post_id: p.id, author_id: authorId });

    await this.queue.add(QUEUES.followerFanout, 'fanout', {
      actorId: authorId,
      type: 'post_created',
      entityType: 'post',
      entityId: p.id,
    });

    return Ok(p);
  }

  async update(actorId: string, id: string, content?: string, imageUrl?: string): Promise<Result<any>> {
    const author = await this.repo.authorOf(id);
    if (!author) return Err(new NotFoundError('post'));
    if (author !== actorId) return Err(new ForbiddenError());
    const caught = await this.safety.check(content);
    const p = await this.repo.update(id, content, imageUrl, !!caught);
    if (caught) await this.safety.flagText(caught, 'post', id, actorId, content);
    return Ok(p);
  }

  async remove(actorId: string, id: string): Promise<Result<null>> {
    const author = await this.repo.authorOf(id);
    if (!author) return Err(new NotFoundError('post'));
    if (author !== actorId) return Err(new ForbiddenError());
    await this.repo.softDelete(id);
    return Ok(null);
  }

  async like(id: string, userId: string): Promise<void> {
    const authorId = await this.repo.like(id, userId);
    const counts = await this.repo.counts(id);
    await this.emit.toRoomDebounced(
      `post:${id}:counts`,
      `throttle:post_counts:${id}`,
      'post.counts',
      { post_id: id, like_count: counts?.likeCount, share_count: counts?.shareCount, view_count: counts?.viewCount },
    );
    if (authorId) {
      await this.notifs.notify({ recipientId: authorId, type: 'content_like', entityType: 'post', entityId: id, actorId: userId });
    }
  }
  unlike = (id: string, uid: string) => this.repo.unlike(id, uid);
  share = (id: string, uid: string) => this.repo.share(id, uid);
  hide = (id: string, uid: string) => this.repo.hide(id, uid);
  unhide = (id: string, uid: string) => this.repo.unhide(id, uid);
  report = (uid: string, id: string, reason: string, note?: string) => this.repo.report(uid, id, reason, note);
}
