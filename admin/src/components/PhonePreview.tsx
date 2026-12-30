'use client';

import type { AdForm } from '@/lib/ads';
import { mediaSrc } from '@/lib/api';

export interface PreviewDialog {
  tone: 'brand' | 'amber' | 'red';
  icon: string;
  title: string;
  message: string;
  extra?: string;
  action: string;
  secondary?: string;
}

/** What the person will see on their phone, drawn while the admin types. */
export default function PhonePreview({ dialog, notification }: { dialog?: PreviewDialog; notification?: { title: string; message: string } }) {
  return (
    <div className="phone" aria-label="Preview on the phone">
      {notification && (
        <div className="wall">
          <b>9:41</b>
          <div className="bubble">
            <span>🕊️</span>
            <div>
              <b>{notification.title}</b>
              {notification.message}
            </div>
          </div>
        </div>
      )}
      {dialog && (
        <div className="dimmed">
          <div className="sheet">
            <i className={dialog.tone}>{dialog.icon}</i>
            <h4>{dialog.title}</h4>
            {dialog.message && <p>{dialog.message}</p>}
            {dialog.extra && <p><b>{dialog.extra}</b></p>}
            <u>{dialog.action}</u>
            {dialog.secondary && <s>{dialog.secondary}</s>}
          </div>
        </div>
      )}
    </div>
  );
}

/** The ad between two posts, as in the feed of the app. */
export function AdPreview({ ad }: { ad: Pick<AdForm, 'title' | 'body' | 'image_url' | 'link_url' | 'button_text'> | null }) {
  const photo = mediaSrc(ad?.image_url);
  return (
    <div className="phone" aria-label="Preview on the phone">
      <div className="feedmock">
        <div className="postmock" />
        <div className="admock">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {photo && <img src={photo} alt="" />}
          <div>
            <span>Ad</span>
            <b>{ad?.title || 'Your ad'}</b>
            {(ad?.body || !ad) && <em>{ad?.body ?? 'It shows here, between two posts'}</em>}
            {ad?.link_url && <i>{ad.button_text || 'See more'}</i>}
          </div>
        </div>
        <div className="postmock" />
      </div>
    </div>
  );
}
