import './globals.css';
import ConfirmHost from '@/components/ConfirmHost';
import type { Metadata, Viewport } from 'next';

export const metadata: Metadata = {
  title: 'PigeonFly Admin',
  description: 'PigeonFly admin panel — people, posts, tournaments, bots and app control',
};

export const viewport: Viewport = { width: 'device-width', initialScale: 1 };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>
        {children}
        <ConfirmHost />
      </body>
    </html>
  );
}
