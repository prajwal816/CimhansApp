import { Inject, Injectable } from '@nestjs/common';
import { type AuditOrigin, AuditService } from '../audit/audit.service';
import { DATABASE, type Database } from '../database/database';
import { AppError } from '../errors/problem-details';
import { type AuthenticatedUser } from './authenticated-user';

/** Guardian permission flags (guardian_relationships, 05-permissions.md §3). */
export type GuardianCapability = 'book' | 'view_clinical_reports' | 'message' | 'manage_billing';

export const patientNotFound = () => new AppError(404, 'not_found', 'The requested resource was not found.');

/**
 * Relationship checks for patient-scoped requests (05-permissions.md §3). A missing relationship
 * is audited as a denied request and answered 404, like a patient that does not exist, so ids
 * cannot be probed. Call these before the write transaction: the denial is recorded in its own
 * transaction, which must not wait for one the request holds open. Supervision and break-glass
 * follow with the clinical endpoints (M06).
 */
@Injectable()
export class PatientAccessService {
  constructor(
    @Inject(DATABASE) private readonly db: Database,
    private readonly audit: AuditService,
  ) {}

  /** The user is a verified, current guardian of the patient (and has the capability, if named). */
  async requireGuardian(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    patientId: string,
    action: string,
    capability?: GuardianCapability,
  ): Promise<void> {
    const { rows } = await this.db.query<{ allowed: boolean }>(
      'select is_verified_guardian($1, $2, $3) as allowed',
      [user.id, patientId, capability ?? null],
    );
    if (user.accountType === 'parent' && rows[0]?.allowed === true) {
      return;
    }
    await this.audit.recordDenied(origin, { action, entityType: 'patient', entityId: patientId, patientId });
    throw patientNotFound();
  }

  /**
   * The user is an active therapist with approved clinical access and a current assignment to the
   * patient (has_active_assignment). Supervisors and the clinical director get no wider access
   * here: supervision and break-glass come with the clinical records (M06).
   */
  async requireAssignedTherapist(
    user: AuthenticatedUser,
    origin: AuditOrigin,
    patientId: string,
    action: string,
  ): Promise<void> {
    const { rows } = await this.db.query<{ allowed: boolean }>(
      'select has_active_assignment($1, $2) as allowed',
      [user.id, patientId],
    );
    if (user.accountType === 'therapist' && rows[0]?.allowed === true) {
      return;
    }
    await this.audit.recordDenied(origin, { action, entityType: 'patient', entityId: patientId, patientId });
    throw patientNotFound();
  }
}
