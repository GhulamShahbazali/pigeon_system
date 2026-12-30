import { Injectable } from '@nestjs/common';
import { RepeatingJob } from '../../shared/schedule/repeating-job';
import { BroadcastsService } from './broadcasts.service';

/** Sends what is due, a few seconds after its time. */
@Injectable()
export class BroadcastSender extends RepeatingJob {
  protected readonly everyMs = 10_000;

  constructor(private readonly broadcasts: BroadcastsService) {
    super();
  }

  protected async round(): Promise<void> {
    const n = await this.broadcasts.sendDue();
    if (n) this.logger.log(`sent to ${n} people`);
  }
}
