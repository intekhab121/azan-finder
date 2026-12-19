import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineSecret } from 'firebase-functions/params';
import { FirestoreBackendStore } from './firestoreStores.ts';
import { AuthError } from './services/rbacService.ts';
import { updateMasjidTimetable, ValidationError } from './services/timetableService.ts';
import {
  reviewMasjidVerification,
  reviewOrganizationVerification,
  resolveDuplicateCandidate,
} from './services/verificationService.ts';
import { switchActivePrayerMasjid } from './services/activeMosqueService.ts';
import { publishAnnouncement } from './services/announcementService.ts';
import { searchPlacesWithTileCache } from './services/placesProxyService.ts';
import { interpretAssistantQuery } from './services/aiProxyService.ts';
import { mergeAndDeduplicateResults } from './services/dedupService.ts';
import type { ExternalPlaceRecord, MasjidRecord } from './types.ts';

initializeApp();
const store = new FirestoreBackendStore();

const GOOGLE_PLACES_SERVER_KEY = defineSecret('GOOGLE_PLACES_SERVER_KEY');
const GEMINI_API_KEY = defineSecret('GEMINI_API_KEY');

function toHttpsError(err: unknown): HttpsError {
  if (err instanceof AuthError) {
    const code =
      err.code === 'UNAUTHENTICATED'
        ? 'unauthenticated'
        : err.code === 'NOT_FOUND'
          ? 'not-found'
          : err.code === 'RESOURCE_EXHAUSTED'
            ? 'resource-exhausted'
            : err.code === 'INVALID_ARGUMENT'
              ? 'invalid-argument'
              : 'permission-denied';
    return new HttpsError(code, err.message);
  }
  if (err instanceof ValidationError) {
    return new HttpsError('invalid-argument', err.message, { warnings: err.warnings });
  }
  return new HttpsError('internal', 'Unexpected server error.');
}

export const publishMasjidTimetable = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  try {
    return await updateMasjidTimetable(store, {
      ...request.data,
      actorUid: request.auth.uid,
      hasSuperAdminClaim: request.auth.token.superAdmin === true,
    });
  } catch (err) {
    throw toHttpsError(err);
  }
});

export const verifyMasjidApplication = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  try {
    await reviewMasjidVerification(store, {
      actorUid: request.auth.uid,
      hasSuperAdminClaim: request.auth.token.superAdmin === true,
      masjidId: request.data.masjidId,
      decision: request.data.decision,
      googlePlaceId: request.data.googlePlaceId,
      notes: request.data.notes,
    });
    return { ok: true };
  } catch (err) {
    throw toHttpsError(err);
  }
});

export const verifyOrganizationApplication = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  try {
    await reviewOrganizationVerification(store, {
      actorUid: request.auth.uid,
      hasSuperAdminClaim: request.auth.token.superAdmin === true,
      organizationId: request.data.organizationId,
      ownerUid: request.data.ownerUid,
      decision: request.data.decision,
      notes: request.data.notes,
    });
    return { ok: true };
  } catch (err) {
    throw toHttpsError(err);
  }
});

export const resolveMasjidDuplicate = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  try {
    await resolveDuplicateCandidate(store, {
      actorUid: request.auth.uid,
      hasSuperAdminClaim: request.auth.token.superAdmin === true,
      candidateId: request.data.candidateId,
      resolution: request.data.resolution,
    });
    return { ok: true };
  } catch (err) {
    throw toHttpsError(err);
  }
});

export const setActivePrayerMosque = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  try {
    return await switchActivePrayerMasjid(store, {
      uid: request.auth.uid,
      newActiveMasjidId: request.data.activeMasjidId ?? null,
      alertsEnabled: Boolean(request.data.alertsEnabled),
      reminderOffsetsMinutes: request.data.reminderOffsetsMinutes ?? [15],
      enabledPrayers: request.data.enabledPrayers ?? [
        'fajr',
        'dhuhr',
        'asr',
        'maghrib',
        'isha',
        'jumuah',
      ],
    });
  } catch (err) {
    throw toHttpsError(err);
  }
});

export const createOfficialAnnouncement = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in required.');
  try {
    return await publishAnnouncement(store, {
      actorUid: request.auth.uid,
      sourceType: request.data.sourceType,
      sourceId: request.data.sourceId,
      category: request.data.category,
      title: request.data.title,
      description: request.data.description,
      mediaUrls: request.data.mediaUrls,
      isImportantPush: Boolean(request.data.isImportantPush),
    });
  } catch (err) {
    throw toHttpsError(err);
  }
});

export const discoverMosques = onCall(
  { secrets: [GOOGLE_PLACES_SERVER_KEY] },
  async (request) => {
    const lat = Number(request.data.latitude);
    const lng = Number(request.data.longitude);
    const keyword = typeof request.data.query === 'string' ? request.data.query.trim() : '';

    if (Number.isNaN(lat) || Number.isNaN(lng)) {
      throw new HttpsError('invalid-argument', 'Valid latitude and longitude are required.');
    }

    const db = getFirestore();
    const verifiedSnap = await db
      .collection('masjids')
      .where('verificationStatus', '==', 'verified')
      .limit(100)
      .get();
    const internalMasjids = verifiedSnap.docs
      .map((d) => d.data() as MasjidRecord)
      .filter((m) => !keyword || m.nameNormalized.includes(keyword.toLowerCase()));

    const placeLinksSnap = await db.collection('masjid_external_places').limit(200).get();
    const externalPlaceMap: Record<string, string> = {};
    for (const doc of placeLinksSnap.docs) {
      externalPlaceMap[doc.id] = doc.data().masjidId as string;
    }

    const apiKey = GOOGLE_PLACES_SERVER_KEY.value();
    const placesResult = await searchPlacesWithTileCache({
      cacheStore: store,
      lat,
      lng,
      keyword: keyword || undefined,
      fetcher: async (qLat, qLng, kw) => {
        if (!apiKey) return [];
        const text = kw ? `${kw} mosque` : 'mosque masjid';
        const url = `https://maps.googleapis.com/maps/api/place/nearbysearch/json?location=${qLat},${qLng}&radius=5000&type=mosque&keyword=${encodeURIComponent(text)}&key=${apiKey}`;
        const res = await fetch(url);
        if (!res.ok) throw new Error(`Places HTTP ${res.status}`);
        const json = (await res.json()) as {
          results?: Array<{
            place_id: string;
            name: string;
            vicinity?: string;
            geometry?: { location?: { lat: number; lng: number } };
          }>;
        };
        return (json.results ?? []).map(
          (r): ExternalPlaceRecord => ({
            googlePlaceId: r.place_id,
            name: r.name,
            address: r.vicinity ?? 'Google Maps Location',
            latitude: r.geometry?.location?.lat ?? qLat,
            longitude: r.geometry?.location?.lng ?? qLng,
          })
        );
      },
    });

    const dedup = mergeAndDeduplicateResults({
      internalMasjids,
      externalPlaces: placesResult.places,
      externalPlaceMap,
      userLat: lat,
      userLng: lng,
    });

    return {
      items: dedup.items,
      duplicateCandidatesCount: dedup.duplicateCandidates.length,
      placesUnavailable: placesResult.unavailable,
      fromPlacesCache: placesResult.fromCache,
    };
  }
);

export const askMasjidAssistant = onCall(
  { secrets: [GEMINI_API_KEY] },
  async (request) => {
    const query = typeof request.data?.query === 'string' ? request.data.query : '';
    const decision = interpretAssistantQuery(query);
    return {
      ...decision,
      aiModelUsed: false,
      note: GEMINI_API_KEY.value()
        ? 'Handled locally at zero cost; LLM fallback ready.'
        : 'Local zero-cost deterministic assistant.',
    };
  }
);
