/**
 * Copyright 2026 Google LLC
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     https://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import '@mantine/core/styles.css';
import type { Metadata, Viewport } from 'next';
import Script from 'next/script';
import { MantineProvider, ColorSchemeScript } from '@mantine/core';
import { Inter } from 'next/font/google';
import { theme } from '../theme';
import './globals.css';
import { AuthProvider } from '@/lib/AuthContext';
import AppShellLayout from '@/components/AppShellLayout';
import PwaRegistrar from '@/components/PwaRegistrar';

const inter = Inter({ subsets: ['latin'] });

export const viewport: Viewport = {
  width: 'device-width',
  initialScale: 1,
  viewportFit: 'cover',
  themeColor: [
    { media: '(prefers-color-scheme: light)', color: '#FFFDF9' },
    { media: '(prefers-color-scheme: dark)', color: '#131D33' },
  ],
};

export const metadata: Metadata = {
  title: {
    default: 'Wander List — Track Visited Countries & Interactive World Map',
    template: '%s | Wander List',
  },
  description: 'Keep a digital travel passport of the countries you have visited, explore your interactive world map by continent, and compete with friends on leaderboards.',
  keywords: ['travel tracker', 'visited countries map', 'world travel map', 'country tracker', 'digital passport', 'travel logbook'],
  metadataBase: new URL(process.env.APP_URL || 'http://localhost:3000'),
  alternates: {
    canonical: '/',
  },
  appleWebApp: {
    capable: true,
    statusBarStyle: 'default',
    title: 'Wander List',
  },
  openGraph: {
    title: 'Wander List — Digital Travel Passport',
    description: 'Track the countries you have visited, visualize your world map by continent, and share your travel passport with friends.',
    siteName: 'Wander List',
    images: [
      {
        url: '/icons/icon-512x512.png',
        width: 512,
        height: 512,
        alt: 'Wander List',
      },
    ],
    type: 'website',
  },
  twitter: {
    card: 'summary_large_image',
    title: 'Wander List — Digital Travel Passport',
    description: 'Track the countries you have visited, visualize your world map by continent, and share your travel passport with friends.',
    images: ['/icons/icon-512x512.png'],
  },
};

/** JSDoc
 * The absolute top-level Next.js layout boundary wrapper.
 * Initializes the React DOM tree with strictly ordered context providers:
 * 1. MantineProvider (Design System, Context Variables)
 * 2. AuthProvider (Global Session State)
 * 3. AppShellLayout (Navigation and persistent sidebar structural constraints)
 */
export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        {/* Default to light mode so the "Sunlit Passport & Vintage Air Mail" parchment theme shines out of the box */}
        <ColorSchemeScript defaultColorScheme="light" />
        {/* Prevent flash of unauthenticated landing page for returning signed-in users before first paint */}
        <Script id="wl-auth-hint" strategy="beforeInteractive">
          {`try{if(localStorage.getItem('wl_auth_hint')==='1'){document.documentElement.dataset.authHint='1';}}catch(e){}`}
        </Script>
      </head>
      <body className={inter.className}>
        <MantineProvider theme={theme} defaultColorScheme="light">
          <AuthProvider>
            <AppShellLayout>
              {children}
            </AppShellLayout>
          </AuthProvider>
        </MantineProvider>
        <PwaRegistrar />
      </body>
    </html>
  );
}
