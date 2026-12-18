import { randomUUID } from 'node:crypto';
import { type LoggerService } from '@nestjs/common';
import { type NextFunction, type Request, type Response } from 'express';
import { type RequestContext } from '../auth/authenticated-user';
import { defaultProblemFor, problemType } from '../errors/problem-details';

const CLIENT_REQUEST_ID = /^[A-Za-z0-9._-]{8,100}$/;

/** Gives every request an id (the caller's X-Request-Id if well-formed) and returns it in a header. */
export function requestId(req: Request, res: Response, next: NextFunction): void {
  const incoming = req.header('x-request-id');
  const id = incoming && CLIENT_REQUEST_ID.test(incoming) ? incoming : randomUUID();
  (req as RequestContext).requestId = id;
  res.setHeader('X-Request-Id', id);
  next();
}

/** API responses carry personal and health data: browsers and proxies must never store them. */
export function noStore(_req: Request, res: Response, next: NextFunction): void {
  res.setHeader('Cache-Control', 'no-store');
  next();
}

/**
 * One structured line per request: id, method, path (ids only, no query string), status, duration
 * and user id. Bodies, query strings and headers are never logged.
 */
export function accessLog(logger: LoggerService) {
  return (req: Request, res: Response, next: NextFunction): void => {
    const started = process.hrtime.bigint();
    res.on('finish', () => {
      const context = req as RequestContext;
      logger.log({
        event: 'http_request',
        requestId: context.requestId,
        method: req.method,
        path: req.originalUrl.split('?')[0],
        status: res.statusCode,
        durationMs: Math.round(Number(process.hrtime.bigint() - started) / 1e6),
        userId: context.user?.id,
      });
    });
    next();
  };
}

interface BodyParserError {
  status?: number;
  statusCode?: number;
  type?: string;
}

/**
 * Errors from the JSON body parser (too large, malformed, unsupported charset) happen before Nest
 * routing, so they are answered here, in the same problem+json format as all other errors.
 */
export function bodyParserErrors(error: unknown, req: Request, res: Response, next: NextFunction): void {
  const parserError = error as BodyParserError | undefined;
  const status = parserError?.status ?? parserError?.statusCode;
  if (typeof status !== 'number' || status < 400 || status >= 500 || res.headersSent) {
    next(error);
    return;
  }
  const [code, title] = defaultProblemFor(status);
  const context = req as RequestContext;
  res
    .status(status)
    .type('application/problem+json')
    .json({
      type: problemType(code),
      title,
      status,
      instance: req.originalUrl.split('?')[0],
      code,
      ...(context.requestId ? { requestId: context.requestId } : {}),
    });
}
