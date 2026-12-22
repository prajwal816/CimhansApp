import { type INestApplication } from '@nestjs/common';
import { DocumentBuilder, type OpenAPIObject, SwaggerModule } from '@nestjs/swagger';
import { ProblemDetailsDto } from './core/errors/problem-details';

const lowerFirst = (value: string) => value.charAt(0).toLowerCase() + value.slice(1);
const upperFirst = (value: string) => value.charAt(0).toUpperCase() + value.slice(1);

/**
 * The API contract. Exported to contracts/openapi.json, from which the Flutter client package
 * (packages/cimhans_api) is generated. Operation ids become client method names: healthLive, …
 */
export function buildOpenApiDocument(app: INestApplication): OpenAPIObject {
  const config = new DocumentBuilder()
    .setTitle('CIMHANS Care API')
    .setDescription(
      'Clinic management and therapy coordination API for CIMHANS. Errors use RFC 9457 problem details. ' +
        'Not production-ready: see docs/08-milestones.md.',
    )
    .setVersion('0.1.0')
    .addBearerAuth({ type: 'http', scheme: 'bearer', bearerFormat: 'Firebase ID token' }, 'firebase')
    .build();
  const document = SwaggerModule.createDocument(app, config, {
    extraModels: [ProblemDetailsDto],
    operationIdFactory: (controllerKey, methodKey) =>
      `${lowerFirst(controllerKey.replace(/Controller$/, ''))}${upperFirst(methodKey)}`,
  });
  // Every route is rate limited (core/http/rate-limit.ts).
  for (const path of Object.values(document.paths)) {
    for (const method of ['get', 'put', 'post', 'delete', 'patch'] as const) {
      const operation = path[method];
      if (operation) {
        operation.responses['429'] = {
          description: 'Too many requests. Please wait and try again.',
          headers: {
            'Retry-After': { description: 'Seconds to wait', schema: { type: 'integer', minimum: 1 } },
          },
          content: {
            'application/problem+json': { schema: { $ref: '#/components/schemas/ProblemDetailsDto' } },
          },
        };
      }
    }
  }
  return document;
}
