import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { AdminUsersService } from './admin-users.service';

@Injectable()
export class ModerationService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly users: AdminUsersService,
  ) {}

  createReport(reporterId: string, targetType: string, targetId: string, reason: string, note?: string) {
    return this.prisma.report.create({
      data: { reporterId, targetType: targetType as any, targetId, reason: reason as any, note },
    });
  }

  async listReports(status: string | undefined, offset: number, limit: number) {
    const where = status ? { status: status as any } : {};
    const [data, total] = await Promise.all([
      this.prisma.report.findMany({ where, orderBy: { createdAt: 'desc' }, skip: offset, take: limit }),
      this.prisma.report.count({ where }),
    ]);
    return { data, total };
  }

  private log(adminId: string, action: any, targetType: string, targetId: string, note?: string) {
    return this.prisma.adminActionLog.create({ data: { adminId, action, targetType, targetId, note } });
  }

  async actionReport(adminId: string, reportId: string, action: 'dismiss' | 'hide' | 'remove' | 'block', note?: string) {
    const report = await this.prisma.report.update({
      where: { id: reportId },
      data: { status: action === 'dismiss' ? 'dismissed' : 'actioned' },
    });
    if (action === 'hide' || action === 'remove') {
      const hidden = action === 'hide' ? { hiddenUntil: new Date(Date.now() + 24 * 3600 * 1000) } : { deletedAt: new Date() };
      if (report.targetType === 'post') await this.prisma.post.updateMany({ where: { id: report.targetId }, data: hidden as any });
      if (report.targetType === 'tournament' && action === 'remove')
        await this.prisma.tournament.updateMany({ where: { id: report.targetId }, data: { deletedAt: new Date() } });
    }
    if (action === 'block' && report.targetType === 'user') {
      await this.users.suspend(adminId, report.targetId, { message: note, until: null, hideContent: true });
    }
    await this.log(adminId, action === 'dismiss' ? 'unblock' : (action as any), report.targetType, report.targetId, note);
  }
}
