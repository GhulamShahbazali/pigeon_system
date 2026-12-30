import Link from 'next/link';
import type { FlightRecord } from '@/lib/admin';
import { fmtCalendar, fmtClock, fmtCount, fmtFlew, fmtTimeIn } from '@/lib/format';
import { Modal } from './ui';

/** One flight record in full: when it flew and every pigeon that came home. */
export function RecordDialog({ record: r, onClose }: { record: FlightRecord; onClose: () => void }) {
  return (
    <Modal
      title={`${r.is_deleted ? 'Deleted record' : r.is_live ? 'Live record' : 'Flight record'}, ${fmtCalendar(r.date, true)}`}
      hint={`Released ${fmtClock(r.fly_time)}`}
      onClose={onClose}
      footer={<button type="button" className="btn ghost sm" onClick={onClose}>Close</button>}
    >
      <div className="modal-body single">
        <RecordPigeons record={r} />
        <p className="muted" style={{ marginTop: 12 }}>By <Link href={`/users/${r.user.id}`}>{r.user.display_name}</Link></p>
      </div>
    </Modal>
  );
}

/** How the flight went, then each pigeon with its time. */
export function RecordPigeons({ record: r }: { record: FlightRecord }) {
  return (
    <>
      <p className="muted">
        {r.returned} of {r.total_pigeons} home{r.average_seconds ? `, average ${fmtFlew(r.average_seconds)}` : ''}. {fmtCount(r.view_count)} views, {fmtCount(r.like_count)} likes.
      </p>
      {r.pigeons.map((p) => (
        <div key={p.id} className="kv">
          <b>{p.name}</b>
          <span className="num">{fmtTimeIn(p.landing_time, r.timezone)}, flew {fmtFlew(p.duration_seconds)}</span>
        </div>
      ))}
    </>
  );
}
