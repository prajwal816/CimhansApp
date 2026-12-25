import { applyDecorators } from '@nestjs/common';
import { ApiHeader } from '@nestjs/swagger';
import { type Response } from 'express';
import { ApiProblemResponses } from '../errors/api-problem-responses';
import { AppError, defaultProblemFor } from '../errors/problem-details';

// Optimistic concurrency (04-api-spec.md §3): editable records carry a version; an update names
// the version it was based on in If-Match and fails when the record has changed since.

const ENTITY_TAG = /^\s*(?:W\/)?"([1-9][0-9]{0,8})"\s*$/;

export const staleVersion = () => new AppError(412, ...defaultProblemFor(412));

/** The version an update was based on: `If-Match: "3"`. Missing → 428, anything else → 412. */
export function expectedVersion(ifMatch: string | undefined): number {
  if (ifMatch === undefined || ifMatch.trim() === '') {
    throw new AppError(428, ...defaultProblemFor(428));
  }
  const match = ENTITY_TAG.exec(ifMatch);
  if (!match) {
    throw staleVersion();
  }
  return Number(match[1]);
}

/** Sets the ETag of a versioned record and returns the record. */
export function withEntityTag<T extends { version: number }>(response: Response, record: T): T {
  response.setHeader('ETag', `"${record.version}"`);
  return record;
}

/** Documents If-Match on an update and its 412 and 428 answers. */
export const ApiIfMatch = () =>
  applyDecorators(
    ApiHeader({
      name: 'If-Match',
      required: true,
      description:
        'The version the change is based on, in quotes, e.g. "3" (the record’s version field or ETag).',
    }),
    ApiProblemResponses(412, 428),
  );
