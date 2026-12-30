import { Injectable } from '@nestjs/common';
import { RepeatingJob } from '../../shared/schedule/repeating-job';
import { AdminUsersService } from './admin-users.service';

/**
 * Ends suspensions whose time is over. The guard already lets the person in at that
 * moment; this brings their content back.
 */
@Injectable()
export class SuspensionSweeper extends RepeatingJob {
  protected readonly everyMs = 60_000;

  constructor(private readonly users: AdminUsersService) {
    super();
  }

  protected async round(): Promise<void> {
    const n = await this.users.liftExpired();
    if (n) this.logger.log(`${n} suspension(s) over`);
  }
}
