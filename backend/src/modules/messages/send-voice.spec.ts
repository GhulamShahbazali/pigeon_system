import { PrismaMessageRepository } from './data/prisma-message.repository';
import { MessageUseCases } from './message.use-cases';

it('sends a voice note back with its url, duration and waveform', async () => {
  const tx = {
    conversation: {
      findFirst: async () => ({
        id: 'c1',
        status: 'accepted',
        participants: [{ userId: 'me' }, { userId: 'other' }],
      }),
      update: async () => ({}),
    },
    messageMedia: {
      create: async ({ data }: any) => ({ id: 'md1', thumbUrl: null, ...data }),
      update: async () => ({}),
    },
    message: { create: async ({ data }: any) => ({ id: 'm1', createdAt: new Date(), ...data }) },
  };
  const prisma = { block: { count: async () => 0 }, $transaction: (fn: any) => fn(tx) };
  const emitted: any[] = [];
  const push = (_: string, event: string, payload: any) => emitted.push({ event, payload });
  const uc = new MessageUseCases(
    new PrismaMessageRepository(prisma as any),
    { toRoom: push, toUser: push } as any,
    { add: async () => undefined } as any,
    {} as any,
    { slowDown: async () => undefined, refuse: async () => undefined } as any,
  );

  const res = await uc.send('me', {
    conversation_id: 'c1',
    type: 'voice',
    media_url: '/uploads/media/a.m4a',
    media_duration_seconds: 3,
    media_waveform: [0.1, 0.9],
  });

  const media = {
    url: '/uploads/media/a.m4a',
    kind: 'voice',
    duration_seconds: 3,
    thumb_url: null,
    waveform: [0.1, 0.9],
  };
  expect(res.media).toEqual(media);
  // The recipient's open chat gets the same payload live.
  expect(emitted.find((e) => e.event === 'message.new').payload.media).toEqual(media);
});
