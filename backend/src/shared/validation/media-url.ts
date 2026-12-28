import { z } from 'zod';

const UPLOAD_PATH = /^\/uploads\/[\w-]+(?:\/[\w-]+)*\.\w+$/;

/**
 * An image/voice/video reference sent by a client: either the relative path
 * POST /media returns ("/uploads/media/x.jpg", resolved by the app against the
 * current server) or an absolute http(s) URL (CDN, Google avatar, older rows).
 * Use this for every such field — a plain z.string().url() rejects our uploads.
 */
export const mediaUrl = () =>
  z
    .string()
    .max(2048)
    .refine((v) => UPLOAD_PATH.test(v) || (/^https?:\/\//i.test(v) && z.string().url().safeParse(v).success), {
      message: 'must be an upload path or an http(s) URL',
    });
