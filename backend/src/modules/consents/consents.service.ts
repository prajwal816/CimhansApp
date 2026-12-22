import { Injectable } from '@nestjs/common';
import { type AuditOrigin, AuditService } from '../../core/audit/audit.service';
import { type SqlExecutor } from '../../core/database/database';
import { execute, qb } from '../../core/database/query';
import { AppError } from '../../core/errors/problem-details';
import {
  type ConsentDocumentDto,
  type ConsentDocumentSummaryDto,
  type ConsentKind,
  type Language,
} from './consents.dto';

interface DocumentRow {
  id: string;
  kind: ConsentKind;
  version: number;
  language: Language;
  title: string;
  body: string;
  is_placeholder: boolean;
}

const summaryOf = (row: DocumentRow): ConsentDocumentSummaryDto => ({
  id: row.id,
  kind: row.kind,
  version: row.version,
  language: row.language,
  title: row.title,
  isPlaceholder: row.is_placeholder,
});

/**
 * The kinds every account accepts, as migration 0010 lists them (terms of use and privacy notice
 * until decision D9). test/database/authentication.spec.ts checks that both lists agree.
 */
export const ACCOUNT_CONSENT_KINDS: readonly ConsentKind[] = ['privacy_notice', 'terms_of_use'];

export const ConsentErrors = {
  outdated: () =>
    new AppError(409, 'consents_outdated', 'The documents have changed. Please review them again.'),
  notPublished: () =>
    new AppError(
      503,
      'registration_unavailable',
      'New accounts cannot be created yet. Please try again later or contact the clinic.',
    ),
};

/**
 * Consent documents every account must accept (migration 0010: terms of use and privacy notice
 * until decision D9) and the records of acceptance (append-only consent_records).
 */
@Injectable()
export class ConsentsService {
  constructor(private readonly audit: AuditService) {}

  /** The current required documents in a language (English where none is published in it). */
  async currentRequired(executor: SqlExecutor, language: Language): Promise<ConsentDocumentDto[]> {
    const { rows } = await executor.query<DocumentRow>(
      `select id, kind, version, language, title, body, is_placeholder
         from current_required_consent_documents($1) order by kind`,
      [language],
    );
    return rows.map((row) => ({ ...summaryOf(row), body: row.body }));
  }

  /** Required documents the user has not accepted in their current version. */
  async pending(executor: SqlExecutor, userId: string): Promise<ConsentDocumentSummaryDto[]> {
    const { rows } = await executor.query<DocumentRow>(
      `select id, kind, version, language, title, body, is_placeholder
         from pending_consent_documents($1) order by kind`,
      [userId],
    );
    return rows.map(summaryOf);
  }

  /**
   * Before an account is created (registration, invitation acceptance): every kind must be
   * published, and the person must accept exactly the current documents in their language, which
   * the app showed them from GET /consent-documents/current.
   */
  async requireAcceptanceOfCurrent(
    tx: SqlExecutor,
    language: Language,
    acceptedIds: readonly string[],
  ): Promise<void> {
    const required = await this.currentRequired(tx, language);
    if (!ACCOUNT_CONSENT_KINDS.every((kind) => required.some((doc) => doc.kind === kind))) {
      throw ConsentErrors.notPublished();
    }
    const accepted = new Set(acceptedIds);
    if (accepted.size !== required.length || required.some((doc) => !accepted.has(doc.id))) {
      throw ConsentErrors.outdated();
    }
  }

  /**
   * Records the user's acceptance of current required documents (in the caller's transaction).
   * Ids of other or outdated documents are refused; documents already accepted are skipped.
   */
  async accept(
    tx: SqlExecutor,
    origin: AuditOrigin,
    userId: string,
    language: Language,
    documentIds: readonly string[],
  ): Promise<void> {
    const required = new Map((await this.currentRequired(tx, language)).map((doc) => [doc.id, doc]));
    if (documentIds.some((id) => !required.has(id))) {
      throw ConsentErrors.outdated();
    }
    const pending = new Set((await this.pending(tx, userId)).map((doc) => doc.id));
    for (const id of documentIds) {
      const document = required.get(id);
      if (!document || !pending.has(id)) {
        continue;
      }
      await execute(
        tx,
        qb.insertInto('consent_records').values({
          user_id: userId,
          consent_document_id: id,
          decision: 'granted',
          method: 'in_app',
        }),
      );
      await this.audit.record(tx, origin, {
        action: 'consent.grant',
        outcome: 'success',
        entityType: 'consent_document',
        entityId: id,
        details: { kind: document.kind, version: document.version },
      });
    }
  }
}
