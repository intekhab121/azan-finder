import type { AuditLogEntry, PrayerTimings, ScheduleType } from '../types.ts';
import { assertAuthorizedMasjidAdmin, type RbacStore } from './rbacService.ts';

export class ValidationError extends Error {
  readonly warnings: string[];
  constructor(message: string, warnings: string[] = []) {
    super(message);
    this.warnings = warnings;
  }
}

export interface TimetableStore extends RbacStore {
  getTimings(masjidId: string): Promise<PrayerTimings | null>;
  saveTimings(timings: PrayerTimings): Promise<void>;
  appendTimetableHistory(entry: {
    historyId: string;
    masjidId: string;
    version: number;
    previousTimings: PrayerTimings | null;
    newTimings: PrayerTimings;
    changeSummary: string;
    changedByUid: string;
    changedAtIso: string;
  }): Promise<void>;
  appendAuditLog(entry: AuditLogEntry): Promise<void>;
}

export function parseHHmm(value: string): number {
  const match = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(value.trim());
  if (!match) {
    throw new ValidationError(`Invalid time format "${value}". Expected HH:mm (24h).`);
  }
  return Number(match[1]) * 60 + Number(match[2]);
}

export interface UpdateTimetableInput {
  masjidId: string;
  actorUid: string;
  hasSuperAdminClaim?: boolean;
  timezone: string;
  scheduleType: ScheduleType;
  fajrAdhan: string;
  fajrJamaat: string;
  dhuhrAdhan: string;
  dhuhrJamaat: string;
  asrAdhan: string;
  asrJamaat: string;
  maghribAdhan: string;
  maghribJamaat: string;
  ishaAdhan: string;
  ishaJamaat: string;
  jumuahAdhan: string;
  jumuahJamaat: string;
  confirmUnusualChange?: boolean;
  changeSummary?: string;
}

const PRAYER_PAIRS: Array<[keyof UpdateTimetableInput, keyof UpdateTimetableInput, string]> = [
  ['fajrAdhan', 'fajrJamaat', 'Fajr'],
  ['dhuhrAdhan', 'dhuhrJamaat', 'Dhuhr'],
  ['asrAdhan', 'asrJamaat', 'Asr'],
  ['maghribAdhan', 'maghribJamaat', 'Maghrib'],
  ['ishaAdhan', 'ishaJamaat', 'Isha'],
  ['jumuahAdhan', 'jumuahJamaat', "Jumu'ah"],
];

export async function updateMasjidTimetable(
  store: TimetableStore,
  input: UpdateTimetableInput
): Promise<{ timings: PrayerTimings; warnings: string[] }> {
  await assertAuthorizedMasjidAdmin(
    store,
    input.actorUid,
    input.masjidId,
    Boolean(input.hasSuperAdminClaim)
  );

  const warnings: string[] = [];
  for (const [adhanKey, jamaatKey, label] of PRAYER_PAIRS) {
    const adhanMins = parseHHmm(String(input[adhanKey]));
    const jamaatMins = parseHHmm(String(input[jamaatKey]));
    if (jamaatMins < adhanMins) {
      throw new ValidationError(`${label} Jamaat cannot be earlier than ${label} Adhan.`);
    }
    if (jamaatMins - adhanMins > 90) {
      warnings.push(`${label} Jamaat is more than 90 minutes after Adhan.`);
    }
  }

  const fajrM = parseHHmm(input.fajrJamaat);
  const dhuhrM = parseHHmm(input.dhuhrJamaat);
  const asrM = parseHHmm(input.asrJamaat);
  const maghribM = parseHHmm(input.maghribJamaat);
  const ishaM = parseHHmm(input.ishaJamaat);

  if (!(fajrM < dhuhrM && dhuhrM < asrM && asrM < maghribM && maghribM < ishaM)) {
    throw new ValidationError(
      'Prayer sequence invalid: Fajr < Dhuhr < Asr < Maghrib < Isha must hold.'
    );
  }

  const previous = await store.getTimings(input.masjidId);
  if (previous) {
    for (const [, jamaatKey, label] of PRAYER_PAIRS) {
      const prevM = parseHHmm(String(previous[jamaatKey as keyof PrayerTimings]));
      const nextM = parseHHmm(String(input[jamaatKey]));
      if (Math.abs(nextM - prevM) > 45) {
        warnings.push(`${label} Jamaat shifted by ${Math.abs(nextM - prevM)} minutes.`);
      }
    }
  }

  if (warnings.length > 0 && !input.confirmUnusualChange) {
    throw new ValidationError(
      'Unusual timetable change detected. Explicit confirmation required.',
      warnings
    );
  }

  const nowIso = new Date().toISOString();
  const nextVersion = (previous?.version ?? 0) + 1;
  const nextTimings: PrayerTimings = {
    masjidId: input.masjidId,
    timezone: input.timezone,
    fajrAdhan: input.fajrAdhan,
    fajrJamaat: input.fajrJamaat,
    dhuhrAdhan: input.dhuhrAdhan,
    dhuhrJamaat: input.dhuhrJamaat,
    asrAdhan: input.asrAdhan,
    asrJamaat: input.asrJamaat,
    maghribAdhan: input.maghribAdhan,
    maghribJamaat: input.maghribJamaat,
    ishaAdhan: input.ishaAdhan,
    ishaJamaat: input.ishaJamaat,
    jumuahAdhan: input.jumuahAdhan,
    jumuahJamaat: input.jumuahJamaat,
    scheduleType: input.scheduleType,
    version: nextVersion,
    updatedByUid: input.actorUid,
    updatedAtIso: nowIso,
  };

  await store.saveTimings(nextTimings);
  await store.appendTimetableHistory({
    historyId: `${input.masjidId}_v${nextVersion}`,
    masjidId: input.masjidId,
    version: nextVersion,
    previousTimings: previous,
    newTimings: nextTimings,
    changeSummary: input.changeSummary ?? `Timetable v${nextVersion} published`,
    changedByUid: input.actorUid,
    changedAtIso: nowIso,
  });
  await store.appendAuditLog({
    logId: `audit_tt_${input.masjidId}_${nextVersion}_${Date.now()}`,
    actorUid: input.actorUid,
    actorRole: 'mosque_admin',
    action: 'TIMETABLE_UPDATED',
    targetType: 'prayer_timings',
    targetId: input.masjidId,
    metadata: { version: nextVersion, warnings },
    createdAtIso: nowIso,
  });

  return { timings: nextTimings, warnings };
}
