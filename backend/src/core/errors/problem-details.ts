import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

/** An error the API answers on purpose, rendered as RFC 9457 problem details. */
export class AppError extends Error {
  override readonly name = 'AppError';

  constructor(
    readonly status: number,
    readonly code: string,
    readonly title: string,
    readonly detail?: string,
    readonly fieldErrors?: readonly FieldError[],
  ) {
    super(title);
  }
}

export interface FieldError {
  field: string;
  message: string;
}

export class FieldErrorDto implements FieldError {
  @ApiProperty({ example: 'dateOfBirth' })
  readonly field!: string;

  @ApiProperty({ example: 'must be a date in the past' })
  readonly message!: string;
}

/** RFC 9457 body of every error response (Content-Type: application/problem+json). */
export class ProblemDetailsDto {
  @ApiProperty({ example: 'urn:cimhans-care:problem:not_found' })
  readonly type!: string;

  @ApiProperty({ example: 'The requested resource was not found.' })
  readonly title!: string;

  @ApiProperty({ example: 404 })
  readonly status!: number;

  @ApiPropertyOptional()
  readonly detail?: string;

  @ApiPropertyOptional({ example: '/api/v1/patients/2f1c…' })
  readonly instance?: string;

  @ApiProperty({ description: 'Stable machine-readable error code', example: 'not_found' })
  readonly code!: string;

  @ApiPropertyOptional({ description: 'Quote this when contacting support' })
  readonly requestId?: string;

  @ApiPropertyOptional({ type: [FieldErrorDto] })
  readonly errors?: FieldErrorDto[];
}

export const problemType = (code: string) => `urn:cimhans-care:problem:${code}`;

/** Default code and title for each HTTP status the API uses. */
export const STATUS_PROBLEMS: Readonly<Record<number, readonly [code: string, title: string]>> = {
  400: ['bad_request', 'The request is not valid.'],
  401: ['authentication_required', 'Please sign in to continue.'],
  403: ['forbidden', 'You do not have permission to do this.'],
  404: ['not_found', 'The requested resource was not found.'],
  405: ['method_not_allowed', 'This method is not allowed here.'],
  406: ['not_acceptable', 'The requested format is not available.'],
  409: ['conflict', 'The request conflicts with the current state of the record.'],
  412: ['precondition_failed', 'The record was changed by someone else. Reload and try again.'],
  413: ['payload_too_large', 'The request is too large.'],
  415: ['unsupported_media_type', 'The request format is not supported.'],
  422: ['validation_failed', 'Some of the information is not valid.'],
  428: ['precondition_required', 'This request needs the record version (If-Match).'],
  429: ['rate_limited', 'Too many requests. Please wait and try again.'],
  500: ['internal_error', 'Something went wrong on our side.'],
  503: ['service_unavailable', 'The service is temporarily unavailable. Please try again.'],
};

export function defaultProblemFor(status: number): readonly [code: string, title: string] {
  return STATUS_PROBLEMS[status] ?? (status >= 500 ? STATUS_PROBLEMS[500]! : STATUS_PROBLEMS[400]!);
}
