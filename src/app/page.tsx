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

'use client';

import { useAuth } from '@/lib/AuthContext';
import CountryTracker from '@/components/CountryTracker';
import { Title, Container, Button, Group, Card, Stack, Text, SimpleGrid, Badge, Anchor, Loader } from '@mantine/core';
import Link from 'next/link';

/** JSDoc
 * The primary dashboard view rendered at the application root (`/`).
 * Displays a public Wander List landing overview for unauthenticated visitors,
 * and mounts the interactive country-tracking dashboard once signed in.
 */
export default function Home() {
  const { user } = useAuth();

  if (!user) {
    return (
      <>
        <div className="auth-hint-loader">
          <Loader size="xl" />
        </div>
        <div className="public-landing-shell">
          <Container size="md" py="xl">
        <Stack gap="xl">
          <Card withBorder shadow="md" radius="lg" padding={0} style={{ overflow: 'hidden' }}>
            <div className="airmail-border" />
            <Stack align="center" ta="center" gap="md" p="xl" py={40}>
              <img
                src="/icons/icon-192x192.png"
                alt="Wander List"
                width={84}
                height={84}
                style={{
                  borderRadius: 20,
                  boxShadow: '0 6px 18px rgba(29, 53, 87, 0.22)',
                  display: 'block',
                }}
              />
              <Badge
                size="sm"
                variant="outline"
                color="postmark-red"
                style={{ fontFamily: 'ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace', letterSpacing: '1.2px' }}
              >
                PAR AVION · DIGITAL PASSPORT
              </Badge>
              <Title order={1} style={{ fontSize: '2.4rem', fontFamily: 'Georgia, "Times New Roman", serif' }}>
                Wander List
              </Title>
              <Text size="lg" c="dimmed" maw={560}>
                Keep a personal logbook of every country you have visited, watch your interactive world map come to life by continent, and compare travels with friends and groups.
              </Text>
              <Group mt="sm">
                <Button component={Link} href="/login" size="lg" color="passport-navy">
                  Sign In to Start Tracking
                </Button>
                <Button component={Link} href="/privacy" size="lg" variant="light" color="passport-navy">
                  Privacy Policy
                </Button>
              </Group>
            </Stack>
          </Card>

          <SimpleGrid cols={{ base: 1, sm: 3 }} spacing="md">
            <Card withBorder radius="lg" padding="lg">
              <Text fw={700} size="md" mb={6} style={{ fontFamily: 'Georgia, "Times New Roman", serif' }}>
                Interactive World Map
              </Text>
              <Text size="sm" c="dimmed">
                Stamp destinations as you visit them and visualize your global footprint with continent color-coding and regional progress stats.
              </Text>
            </Card>
            <Card withBorder radius="lg" padding="lg">
              <Text fw={700} size="md" mb={6} style={{ fontFamily: 'Georgia, "Times New Roman", serif' }}>
                Travel Mates &amp; Groups
              </Text>
              <Text size="sm" c="dimmed">
                Connect with friends, join or create travel groups, and see where you stand on private or global leaderboards.
              </Text>
            </Card>
            <Card withBorder radius="lg" padding="lg">
              <Text fw={700} size="md" mb={6} style={{ fontFamily: 'Georgia, "Times New Roman", serif' }}>
                Shareable Passport
              </Text>
              <Text size="sm" c="dimmed">
                Share a read-only link to your travel passport or lock your profile to friends-only or private at any time in Settings.
              </Text>
            </Card>
          </SimpleGrid>

          <Group justify="center" gap="md">
            <Anchor component={Link} href="/privacy" size="sm" c="dimmed">
              Privacy Policy
            </Anchor>
            <Text size="sm" c="dimmed">·</Text>
            <Anchor component={Link} href="/login" size="sm" c="dimmed">
              Sign In
            </Anchor>
          </Group>
        </Stack>
      </Container>
        </div>
      </>
    );
  }

  return (
    <Container size="xl" py="md">
      <Group justify="space-between" mb="md" align="center">
        <Title order={1}>My Dashboard</Title>
        <Button component={Link} href={`/profile/${user.uid}`} variant="light" color="digital-atlas-cyan">
          Share My Passport
        </Button>
      </Group>
      <CountryTracker userId={user.uid} />
    </Container>
  );
}
