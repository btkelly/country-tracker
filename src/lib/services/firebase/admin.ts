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

import { App, applicationDefault, getApps, initializeApp } from 'firebase-admin/app';
import { Auth, getAuth } from 'firebase-admin/auth';
import { Firestore, getFirestore } from 'firebase-admin/firestore';

let _adminApp: App | null = null;
let _adminAuth: Auth | null = null;
let _adminDb: Firestore | null = null;

/**
 * Lazily initializes the Firebase Admin SDK using Google Cloud Application Default Credentials (ADC).
 * On Cloud Run, this automatically uses the attached least-privilege runtime service account.
 */
function getAdminApp(): App {
  if (!_adminApp) {
    const existing = getApps();
    if (existing.length > 0) {
      _adminApp = existing[0];
    } else {
      _adminApp = initializeApp({
        credential: applicationDefault(),
        projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
      });
    }
  }
  return _adminApp;
}

export function getAdminAuth(): Auth {
  if (!_adminAuth) {
    _adminAuth = getAuth(getAdminApp());
  }
  return _adminAuth;
}

export function getAdminDb(): Firestore {
  if (!_adminDb) {
    _adminDb = getFirestore(getAdminApp());
  }
  return _adminDb;
}

/**
 * Cryptographically verifies a client-supplied Firebase ID Token (JWT) on the server
 * and returns the authenticated user's UID, or null if missing/invalid.
 */
export async function verifyFirebaseIdToken(idToken?: string | null): Promise<string | null> {
  if (!idToken || typeof idToken !== 'string') {
    return null;
  }
  if (idToken.split('.').length !== 3) {
    return null;
  }
  try {
    const decoded = await getAdminAuth().verifyIdToken(idToken);
    return decoded.uid;
  } catch (error) {
    console.error('Failed to verify Firebase ID token:', error);
    return null;
  }
}

/**
 * Fetches a user document from Firestore via Admin SDK.
 */
export async function getAdminUserProfile(uid: string): Promise<Record<string, unknown> | null> {
  const snap = await getAdminDb().collection('users').doc(uid).get();
  return snap.exists ? (snap.data() as Record<string, unknown>) : null;
}

/**
 * Fetches all user documents for server-side leaderboard computation via Admin SDK.
 */
export async function getAdminLeaderboardData(): Promise<Record<string, unknown>[]> {
  const snapshot = await getAdminDb().collection('users').get();
  const leaderboard = snapshot.docs.map((docSnap) => {
    const data = docSnap.data();
    const visitedCountries = Array.isArray(data.visitedCountries) ? data.visitedCountries : [];
    return {
      uid: (data.uid as string) || docSnap.id,
      displayName: (data.displayName as string) || 'Anonymous',
      photoURL: (data.photoURL as string) || null,
      visitedCountries,
      count: visitedCountries.length,
      privacy: data.privacy,
    };
  });
  return leaderboard.sort((a, b) => b.count - a.count);
}

/**
 * Resolves the set of accepted friend UIDs for a given user via Admin SDK.
 */
export async function getAdminUserFriendIds(userId: string): Promise<Set<string>> {
  const friendsRef = getAdminDb().collection('friends');
  const [snap1, snap2] = await Promise.all([
    friendsRef.where('requesterId', '==', userId).where('status', '==', 'accepted').get(),
    friendsRef.where('receiverId', '==', userId).where('status', '==', 'accepted').get(),
  ]);

  const friendIds = new Set<string>();
  snap1.docs.forEach((d) => {
    const data = d.data();
    if (typeof data.receiverId === 'string') friendIds.add(data.receiverId);
  });
  snap2.docs.forEach((d) => {
    const data = d.data();
    if (typeof data.requesterId === 'string') friendIds.add(data.requesterId);
  });
  return friendIds;
}

/**
 * Fetches group member records for a group via Admin SDK.
 */
export async function getAdminGroupMembers(groupId: string): Promise<Record<string, unknown>[]> {
  const snapshot = await getAdminDb()
    .collection('group_members')
    .where('groupId', '==', groupId)
    .get();
  return snapshot.docs.map((d) => d.data() as Record<string, unknown>);
}

/**
 * Fetches a group document by ID via Admin SDK.
 */
export async function getAdminGroupById(groupId: string): Promise<Record<string, unknown> | null> {
  const snap = await getAdminDb().collection('groups').doc(groupId).get();
  return snap.exists ? { id: snap.id, ...(snap.data() as Record<string, unknown>) } : null;
}
