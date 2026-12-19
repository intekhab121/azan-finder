import type { ExternalPlaceRecord } from '../types.ts';

export interface PlacesCacheStore {
  getCachedTile(tileKey: string, maxAgeMs: number): Promise<ExternalPlaceRecord[] | null>;
  saveCachedTile(tileKey: string, places: ExternalPlaceRecord[]): Promise<void>;
}

/**
 * Computes a coarse ~1.2km geohash-like tile key to share Google Places API
 * responses across nearby queries and keep API usage within trial/free credits.
 */
export function buildPlacesTileKey(lat: number, lng: number, keyword?: string): string {
  const latBucket = Math.round(lat * 100) / 100;
  const lngBucket = Math.round(lng * 100) / 100;
  const kw = (keyword ?? 'nearby').toLowerCase().replace(/[^a-z0-9]/g, '_');
  return `${latBucket}_${lngBucket}_${kw}`;
}

export async function searchPlacesWithTileCache(params: {
  cacheStore: PlacesCacheStore;
  fetcher: (lat: number, lng: number, keyword?: string) => Promise<ExternalPlaceRecord[]>;
  lat: number;
  lng: number;
  keyword?: string;
  ttlMs?: number;
}): Promise<{ places: ExternalPlaceRecord[]; fromCache: boolean; unavailable: boolean }> {
  const ttlMs = params.ttlMs ?? 15 * 60 * 1000;
  const tileKey = buildPlacesTileKey(params.lat, params.lng, params.keyword);

  const cached = await params.cacheStore.getCachedTile(tileKey, ttlMs);
  if (cached) {
    return { places: cached, fromCache: true, unavailable: false };
  }

  try {
    const fresh = await params.fetcher(params.lat, params.lng, params.keyword);
    await params.cacheStore.saveCachedTile(tileKey, fresh);
    return { places: fresh, fromCache: false, unavailable: false };
  } catch {
    // Graceful fallback when Google Places API is unavailable or quota-limited
    return { places: [], fromCache: false, unavailable: true };
  }
}
