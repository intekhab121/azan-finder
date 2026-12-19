import type {
  DuplicateCandidate,
  ExternalPlaceRecord,
  MasjidRecord,
} from '../types.ts';

export interface UnifiedDiscoveryItem {
  id: string;
  isVerified: boolean;
  canonicalMasjidId: string | null;
  googlePlaceId: string | null;
  name: string;
  address: string;
  latitude: number;
  longitude: number;
  distanceMeters: number;
  verificationStatus: 'verified' | 'unlisted';
  masjid?: MasjidRecord;
}

export interface DeduplicationResult {
  items: UnifiedDiscoveryItem[];
  duplicateCandidates: DuplicateCandidate[];
}

const GENERIC_MOSQUE_WORDS = new Set([
  'masjid',
  'mosque',
  'masjeed',
  'jamia',
  'jama',
  'jame',
  'markaz',
  'eidgah',
  'sunni',
  'ahle',
  'hadith',
  'hanafi',
  'shia',
]);

export function haversineDistanceMeters(
  lat1: number,
  lon1: number,
  lat2: number,
  lon2: number
): number {
  const R = 6371000;
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

export function normalizeText(input: string): string {
  return input
    .toLowerCase()
    .replace(/[^a-z0-9\s]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function tokenizeDistinctive(input: string): Set<string> {
  const tokens = normalizeText(input).split(' ').filter(Boolean);
  const distinctive = tokens.filter((t) => !GENERIC_MOSQUE_WORDS.has(t));
  return new Set(distinctive.length > 0 ? distinctive : tokens);
}

export function computeNameSimilarity(nameA: string, nameB: string): number {
  const normA = normalizeText(nameA);
  const normB = normalizeText(nameB);
  if (!normA || !normB) return 0;
  if (normA === normB) return 1;

  const tokensA = tokenizeDistinctive(normA);
  const tokensB = tokenizeDistinctive(normB);
  let intersection = 0;
  for (const t of tokensA) {
    if (tokensB.has(t)) intersection++;
  }
  const union = new Set([...tokensA, ...tokensB]).size;
  return union === 0 ? 0 : intersection / union;
}

export function computeAddressSimilarity(addrA: string, addrB: string): number {
  const tokensA = new Set(normalizeText(addrA).split(' ').filter((t) => t.length > 2));
  const tokensB = new Set(normalizeText(addrB).split(' ').filter((t) => t.length > 2));
  if (tokensA.size === 0 || tokensB.size === 0) return 0;
  let intersection = 0;
  for (const t of tokensA) {
    if (tokensB.has(t)) intersection++;
  }
  return intersection / new Set([...tokensA, ...tokensB]).size;
}

/**
 * Merges verified internal masjids and Google Places external results into one
 * canonical list sorted nearest-to-farthest without duplicating physical mosques.
 * Uncertain matches are never auto-merged; they are returned as duplicateCandidates.
 */
export function mergeAndDeduplicateResults(params: {
  internalMasjids: MasjidRecord[];
  externalPlaces: ExternalPlaceRecord[];
  externalPlaceMap: Record<string, string>; // googlePlaceId -> masjidId
  userLat: number;
  userLng: number;
}): DeduplicationResult {
  const { internalMasjids, externalPlaces, externalPlaceMap, userLat, userLng } = params;

  const verifiedMasjids = internalMasjids.filter(
    (m) => m.verificationStatus === 'verified'
  );

  const items: UnifiedDiscoveryItem[] = verifiedMasjids.map((m) => ({
    id: m.masjidId,
    isVerified: true,
    canonicalMasjidId: m.masjidId,
    googlePlaceId: m.googlePlaceId ?? null,
    name: m.name,
    address: m.address,
    latitude: m.latitude,
    longitude: m.longitude,
    distanceMeters: haversineDistanceMeters(userLat, userLng, m.latitude, m.longitude),
    verificationStatus: 'verified',
    masjid: m,
  }));

  const verifiedById = new Map(verifiedMasjids.map((m) => [m.masjidId, m]));
  const seenPlaceIds = new Set<string>();
  const duplicateCandidates: DuplicateCandidate[] = [];

  for (const place of externalPlaces) {
    if (seenPlaceIds.has(place.googlePlaceId)) {
      continue;
    }
    seenPlaceIds.add(place.googlePlaceId);

    // 1. Explicit canonical mapping via googlePlaceId
    const mappedMasjidId = externalPlaceMap[place.googlePlaceId];
    if (mappedMasjidId && verifiedById.has(mappedMasjidId)) {
      continue; // Already represented by verified green marker
    }

    const directPlaceMatch = verifiedMasjids.find(
      (m) => m.googlePlaceId && m.googlePlaceId === place.googlePlaceId
    );
    if (directPlaceMatch) {
      continue;
    }

    // 2. Coordinate + name + address similarity check against verified masjids
    let matchedVerified = false;
    for (const m of verifiedMasjids) {
      const dist = haversineDistanceMeters(
        m.latitude,
        m.longitude,
        place.latitude,
        place.longitude
      );
      const nameSim = computeNameSimilarity(m.name, place.name);
      const addrSim = computeAddressSimilarity(m.address, place.address);

      // High-confidence physical match: <= 80m and strong name or address match
      if (dist <= 80 && (nameSim >= 0.72 || (nameSim >= 0.5 && addrSim >= 0.45))) {
        matchedVerified = true;
        break;
      }

      // Uncertain physical match: <= 150m with moderate name similarity -> keep separate & flag!
      if (dist <= 150 && nameSim >= 0.4) {
        duplicateCandidates.push({
          candidateId: `${m.masjidId}__${place.googlePlaceId}`,
          existingMasjidId: m.masjidId,
          googlePlaceId: place.googlePlaceId,
          candidateName: place.name,
          distanceMeters: Math.round(dist),
          nameSimilarity: Number(nameSim.toFixed(2)),
          status: 'open',
        });
      }
    }

    if (!matchedVerified) {
      items.push({
        id: `ext_${place.googlePlaceId}`,
        isVerified: false,
        canonicalMasjidId: null,
        googlePlaceId: place.googlePlaceId,
        name: place.name,
        address: place.address,
        latitude: place.latitude,
        longitude: place.longitude,
        distanceMeters: haversineDistanceMeters(userLat, userLng, place.latitude, place.longitude),
        verificationStatus: 'unlisted',
      });
    }
  }

  // Sort nearest to farthest; break exact distance ties by verified priority
  items.sort((a, b) => {
    const diff = a.distanceMeters - b.distanceMeters;
    if (Math.abs(diff) > 1) return diff;
    if (a.isVerified !== b.isVerified) return a.isVerified ? -1 : 1;
    return a.name.localeCompare(b.name);
  });

  return { items, duplicateCandidates };
}

/**
 * Checks if a newly submitted mosque registration conflicts with an existing registered mosque.
 */
export function detectDuplicateRegistration(
  candidate: Pick<MasjidRecord, 'name' | 'latitude' | 'longitude' | 'googlePlaceId'>,
  existingMasjids: MasjidRecord[]
): { isLikelyDuplicate: boolean; matchedMasjid?: MasjidRecord; distanceMeters?: number; similarity?: number } {
  for (const existing of existingMasjids) {
    if (existing.verificationStatus === 'rejected') continue;
    if (
      candidate.googlePlaceId &&
      existing.googlePlaceId &&
      candidate.googlePlaceId === existing.googlePlaceId
    ) {
      return { isLikelyDuplicate: true, matchedMasjid: existing, distanceMeters: 0, similarity: 1 };
    }
    const dist = haversineDistanceMeters(
      candidate.latitude,
      candidate.longitude,
      existing.latitude,
      existing.longitude
    );
    const sim = computeNameSimilarity(candidate.name, existing.name);
    if (dist <= 100 && sim >= 0.65) {
      return {
        isLikelyDuplicate: true,
        matchedMasjid: existing,
        distanceMeters: Math.round(dist),
        similarity: Number(sim.toFixed(2)),
      };
    }
  }
  return { isLikelyDuplicate: false };
}
