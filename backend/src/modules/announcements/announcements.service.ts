import { Inject, Injectable } from '@nestjs/common';
import { sql } from 'kysely';
import { type AccountType, type AuthenticatedUser } from '../../core/auth/authenticated-user';
import { DATABASE, type Database } from '../../core/database/database';
import { all, qb } from '../../core/database/query';
import {
  afterCursor,
  cursorInstant,
  DEFAULT_PAGE_SIZE,
  decodeCursor,
  pageOf,
  type PageQueryDto,
} from '../../core/http/pagination';
import { type AnnouncementPageDto } from './announcements.dto';

/** Who reads which audience (announcements.audience). */
const AUDIENCES: Record<AccountType, readonly string[]> = {
  parent: ['everyone', 'parents'],
  therapist: ['everyone', 'staff', 'therapists'],
  admin: ['everyone', 'staff', 'admins'],
};

/**
 * Published announcements for the caller (ADM-12): the caller's audience, for all branches or a
 * branch the caller belongs to (a staff member's branch; a parent's children's branches), between
 * their publication and expiry. Writing them comes with the admin screens (M07).
 */
@Injectable()
export class AnnouncementsService {
  constructor(@Inject(DATABASE) private readonly db: Database) {}

  async listFor(user: AuthenticatedUser, query: PageQueryDto): Promise<AnnouncementPageDto> {
    const limit = query.limit ?? DEFAULT_PAGE_SIZE;
    const rows = await all(
      this.db,
      qb
        .selectFrom('announcements')
        .select([
          'id',
          'title',
          'body',
          'published_at',
          'expires_at',
          cursorInstant('published_at').as('cursor_at'),
        ])
        .where('status', '=', 'published')
        .where('audience', 'in', [...AUDIENCES[user.accountType]])
        .where(sql<boolean>`(publish_at is null or publish_at <= now())`)
        .where(sql<boolean>`(expires_at is null or expires_at > now())`)
        .where(
          sql<boolean>`(branch_id is null or branch_id in (
            select ep.branch_id from employee_profiles ep where ep.user_id = ${user.id}
            union
            select p.branch_id
              from guardian_relationships gr
              join parent_profiles pp on pp.id = gr.parent_profile_id
              join patient_profiles p on p.id = gr.patient_id
             where pp.user_id = ${user.id} and gr.verification_status in ('pending', 'verified')))`,
        )
        .where(afterCursor('published_at', 'id', decodeCursor(query.cursor)))
        .orderBy('published_at', 'desc')
        .orderBy('id', 'desc')
        .limit(limit + 1),
    );
    const page = pageOf(rows, limit);
    return {
      items: page.rows.map((row) => ({
        id: row.id,
        title: row.title,
        body: row.body,
        // Published announcements always have a publication time (database check).
        publishedAt: row.published_at as Date,
        expiresAt: row.expires_at,
      })),
      nextCursor: page.nextCursor,
    };
  }
}
