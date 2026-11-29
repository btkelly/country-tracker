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

import type { Metadata } from 'next';
import { Container, Card, Stack, Title, Text, List, ListItem, Divider, Button, Group } from '@mantine/core';

const isFirebase = process.env.NEXT_PUBLIC_BACKEND_TYPE === 'firebase';

export const metadata: Metadata = {
  title: 'Privacy Policy | Wander List',
  description: 'How Wander List collects, uses, and protects your account and travel tracking data.',
};

export default function PrivacyPolicyPage() {
  return (
    <Container size="md" py="xl">
      <Card withBorder shadow="sm" radius="lg" padding={0} style={{ overflow: 'hidden' }}>
        <div className="airmail-border" />
        <Stack gap="lg" p="xl">
          <div>
            <Title order={1} style={{ fontFamily: 'Georgia, "Times New Roman", serif' }}>
              Privacy Policy
            </Title>
            <Text size="sm" c="dimmed" mt={4}>
              Wander List — Travel Logbook &amp; Country Tracker
            </Text>
          </div>

          <Text>
            Wander List respects your privacy. This policy explains what information is collected when you sign in and use the app, how that information is used, and the controls you have over your data.
          </Text>

          <Divider />

          <Stack gap="xs">
            <Title order={3}>1. Information We Collect</Title>
            <Text size="sm">
              {isFirebase
                ? 'When you sign in using Google Sign-In, we request only your basic profile information (openid, email, and profile scopes):'
                : 'When you create an account and sign in, we store only the basic account and travel information you provide:'}
            </Text>
            <List size="sm" spacing="xs">
              <ListItem><strong>Display Name &amp; Profile Photo:</strong> Used to identify your travel passport, friend entries, and leaderboard listings.</ListItem>
              <ListItem><strong>Email Address:</strong> Used to uniquely identify your account and allow friends to find you via exact-match email lookup.</ListItem>
              <ListItem><strong>User-Entered Travel Data:</strong> The list of countries you mark as visited, your friend connections, travel group memberships, and your chosen privacy settings.</ListItem>
            </List>
          </Stack>

          <Stack gap="xs">
            <Title order={3}>2. How We Use Your Information</Title>
            <Text size="sm">
              Your information is used solely to provide core Wander List features:
            </Text>
            <List size="sm" spacing="xs">
              <ListItem>Saving and syncing your visited countries and interactive world map across devices.</ListItem>
              <ListItem>Displaying your travel passport and leaderboard stats according to your privacy settings.</ListItem>
              <ListItem>Enabling friend requests and travel group leaderboards you choose to participate in.</ListItem>
            </List>
            <Text size="sm">
              We do <strong>not</strong> sell, rent, or trade your personal information, and we do not share your data with third-party advertising networks.
            </Text>
          </Stack>

          {isFirebase && (
            <Stack gap="xs">
              <Title order={3}>3. Google API Services User Data Policy</Title>
              <Text size="sm">
                Wander List&apos;s use and transfer of information received from Google APIs adheres to the Google API Services User Data Policy, including the Limited Use requirements. We do not access your Gmail, Drive, Contacts, Calendar, or any other Google account data beyond basic authentication profile details.
              </Text>
            </Stack>
          )}

          <Stack gap="xs">
            <Title order={3}>{isFirebase ? '4.' : '3.'} Your Privacy Controls</Title>
            <Text size="sm">
              You control who can see your travel activity at any time from the <strong>Settings</strong> page:
            </Text>
            <List size="sm" spacing="xs">
              <ListItem><strong>Profile Visibility:</strong> Choose between <em>Public</em>, <em>Friends Only</em>, or <em>Private</em>.</ListItem>
              <ListItem><strong>Global Leaderboard:</strong> Choose between <em>Public</em>, <em>Anonymous</em>, or <em>Hidden (Private)</em>.</ListItem>
              <ListItem><strong>Display Name &amp; Travel Data:</strong> Update your display name or add/remove visited countries, friends, and groups at any time.</ListItem>
            </List>
          </Stack>

          <Stack gap="xs">
            <Title order={3}>{isFirebase ? '5.' : '4.'} Data Storage &amp; Security</Title>
            <Text size="sm">
              {isFirebase
                ? 'Account authentication and travel records are stored in Google Cloud (Firebase Authentication and Cloud Firestore) over encrypted HTTPS connections. You may revoke Wander List’s Google Sign-In access at any time from your Google Account security settings.'
                : 'Account authentication and travel records are stored in the configured application backend database over encrypted connections. You can manage your visibility preferences or update your profile details at any time from Settings.'}
            </Text>
          </Stack>

          <Divider />

          <Group>
            <Button component="a" href="/" variant="light" color="passport-navy">
              ← Back to Wander List
            </Button>
          </Group>
        </Stack>
      </Card>
    </Container>
  );
}
