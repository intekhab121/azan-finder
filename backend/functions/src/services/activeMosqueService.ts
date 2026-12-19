import { assertActiveUser, AuthError, type RbacStore } from './rbacService.ts';

export interface ActivePrayerMosqueRecord {
  uid: string;
  activeMasjidId: string | null;
  alertsEnabled: boolean;
  reminderOffsetsMinutes: number[];
  enabledPrayers: string[];
  updatedAtIso: string;
}

export interface ActiveMosqueStore extends RbacStore {
  getActivePrayerMosque(uid: string): Promise<ActivePrayerMosqueRecord | null>;
  setActivePrayerMosque(record: ActivePrayerMosqueRecord): Promise<void>;
}

/**
 * Enforces the mandatory Single Active Prayer Alert Masjid rule.
 * Switching active mosque replaces the single active ID and instructs the client
 * to cancel previously scheduled local notifications before scheduling new ones.
 */
export async function switchActivePrayerMasjid(
  store: ActiveMosqueStore,
  params: {
    uid: string;
    newActiveMasjidId: string | null;
    alertsEnabled: boolean;
    reminderOffsetsMinutes: number[];
    enabledPrayers: string[];
  }
): Promise<{
  record: ActivePrayerMosqueRecord;
  previousMasjidId: string | null;
  shouldCancelPreviousAlarms: boolean;
}> {
  await assertActiveUser(store, params.uid);

  if (params.newActiveMasjidId) {
    const masjid = await store.getMasjid(params.newActiveMasjidId);
    if (!masjid) {
      throw new AuthError('NOT_FOUND', 'Selected mosque does not exist.');
    }
    if (masjid.verificationStatus !== 'verified') {
      throw new AuthError(
        'PERMISSION_DENIED',
        'Prayer alerts can only be activated for verified mosques.'
      );
    }
  }

  const prev = await store.getActivePrayerMosque(params.uid);
  const previousMasjidId = prev?.activeMasjidId ?? null;
  const shouldCancelPreviousAlarms =
    previousMasjidId !== null &&
    (previousMasjidId !== params.newActiveMasjidId || !params.alertsEnabled);

  const record: ActivePrayerMosqueRecord = {
    uid: params.uid,
    activeMasjidId: params.alertsEnabled ? params.newActiveMasjidId : null,
    alertsEnabled: params.alertsEnabled && params.newActiveMasjidId !== null,
    reminderOffsetsMinutes:
      params.reminderOffsetsMinutes.length > 0 ? params.reminderOffsetsMinutes : [15],
    enabledPrayers:
      params.enabledPrayers.length > 0
        ? params.enabledPrayers
        : ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'jumuah'],
    updatedAtIso: new Date().toISOString(),
  };

  await store.setActivePrayerMosque(record);
  return { record, previousMasjidId, shouldCancelPreviousAlarms };
}
