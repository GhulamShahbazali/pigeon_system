'use client';

import { useEffect, useState } from 'react';
import { AppControl } from '@/lib/appControl';
import { fmtDateTime } from '@/lib/format';
import { Users } from '@/lib/users';
import PhonePreview, { type PreviewDialog } from './PhonePreview';
import { Chips, Modal, SwitchRow } from './ui';

export type UserAction = 'warn' | 'message' | 'update' | 'suspend' | 'block' | 'delete';

const REASONS = ['Changing results', 'Spam', 'Bad language', 'Fake record', 'Betting', 'Other'];
const DAYS = ['1', '3', '7', '30'];

interface Copy {
  heading: (name: string) => string;
  hint: string;
  button: string;
  done: (name: string) => string;
  /** Shown on the phone while the title is left empty (the app writes it in their language). */
  title: string;
  danger?: boolean;
}

const COPY: Record<UserAction, Copy> = {
  warn: {
    heading: (n) => `Warn ${n}`,
    hint: 'They must tap "I understand" before they can go on using the app.',
    button: 'Send warning',
    done: (n) => `Warning sent to ${n}`,
    title: 'A warning about your account',
  },
  message: {
    heading: (n) => `Write to ${n}`,
    hint: 'As a notification on their phone, or as a dialog inside the app.',
    button: 'Send',
    done: (n) => `Sent to ${n}`,
    title: 'A message from PigeonFly',
  },
  update: {
    heading: (n) => `Ask ${n} to update`,
    hint: 'The dialog goes away by itself once they have the newest version.',
    button: 'Show update dialog',
    done: (n) => `${n} will see the update dialog`,
    title: 'Update PigeonFly',
  },
  suspend: {
    heading: (n) => `Suspend ${n}`,
    hint: 'They cannot use the app until the time is over. Then it opens by itself.',
    button: 'Suspend',
    done: (n) => `${n} is suspended`,
    title: 'Your account is suspended',
    danger: true,
  },
  block: {
    heading: (n) => `Block ${n}`,
    hint: 'They cannot use the app until you unblock them. Their posts and tournaments are hidden.',
    button: 'Block',
    done: (n) => `${n} is blocked`,
    title: 'Your account is blocked',
    danger: true,
  },
  delete: {
    heading: (n) => `Delete ${n}`,
    hint: 'The account and everything they posted disappear. Blocking is safer if you are not sure.',
    button: 'Delete account',
    done: (n) => `${n} was deleted`,
    title: '',
    danger: true,
  },
};

interface Props {
  user: { id: string; display_name: string; username: string };
  action: UserAction;
  onClose: () => void;
  onDone: (message: string) => void;
}

export default function UserActionDialog({ user, action, onClose, onDone }: Props) {
  const copy = COPY[action];
  const [title, setTitle] = useState('');
  const [message, setMessage] = useState('');
  const [reason, setReason] = useState(REASONS[0]);
  const [days, setDays] = useState('1');
  const [as, setAs] = useState<'notification' | 'dialog'>('notification');
  const [strict, setStrict] = useState(false);
  const [push, setPush] = useState(true);
  const [hide, setHide] = useState(true);
  const [typed, setTyped] = useState('');
  const [latest, setLatest] = useState<string | null | undefined>(undefined);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (action === 'update') AppControl.get().then((c) => setLatest(c.android_latest)).catch(() => setLatest(undefined));
  }, [action]);

  const until = new Date(Date.now() + Number(days) * 864e5).toISOString();
  const asNotification = action === 'message' && as === 'notification';
  const ready =
    action === 'delete'
      ? typed.trim().toLowerCase() === user.username
      : action === 'warn' || action === 'message'
        ? !!message.trim() && (!asNotification || !!title.trim())
        : true;

  async function submit() {
    setBusy(true);
    setError(null);
    try {
      const text = { title: title.trim(), body: message.trim() };
      if (action === 'warn') await Users.warn(user.id, { ...text, reason, push });
      if (action === 'message') {
        if (asNotification) await Users.notify(user.id, text);
        else await Users.message(user.id, { ...text, push });
      }
      if (action === 'update') await Users.askUpdate(user.id, { ...text, strict });
      if (action === 'suspend') {
        await Users.suspend(user.id, { title: text.title, message: text.body, suspended_until: until, hide_content: hide });
      }
      if (action === 'block') await Users.suspend(user.id, { title: text.title, message: text.body });
      if (action === 'delete') await Users.remove(user.id, typed);
      onDone(copy.done(user.display_name));
    } catch (e: any) {
      setError(e?.message ?? 'It did not work. Try again.');
      setBusy(false);
    }
  }

  const preview: PreviewDialog = {
    tone: copy.danger ? 'red' : action === 'warn' ? 'amber' : 'brand',
    icon: action === 'update' ? '↑' : action === 'message' ? 'i' : '!',
    title: title.trim() || copy.title,
    message: message.trim(),
    extra: action === 'suspend' ? `You can come back on ${fmtDateTime(until)}` : undefined,
    action: { warn: 'I understand', message: 'OK', update: 'Update now', suspend: 'Contact support', block: 'Contact support', delete: '' }[action],
    secondary: action === 'update' && !strict ? 'Later' : action === 'suspend' || action === 'block' ? 'Sign out' : undefined,
  };

  return (
    <Modal
      title={copy.heading(user.display_name)}
      hint={copy.hint}
      onClose={onClose}
      footer={
        <>
          <button type="button" className="btn ghost sm" onClick={onClose}>Cancel</button>
          <button type="button" className={`btn sm ${copy.danger ? 'red' : ''}`} disabled={!ready || busy} onClick={submit}>
            {busy ? 'Working…' : copy.button}
          </button>
        </>
      }
    >
      <div className={`modal-body ${action === 'delete' ? 'single' : ''}`}>
        <div>
          {error && <div className="err">{error}</div>}
          {action === 'warn' && (
            <>
              <label>Why (only admins see this)</label>
              <Chips items={REASONS.map((r) => ({ value: r, label: r }))} value={reason} onChange={setReason} />
            </>
          )}
          {action === 'message' && (
            <>
              <label>How it shows</label>
              <Chips
                items={[{ value: 'notification', label: 'Notification' }, { value: 'dialog', label: 'Dialog in the app' }]}
                value={as}
                onChange={setAs}
              />
            </>
          )}
          {action === 'update' && (
            <>
              {latest === null && (
                <div className="hintbox">The newest version is not set yet. Set it under App control, or the dialog will not go away after they update.</div>
              )}
              <label>How strict</label>
              <Chips
                items={[{ value: 'no', label: 'They can skip it' }, { value: 'yes', label: 'They must update' }]}
                value={strict ? 'yes' : 'no'}
                onChange={(v) => setStrict(v === 'yes')}
              />
            </>
          )}
          {action === 'suspend' && (
            <>
              <label>For how long</label>
              <Chips items={DAYS.map((d) => ({ value: d, label: d === '1' ? '1 day' : `${d} days` }))} value={days} onChange={setDays} />
            </>
          )}
          {action === 'delete' ? (
            <>
              <label htmlFor="confirm">Type {user.username} to delete</label>
              <input id="confirm" className="field" autoComplete="off" autoCapitalize="none" value={typed} onChange={(e) => setTyped(e.target.value)} />
            </>
          ) : (
            <>
              <label htmlFor="title">Title</label>
              <input id="title" className="field" maxLength={80} placeholder={asNotification ? '' : copy.title} value={title} onChange={(e) => setTitle(e.target.value)} />
              {!asNotification && <p className="fieldhint">Leave it empty and the app writes it in their language.</p>}
              <label htmlFor="message">Message</label>
              <textarea id="message" className="field" rows={4} maxLength={500} value={message} onChange={(e) => setMessage(e.target.value)} />
            </>
          )}
          {(action === 'warn' || (action === 'message' && !asNotification)) && (
            <SwitchRow title="Also send a notification" on={push} onChange={setPush} />
          )}
          {action === 'suspend' && <SwitchRow title="Hide their posts and tournaments until then" on={hide} onChange={setHide} />}
        </div>
        {action !== 'delete' && (
          <div className="modal-side">
            <span className="muted">On their phone</span>
            {asNotification ? <PhonePreview notification={{ title: title || 'Title', message }} /> : <PhonePreview dialog={preview} />}
          </div>
        )}
      </div>
    </Modal>
  );
}
