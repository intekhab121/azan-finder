import type {
  AuditLogEntry,
  DuplicateCandidate,
  VerificationStatus,
} from '../types.ts';
import { assertSuperAdmin, AuthError, type RbacStore } from './rbacService.ts';

export interface VerificationStore extends RbacStore {
  updateMasjidStatus(masjidId: string, status: VerificationStatus): Promise<void>;
  grantMasjidOwner(masjidId: string, uid: string, grantedByUid: string): Promise<void>;
  linkExternalPlace(googlePlaceId: string, masjidId: string, linkedByUid: string): Promise<void>;
  updateOrganizationStatus(organizationId: string, status: VerificationStatus): Promise<void>;
  grantOrganizationOwner(organizationId: string, uid: string, grantedByUid: string): Promise<void>;
  getDuplicateCandidate(candidateId: string): Promise<DuplicateCandidate | null>;
  updateDuplicateCandidateStatus(
    candidateId: string,
    status: DuplicateCandidate['status']
  ): Promise<void>;
  appendAuditLog(entry: AuditLogEntry): Promise<void>;
}

export async function reviewMasjidVerification(
  store: VerificationStore,
  params: {
    actorUid: string;
    hasSuperAdminClaim: boolean;
    masjidId: string;
    decision: VerificationStatus;
    googlePlaceId?: string | null;
    notes?: string;
  }
): Promise<void> {
  await assertSuperAdmin(store, params.actorUid, params.hasSuperAdminClaim);
  const masjid = await store.getMasjid(params.masjidId);
  if (!masjid) {
    throw new AuthError('NOT_FOUND', 'Masjid not found.');
  }

  await store.updateMasjidStatus(params.masjidId, params.decision);
  if (params.decision === 'verified') {
    await store.grantMasjidOwner(params.masjidId, masjid.primaryAdminUid, params.actorUid);
    const placeId = params.googlePlaceId ?? masjid.googlePlaceId;
    if (placeId) {
      await store.linkExternalPlace(placeId, params.masjidId, params.actorUid);
    }
  }

  await store.appendAuditLog({
    logId: `audit_mv_${params.masjidId}_${Date.now()}`,
    actorUid: params.actorUid,
    actorRole: 'super_admin',
    action: `MASJID_${params.decision.toUpperCase()}`,
    targetType: 'masjid',
    targetId: params.masjidId,
    metadata: { notes: params.notes ?? '', googlePlaceId: params.googlePlaceId ?? null },
    createdAtIso: new Date().toISOString(),
  });
}

export async function reviewOrganizationVerification(
  store: VerificationStore,
  params: {
    actorUid: string;
    hasSuperAdminClaim: boolean;
    organizationId: string;
    ownerUid: string;
    decision: VerificationStatus;
    notes?: string;
  }
): Promise<void> {
  await assertSuperAdmin(store, params.actorUid, params.hasSuperAdminClaim);
  const org = await store.getOrganization(params.organizationId);
  if (!org) {
    throw new AuthError('NOT_FOUND', 'Organization not found.');
  }

  await store.updateOrganizationStatus(params.organizationId, params.decision);
  if (params.decision === 'verified') {
    await store.grantOrganizationOwner(
      params.organizationId,
      params.ownerUid,
      params.actorUid
    );
  }

  await store.appendAuditLog({
    logId: `audit_ov_${params.organizationId}_${Date.now()}`,
    actorUid: params.actorUid,
    actorRole: 'super_admin',
    action: `ORGANIZATION_${params.decision.toUpperCase()}`,
    targetType: 'organization',
    targetId: params.organizationId,
    metadata: { notes: params.notes ?? '' },
    createdAtIso: new Date().toISOString(),
  });
}

export async function resolveDuplicateCandidate(
  store: VerificationStore,
  params: {
    actorUid: string;
    hasSuperAdminClaim: boolean;
    candidateId: string;
    resolution: 'merged' | 'kept_separate' | 'dismissed';
  }
): Promise<void> {
  await assertSuperAdmin(store, params.actorUid, params.hasSuperAdminClaim);
  const candidate = await store.getDuplicateCandidate(params.candidateId);
  if (!candidate) {
    throw new AuthError('NOT_FOUND', 'Duplicate candidate not found.');
  }
  if (params.resolution === 'merged' && candidate.googlePlaceId) {
    await store.linkExternalPlace(
      candidate.googlePlaceId,
      candidate.existingMasjidId,
      params.actorUid
    );
  }
  await store.updateDuplicateCandidateStatus(params.candidateId, params.resolution);
  await store.appendAuditLog({
    logId: `audit_dup_${params.candidateId}_${Date.now()}`,
    actorUid: params.actorUid,
    actorRole: 'super_admin',
    action: `DUPLICATE_${params.resolution.toUpperCase()}`,
    targetType: 'duplicate_candidate',
    targetId: params.candidateId,
    metadata: {
      existingMasjidId: candidate.existingMasjidId,
      googlePlaceId: candidate.googlePlaceId ?? null,
    },
    createdAtIso: new Date().toISOString(),
  });
}
