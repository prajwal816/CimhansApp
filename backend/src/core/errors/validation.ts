import { type ValidationError, ValidationPipe } from '@nestjs/common';
import { AppError, type FieldError } from './problem-details';

function flatten(errors: readonly ValidationError[], parent = ''): FieldError[] {
  return errors.flatMap((error) => {
    const field = parent ? `${parent}.${error.property}` : error.property;
    const own = Object.values(error.constraints ?? {}).map((message) => ({ field, message }));
    return [...own, ...flatten(error.children ?? [], field)];
  });
}

/**
 * Request validation for every DTO: unknown properties are rejected, values are transformed to
 * the declared types, and failures answer 422 with per-field messages (never the submitted values).
 */
export function createValidationPipe(): ValidationPipe {
  return new ValidationPipe({
    whitelist: true,
    forbidNonWhitelisted: true,
    transform: true,
    validationError: { target: false, value: false },
    exceptionFactory: (errors) =>
      new AppError(
        422,
        'validation_failed',
        'Some of the information is not valid.',
        undefined,
        flatten(errors),
      ),
  });
}
