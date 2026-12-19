import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import type {
  AnnouncementRecord,
  AuditLogEntry,
  DuplicateCandidate,
  ExternalPlaceRecord,
  MasjidRecord,
  OrganizationRecord,
  PrayerTimings,
  UserRecord,
  VerificationStatus,
} from './types.ts';
import type { TimetableStore } from './services/timetableService.ts';
import type { VerificationStore } from './services/verificationService.ts';
import type { ActiveMosqueStore, ActivePrayerMosqueRecord } from './services/activeMosqueService.ts';
import type { AnnouncementStore } from './services/announcementService.ts';
import type { PlacesCacheStore } from './services/placesProxyService.ts';

export class FirestoreBackendStore
  implements
    TimetableStore,
    VerificationStore,
    ActiveMosqueStore,
    AnnouncementStore,
    PlacesCacheStore
{
  private get db() {
    return getFirestore();
  }

  async getUser(uid: string): Promise<UserRecord | null> {
    const snap = await this.db.collection('users').doc(uid).get();
    return snap.exists ? (snap.data() as UserRecord) : null;
  }

  async isMasjidAdmin(masjidId: string, uid: string): Promise<boolean> {
    const snap = await this.db
      .collection('masjid_admins')
      .doc(`${masjidId}_${uid}`)
      .get();
    return snap.exists && snap.data()?.isActive === true;
  }

  async isOrgAdmin(organizationId: string, uid: string): Promise<boolean> {
    const snap = await this.db
      .collection('organization_admins')
      .doc(`${organizationId}_${uid}`)
      .get();
    return snap.exists && snap.data()?.isActive === true;
  }

  async getMasjid(masjidId: string): Promise<MasjidRecord | null> {
    const snap = await this.db.collection('masjids').doc(masjidId).get();
    return snap.exists ? (snap.data() as MasjidRecord) : null;
  }

  async getOrganization(organizationId: string): Promise<OrganizationRecord | null> {
    const snap = await this.db.collection('organizations').doc(organizationId).get();
    return snap.exists ? (snap.data() as OrganizationRecord) : null;
  }

  async getTimings(masjidId: string): Promise<PrayerTimings | null> {
    const snap = await this.db.collection('prayer_timings').doc(masjidId).get();
    return snap.exists ? (snap.data() as PrayerTimings) : null;
  }

  async saveTimings(timings: PrayerTimings): Promise<void> {
    await this.db
      .collection('prayer_timings')
      .doc(timings.masjidId)
      .set({ ...timings, updatedAt: FieldValue.serverTimestamp() });
  }

  async appendTimetableHistory(entry: {
    historyId: string;
    masjidId: string;
    version: number;
    previousTimings: PrayerTimings | null;
    newTimings: PrayerTimings;
    changeSummary: string;
    changedByUid: string;
    changedAtIso: string;
  }): Promise<void> {
    await this.db
      .collection('timetable_history')
      .doc(entry.historyId)
      .set({ ...entry, changedAt: FieldValue.serverTimestamp() });
  }

  async updateMasjidStatus(masjidId: string, status: VerificationStatus): Promise<void> {
    await this.db
      .collection('masjids')
      .doc(masjidId)
      .update({ verificationStatus: status, updatedAt: FieldValue.serverTimestamp() });
  }

  async grantMasjidOwner(masjidId: string, uid: string, grantedByUid: string): Promise<void> {
    await this.db.collection('masjid_admins').doc(`${masjidId}_${uid}`).set({
      masjidId,
      uid,
      adminRole: 'owner',
      addedByUid: grantedByUid,
      isActive: true,
      createdAt: FieldValue.serverTimestamp(),
    });
    const userRef = this.db.collection('users').doc(uid);
    const userSnap = await userRef.get();
    if (userSnap.exists && userSnap.data()?.role === 'user') {
      await userRef.update({ role: 'mosque_admin', updatedAt: FieldValue.serverTimestamp() });
    }
  }

  async linkExternalPlace(
    googlePlaceId: string,
    masjidId: string,
    linkedByUid: string
  ): Promise<void> {
    await this.db.collection('masjid_external_places').doc(googlePlaceId).set({
      googlePlaceId,
      masjidId,
      confidence: 1.0,
      matchMethod: 'admin_linked',
      linkedByUid,
      createdAt: FieldValue.serverTimestamp(),
    });
    await this.db.collection('masjids').doc(masjidId).update({
      googlePlaceId,
      updatedAt: FieldValue.serverTimestamp(),
    });
  }

  async updateOrganizationStatus(
    organizationId: string,
    status: VerificationStatus
  ): Promise<void> {
    await this.db
      .collection('organizations')
      .doc(organizationId)
      .update({ verificationStatus: status, updatedAt: FieldValue.serverTimestamp() });
  }

  async grantOrganizationOwner(
    organizationId: string,
    uid: string,
    grantedByUid: string
  ): Promise<void> {
    await this.db.collection('organization_admins').doc(`${organizationId}_${uid}`).set({
      organizationId,
      uid,
      role: 'owner',
      addedByUid: grantedByUid,
      isActive: true,
      createdAt: FieldValue.serverTimestamp(),
    });
    const userRef = this.db.collection('users').doc(uid);
    const userSnap = await userRef.get();
    if (userSnap.exists && userSnap.data()?.role === 'user') {
      await userRef.update({
        role: 'organization_admin',
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
  }

  async getDuplicateCandidate(candidateId: string): Promise<DuplicateCandidate | null> {
    const snap = await this.db.collection('duplicate_candidates').doc(candidateId).get();
    return snap.exists ? (snap.data() as DuplicateCandidate) : null;
  }

  async updateDuplicateCandidateStatus(
    candidateId: string,
    status: DuplicateCandidate['status']
  ): Promise<void> {
    await this.db
      .collection('duplicate_candidates')
      .doc(candidateId)
      .update({ status, updatedAt: FieldValue.serverTimestamp() });
  }

  async appendAuditLog(entry: AuditLogEntry): Promise<void> {
    await this.db
      .collection('audit_logs')
      .doc(entry.logId)
      .set({ ...entry, createdAt: FieldValue.serverTimestamp() });
  }

  async getActivePrayerMosque(uid: string): Promise<ActivePrayerMosqueRecord | null> {
    const snap = await this.db.collection('user_active_prayer_masjid').doc(uid).get();
    return snap.exists ? (snap.data() as ActivePrayerMosqueRecord) : null;
  }

  async setActivePrayerMosque(record: ActivePrayerMosqueRecord): Promise<void> {
    await this.db
      .collection('user_active_prayer_masjid')
      .doc(record.uid)
      .set({ ...record, updatedAt: FieldValue.serverTimestamp() });
  }

  async countRecentPostsBySource(
    sourceType: 'masjid' | 'organization',
    sourceId: string,
    sinceMs: number
  ): Promise<number> {
    const snap = await this.db
      .collection('announcements')
      .where('sourceType', '==', sourceType)
      .where('sourceId', '==', sourceId)
      .where('createdAtMs', '>=', sinceMs)
      .get();
    return snap.size;
  }

  async saveAnnouncement(record: AnnouncementRecord): Promise<void> {
    await this.db
      .collection('announcements')
      .doc(record.announcementId)
      .set({ ...record, createdAt: FieldValue.serverTimestamp() });
  }

  async getEligibleSubscriberTokens(
    sourceType: 'masjid' | 'organization',
    sourceId: string
  ): Promise<string[]> {
    const collection =
      sourceType === 'masjid' ? 'user_followed_masjids' : 'organization_followers';
    const field = sourceType === 'masjid' ? 'masjidId' : 'organizationId';
    const prefField =
      sourceType === 'masjid'
        ? 'mosqueAnnouncementsEnabled'
        : 'foundationAnnouncementsEnabled';

    const followers = await this.db.collection(collection).where(field, '==', sourceId).limit(500).get();
    const tokens: string[] = [];
    for (const doc of followers.docs) {
      const uid = doc.data().uid as string;
      const prefSnap = await this.db.collection('notification_preferences').doc(uid).get();
      const pref = prefSnap.data();
      if (pref && pref[prefField] === true && Array.isArray(pref.fcmTokens)) {
        for (const token of pref.fcmTokens) {
          if (typeof token === 'string' && token.length > 0) tokens.push(token);
        }
      }
    }
    return [...new Set(tokens)];
  }

  async sendPushMulticast(
    tokens: string[],
    payload: { title: string; body: string; data: Record<string, string> }
  ): Promise<number> {
    if (tokens.length === 0) return 0;
    const response = await getMessaging().sendEachForMulticast({
      tokens: tokens.slice(0, 500),
      notification: { title: payload.title, body: payload.body },
      data: payload.data,
    });
    return response.successCount;
  }

  async getCachedTile(
    tileKey: string,
    maxAgeMs: number
  ): Promise<ExternalPlaceRecord[] | null> {
    const snap = await this.db.collection('places_tile_cache').doc(tileKey).get();
    if (!snap.exists) return null;
    const data = snap.data();
    if (!data || typeof data.cachedAtMs !== 'number') return null;
    if (Date.now() - data.cachedAtMs > maxAgeMs) return null;
    return (data.places as ExternalPlaceRecord[]) ?? null;
  }

  async saveCachedTile(tileKey: string, places: ExternalPlaceRecord[]): Promise<void> {
    await this.db.collection('places_tile_cache').doc(tileKey).set({
      places,
      cachedAtMs: Date.now(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }
}
