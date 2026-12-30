'use client';

import { useState } from 'react';
import { Chips } from '@/components/ui';
import { Bots, type ContentPools } from '@/lib/bots';
import { fmtCount } from '@/lib/format';
import { useAdminPage } from '@/lib/useAdminPage';

type Photos = keyof ContentPools['photos'];

/** What the bots post. To look at only: the lists are part of the server. */
export default function PhotosAndText() {
  const { data, error } = useAdminPage(() => Bots.content(), []);
  const [show, setShow] = useState<Photos>('desi');
  if (!data) return error ? <div className="err">{error}</div> : <p className="muted">Loading…</p>;
  const racing = Math.round(data.racingShare * 100);
  return (
    <div className="cols" style={{ marginTop: 0 }}>
      <div className="panel padded">
        <h2>Photos</h2>
        <p className="muted">{100 - racing}% of the pigeon photos are desi, {racing}% racing.</p>
        <div className="mix" aria-hidden><i style={{ width: `${100 - racing}%` }} /><i /></div>
        <Chips<Photos>
          value={show}
          onChange={setShow}
          items={[
            { value: 'desi', label: 'Desi', count: data.photos.desi.length },
            { value: 'racing', label: 'Racing', count: data.photos.racing.length },
            { value: 'medicine', label: 'Medicine', count: data.photos.medicine.length },
          ]}
        />
        <div className="gallery">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {data.photos[show].map((src) => <img key={src} src={src} alt="" loading="lazy" />)}
        </div>
      </div>
      <div className="panel">
        <h2>Text</h2>
        <p className="muted" style={{ padding: '0 20px 10px' }}>
          {data.captionList.length} posts, {fmtCount(data.tournamentTitles)} tournament names, {data.cities} cities in {data.countries.length} countries.
        </p>
        <div className="scrollbox">
          {data.captionList.map((c) => <p key={c} className="caption" dir="auto">{c}</p>)}
        </div>
      </div>
    </div>
  );
}
