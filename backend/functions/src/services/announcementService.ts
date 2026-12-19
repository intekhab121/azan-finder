import type { AnnouncementRecord } from '../types.ts';
import {
  assertAuthorizedMasjidAdmin,
  assertVerifiedOrganizationAdmin,
  AuthError,
  type RbacStore,
} from './rbacService.ts';

export interface AnnouncementStore extends RbacStore {
  countRecentPostsBySource(
    sourceType: 'masjid' | 'organization',
    sourceId: string,
    sinceMs: number
  ): Promise<number>;
  saveAnnouncement(record: AnnouncementRecord): Promise<void>;
  getEligibleSubscriberTokens(
    sourceType: 'masjid' | 'organization',
    sourceId: string
  ): Promise<string[]>;
  sendPushMulticast(
    tokens: string[],
    payload: { title: string; body: string; data: Record<string, string> }
  ): Promise<number>;
}

const MAX_POSTS_PER_HOUR = 10;

export async function publishAnnouncement(
  store: AnnouncementStore,
  params: {
    actorUid: string;
    sourceType: 'masjid' | 'organization';
    sourceId: string;
    category: AnnouncementRecord['category'];
    title: string;
    description: string;
    mediaUrls?: string[];
    isImportantPush: boolean;
  }
): Promise<{ announcement: AnnouncementRecord; pushSentCount: number }> {
  if (!params.title.trim() || !params.description.trim()) {
    throw new AuthError('INVALID_ARGUMENT', 'Title and description are required.');
  }

  let sourceName: string;
  if (params.sourceType === 'masjid') {
    const masjid = await assertAuthorizedMasjidAdmin(
      store,
      params.actorUid,
      params.sourceId
    );
    if (masjid.verificationStatus !== 'verified') {
      throw new AuthError(
        'PERMISSION_DENIED',
        'Only verified mosques can publish official announcements.'
      );
    }
    sourceName = masjid.name;
  } else {
    const org = await assertVerifiedOrganizationAdmin(
      store,
      params.actorUid,
      params.sourceId
    );
    sourceName = org.name;
  }

  // Basic spam rate limiting per source
  const oneHourAgo = Date.now() - 3600 * 1000;
  const recentCount = await store.countRecentPostsBySource(
    params.sourceType,
    params.sourceId,
    oneHourAgo
  );
  if (recentCount >= MAX_POSTS_PER_HOUR) {
    throw new AuthError(
      'RESOURCE_EXHAUSTED',
      'Hourly announcement limit reached. Please wait before posting again.'
    );
  }

  const announcement: AnnouncementRecord = {
    announcementId: `ann_${params.sourceType}_${params.sourceId}_${Date.now()}`,
    sourceType: params.sourceType,
    sourceId: params.sourceId,
    sourceName,
    authorUid: params.actorUid,
    category: params.category,
    title: params.title.trim(),
    description: params.description.trim(),
    mediaUrls: params.mediaUrls ?? [],
    isImportantPush: params.isImportantPush,
    status: 'active',
    createdAtMs: Date.now(),
  };

  await store.saveAnnouncement(announcement);

  // Only push-notify when explicitly marked important AND respecting user preferences
  let pushSentCount = 0;
  if (params.isImportantPush) {
    const tokens = await store.getEligibleSubscriberTokens(
      params.sourceType,
      params.sourceId
    );
    if (tokens.length > 0) {
      pushSentCount = await store.sendPushMulticast(tokens, {
        title: `${sourceName}: ${announcement.title}`,
        body: announcement.description.slice(0, 140),
        data: {
          announcementId: announcement.announcementId,
          sourceType: params.sourceType,
          sourceId: params.sourceId,
        },
      });
    }
  }

  return { announcement, pushSentCount };
}
