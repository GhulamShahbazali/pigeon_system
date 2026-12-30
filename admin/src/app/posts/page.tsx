'use client';

import { useState } from 'react';
import PostList from '@/components/PostList';
import { SearchBox } from '@/components/ui';

export default function PostsPage() {
  const [q, setQ] = useState('');
  return (
    <>
      <div className="pagehead">
        <div>
          <h1>Posts</h1>
          <p>Every post in the app. Pin it to the top, hide it or delete it.</p>
        </div>
        <SearchBox placeholder="Search text or author" onSearch={setQ} />
      </div>
      <PostList q={q} />
    </>
  );
}
