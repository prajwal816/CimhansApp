import { type ArgumentsHost, Catch, type ExceptionFilter, HttpException, Logger } from '@nestjs/common';
import { type Response } from 'express';
import { type RequestContext } from '../auth/authenticated-user';
import { redact } from '../logging/redact';
import { mapDatabaseError } from './database-error-mapper';
import { AppError, defaultProblemFor, type ProblemDetailsDto, problemType } from './problem-details';

/** Renders every error as application/problem+json. Unexpected errors reveal nothing to clients. */
@Catch()
export class ProblemDetailsFilter implements ExceptionFilter {
  private readonly logger = new Logger('Errors');

  catch(exception: unknown, host: ArgumentsHost): void {
    const http = host.switchToHttp();
    const request = http.getRequest<RequestContext>();
    const response = http.getResponse<Response>();

    const error = this.toAppError(exception);
    if (error.status >= 500) {
      const description =
        exception instanceof Error ? `${exception.name}: ${exception.message}` : 'non-Error thrown';
      const stack = exception instanceof Error && exception.stack ? `\n${redact(exception.stack)}` : '';
      this.logger.error(`request ${request.requestId ?? '-'} failed: ${redact(description)}${stack}`);
    }

    const body: ProblemDetailsDto = {
      type: problemType(error.code),
      title: error.title,
      status: error.status,
      ...(error.detail ? { detail: error.detail } : {}),
      instance: request.originalUrl.split('?')[0],
      code: error.code,
      ...(request.requestId ? { requestId: request.requestId } : {}),
      ...(error.fieldErrors?.length ? { errors: [...error.fieldErrors] } : {}),
    };
    if (error.status === 401) {
      // RFC 9110 §15.5.2: a 401 response names the authentication scheme to use.
      response.setHeader('WWW-Authenticate', 'Bearer');
    }
    response.status(error.status).type('application/problem+json').json(body);
  }

  private toAppError(exception: unknown): AppError {
    if (exception instanceof AppError) {
      return exception;
    }
    if (exception instanceof HttpException) {
      const status = exception.getStatus();
      const [code, title] = defaultProblemFor(status);
      return new AppError(status, code, title);
    }
    const mapped = mapDatabaseError(exception);
    if (mapped) {
      return mapped;
    }
    const [code, title] = defaultProblemFor(500);
    return new AppError(500, code, title);
  }
}
