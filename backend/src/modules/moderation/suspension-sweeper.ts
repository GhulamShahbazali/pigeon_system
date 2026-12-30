import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { AdminUsersService } from './admin-users.service';

const EVERY_MS = 60_000;

/**
 * Ends suspensions whose time is over. The guard already lets the person in at that
 * moment; this brings their content back. Runs only in the scheduler process.
 */
@Injectable()
export class SuspensionSweeper implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger('SuspensionSweeper');
  private timer?: NodeJS.Timeout;

  constructor(private readonly users: AdminUsersService) {}

  onModuleInit(): void {
    if (process.env.PROCESS_ROLE !== 'scheduler' && process.env.SCHEDULER_ENABLED !== 'true') return;
    this.timer = setInterval(() => {
      this.users
        .liftExpired()
        .then((n) => n && this.logger.log(`${n} suspension(s) over`))
        .catch((e: Error) => this.logger.error(`could not end suspensions: ${e.message}`));
    }, EVERY_MS);
  }

  onModuleDestroy(): void {
    clearInterval(this.timer);
  }
}
