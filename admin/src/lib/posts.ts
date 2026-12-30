'use client';

import { api } from './api';

export type PostFilter = 'all' | 'people' | 'bots' | 'reported' | 'hidden';
export type PostAction = 'pin' | 'unpin' | 'hide' | 'show' | 'remove';

export interface AdminPost {
  id: string;
  content: string | null;
  image_url: string | null;
  like_count: number;
  view_count: number;
  share_count: number;
  is_pinned: boolean;
  is_hidden: boolean;
  is_reported: boolean;
  is_deleted: boolean;
  created_at: string;
  author: { id: string; display_name: string; username: string; photo_url: string | null; is_bot: boolean };
}

export const Posts = {
  list: (o: { filter: PostFilter; q: string; author?: string; offset: number; limit: number }) =>
    api.page<AdminPost, PostFilter>(
      `/admin/posts?filter=${o.filter}&q=${encodeURIComponent(o.q)}&author=${o.author ?? ''}&offset=${o.offset}&limit=${o.limit}`,
    ),
  act: (id: string, action: PostAction) => api.post(`/admin/posts/${id}/${action}`),
};
