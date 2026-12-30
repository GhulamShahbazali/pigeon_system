import { Injectable } from '@nestjs/common';
import { Prisma, SafetyConfig } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';

const CACHE_MS = 10_000;

/** The one row set under Safety in the panel. */
@Injectable()
export class SafetyConfigService {
  private cached?: { row: SafetyConfig; at: number };

  constructor(private readonly prisma: PrismaService) {}

  async get(): Promise<SafetyConfig> {
    if (this.cached && Date.now() - this.cached.at < CACHE_MS) return this.cached.row;
    const row = await this.prisma.safetyConfig.upsert({ where: { id: 1 }, create: { id: 1 }, update: {} });
    this.cached = { row, at: Date.now() };
    return row;
  }

  async update(adminId: string, patch: Prisma.SafetyConfigUpdateInput): Promise<SafetyConfig> {
    await this.get();
    const [row] = await this.prisma.$transaction([
      this.prisma.safetyConfig.update({ where: { id: 1 }, data: patch }),
      this.prisma.adminActionLog.create({
        data: { adminId, action: 'settings', targetType: 'safety', targetId: 'safety', note: JSON.stringify(patch) },
      }),
    ]);
    this.cached = { row, at: Date.now() };
    return row;
  }
}
