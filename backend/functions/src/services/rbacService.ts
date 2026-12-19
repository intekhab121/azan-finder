import type { UserRecord, MasjidRecord, OrganizationRecord } from '../types.ts';

export class AuthError extends Error {
  readonly code: string;
  constructor(code: string, message: string) {
    super(message);
    this.code = code;
  }
}

export interface RbacStore {
  getUser(uid: string): Promise<UserRecord | null>;
  isMasjidAdmin(masjidId: string, uid: string): Promise<boolean>;
  isOrgAdmin(organizationId: string, uid: string): Promise<boolean>;
  getMasjid(masjidId: string): Promise<MasjidRecord | null>;
  getOrganization(organizationId: string): Promise<OrganizationRecord | null>;
}

export async function assertActiveUser(store: RbacStore, uid: string): Promise<UserRecord> {
  if (!uid) {
    throw new AuthError('UNAUTHENTICATED', 'Authentication is required.');
  }
  const user = await store.getUser(uid);
  if (!user) {
    throw new AuthError('NOT_FOUND', 'User profile not found.');
  }
  if (user.isSuspended) {
    throw new AuthError('PERMISSION_DENIED', 'Account is suspended.');
  }
  return user;
}

export async function assertSuperAdmin(
  store: RbacStore,
  uid: string,
  hasSuperAdminClaim: boolean
): Promise<UserRecord> {
  const user = await assertActiveUser(store, uid);
  if (user.role !== 'super_admin' && !hasSuperAdminClaim) {
    throw new AuthError('PERMISSION_DENIED', 'Super Administrator privileges required.');
  }
  return user;
}

export async function assertAuthorizedMasjidAdmin(
  store: RbacStore,
  uid: string,
  masjidId: string,
  hasSuperAdminClaim = false
): Promise<MasjidRecord> {
  const user = await assertActiveUser(store, uid);
  const masjid = await store.getMasjid(masjidId);
  if (!masjid) {
    throw new AuthError('NOT_FOUND', 'Masjid not found.');
  }
  if (user.role === 'super_admin' || hasSuperAdminClaim) {
    return masjid;
  }
  if (masjid.verificationStatus === 'suspended') {
    throw new AuthError('PERMISSION_DENIED', 'Suspended masjid cannot be modified.');
  }
  const isAdmin = await store.isMasjidAdmin(masjidId, uid);
  if (!isAdmin && masjid.primaryAdminUid !== uid) {
    throw new AuthError('PERMISSION_DENIED', 'Not authorized to manage this masjid.');
  }
  return masjid;
}

export async function assertVerifiedOrganizationAdmin(
  store: RbacStore,
  uid: string,
  organizationId: string
): Promise<OrganizationRecord> {
  await assertActiveUser(store, uid);
  const org = await store.getOrganization(organizationId);
  if (!org) {
    throw new AuthError('NOT_FOUND', 'Organization not found.');
  }
  if (org.verificationStatus !== 'verified') {
    throw new AuthError(
      'PERMISSION_DENIED',
      'Only verified organizations can publish official announcements.'
    );
  }
  const isAdmin = await store.isOrgAdmin(organizationId, uid);
  if (!isAdmin) {
    throw new AuthError('PERMISSION_DENIED', 'Not an authorized organization representative.');
  }
  return org;
}
