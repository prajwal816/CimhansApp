import { Logger } from '@nestjs/common';
import { type NestExpressApplication } from '@nestjs/platform-express';
import { SwaggerModule } from '@nestjs/swagger';
import { json } from 'express';
import helmet from 'helmet';
import { type AppConfig } from './core/config/env';
import { accessLog, bodyParserErrors, noStore, requestId } from './core/http/http-middleware';
import { buildOpenApiDocument } from './openapi';

export const API_PREFIX = 'api/v1';

/**
 * HTTP settings shared by the server, the tests and the OpenAPI export. The application must be
 * created with { bodyParser: false }: the JSON parser is registered here, followed by its error
 * handler, so parser errors are answered as problem details.
 */
export function configureApp(app: NestExpressApplication, config: AppConfig): void {
  app.setGlobalPrefix(API_PREFIX);
  app.disable('x-powered-by');
  if (config.TRUST_PROXY) {
    app.set('trust proxy', 1);
  }

  app.use(helmet());
  if (config.CORS_ORIGINS.length > 0) {
    app.enableCors({
      origin: [...config.CORS_ORIGINS],
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE'],
      allowedHeaders: ['Authorization', 'Content-Type', 'Idempotency-Key', 'If-Match', 'X-Request-Id'],
      exposedHeaders: ['ETag', 'X-Request-Id'],
      maxAge: 600,
    });
  }
  app.use(requestId);
  app.use(noStore);
  app.use(accessLog(new Logger('HTTP')));
  app.use(json({ limit: '1mb', type: ['application/json', 'application/*+json'] }));
  app.use(bodyParserErrors);

  if (config.API_DOCS_ENABLED && config.APP_ENV !== 'production') {
    SwaggerModule.setup('api/docs', app, buildOpenApiDocument(app));
  }
}
