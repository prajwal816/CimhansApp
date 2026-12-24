import { type INestApplication } from '@nestjs/common';
import {
  DocumentBuilder,
  type OpenAPIObject,
  type ReferenceObject,
  type SchemaObject,
  SwaggerModule,
} from '@nestjs/swagger';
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
  nullableEnumReferences(document);
  return document;
}

const isReference = (schema: SchemaObject | ReferenceObject): schema is ReferenceObject => '$ref' in schema;

/**
 * Rewrites nullable references to enums. `@ApiProperty({ enumName, nullable: true })` produces
 * `{ nullable: true, allOf: [{ $ref }] }`, which under OpenAPI 3.0.3 does not admit null: `nullable`
 * applies only to a `type` in the same schema, and the referenced enum has no null value. The
 * Flutter client generator reads it that way, so such fields (an employee's clinical access, a
 * pending child's status…) would fail to parse when null. They become
 * `oneOf: [{ $ref }, { enum: [null] }]`, which says the same thing in a form every reader accepts.
 * Nullable references to objects carry `type: 'object'` and are left alone.
 */
export function nullableEnumReferences(document: OpenAPIObject): void {
  const schemas = document.components?.schemas ?? {};
  const isEnum = (reference: string) => {
    const target = schemas[reference.replace('#/components/schemas/', '')];
    return target !== undefined && !isReference(target) && Array.isArray(target.enum);
  };
  for (const schema of Object.values(schemas)) {
    if (isReference(schema) || !schema.properties) {
      continue;
    }
    for (const [name, property] of Object.entries(schema.properties)) {
      if (isReference(property)) {
        continue;
      }
      const { nullable, allOf, ...rest } = property;
      const only = allOf?.length === 1 ? allOf[0] : undefined;
      if (nullable === true && rest.type === undefined && only && isReference(only) && isEnum(only.$ref)) {
        schema.properties[name] = { ...rest, oneOf: [only, { enum: [null] }] };
      }
    }
  }
}
