import { Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';

/** Work done again and again, in the scheduler process only. One round never overlaps the next. */
export abstract class RepeatingJob implements OnModuleInit, OnModuleDestroy {
  protected readonly logger = new Logger(this.constructor.name);
  protected abstract readonly everyMs: number;
  private timer?: NodeJS.Timeout;
  private running = false;

  protected abstract round(): Promise<void>;

  onModuleInit(): void {
    if (process.env.PROCESS_ROLE !== 'scheduler' && process.env.SCHEDULER_ENABLED !== 'true') return;
    this.timer = setInterval(() => void this.safeRound(), this.everyMs);
  }

  onModuleDestroy(): void {
    clearInterval(this.timer);
  }

  private async safeRound(): Promise<void> {
    if (this.running) return;
    this.running = true;
    try {
      await this.round();
    } catch (e) {
      this.logger.error(`failed: ${(e as Error).message}`);
    } finally {
      this.running = false;
    }
  }
}
