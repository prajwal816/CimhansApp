import { type OpenAPIObject, type ReferenceObject, type SchemaObject } from '@nestjs/swagger';
import { buildOpenApiDocument, nullableEnumReferences } from '../../src/openapi';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

// The contract the Flutter client is generated from (contracts/openapi.json): fields the API may
// send as null must say so in a form the generator reads, or the app fails to parse them.

const ref = (name: string) => ({ $ref: `#/components/schemas/${name}` });

function properties(document: OpenAPIObject, schema: string): Record<string, SchemaObject | ReferenceObject> {
  const target = document.components?.schemas?.[schema];
  if (!target || '$ref' in target || !target.properties) {
    throw new Error(`no properties in ${schema}`);
  }
  return target.properties;
}

describe('OpenAPI contract', () => {
  it('rewrites nullable references to enums and leaves everything else alone', () => {
    const document: OpenAPIObject = {
      openapi: '3.0.0',
      info: { title: 'Synthetic', version: '1' },
      paths: {},
      components: {
        schemas: {
          Colour: { type: 'string', enum: ['red', 'blue'] },
          Thing: { type: 'object', properties: { id: { type: 'string' } } },
          Probe: {
            type: 'object',
            properties: {
              colour: { nullable: true, description: 'Null when not known', allOf: [ref('Colour')] },
              required: { allOf: [ref('Colour')] },
              thing: { nullable: true, type: 'object', allOf: [ref('Thing')] },
              name: { type: 'string', nullable: true },
              direct: ref('Colour'),
            },
          },
        },
      },
    };
    nullableEnumReferences(document);
    expect(properties(document, 'Probe')).toEqual({
      colour: { description: 'Null when not known', oneOf: [ref('Colour'), { enum: [null] }] },
      required: { allOf: [ref('Colour')] },
      thing: { nullable: true, type: 'object', allOf: [ref('Thing')] },
      name: { type: 'string', nullable: true },
      direct: ref('Colour'),
    });
  });

  describe('the API document', () => {
    let t: TestDatabase;
    let testApp: TestApp;
    beforeAll(async () => {
      t = await createTestDatabase();
      testApp = await createTestApp(t.db);
    });
    afterAll(async () => {
      await testApp?.close();
      await t?.close();
    });

    it('has no nullable reference to an enum left', () => {
      const document = buildOpenApiDocument(testApp.app);
      const schemas = document.components?.schemas ?? {};
      const enums = new Set(
        Object.entries(schemas)
          .filter(([, schema]) => !('$ref' in schema) && Array.isArray(schema.enum))
          .map(([name]) => `#/components/schemas/${name}`),
      );
      const left: string[] = [];
      for (const [name, schema] of Object.entries(schemas)) {
        if ('$ref' in schema) {
          continue;
        }
        for (const [key, property] of Object.entries(schema.properties ?? {})) {
          if (
            !('$ref' in property) &&
            property.nullable === true &&
            property.allOf?.some((part) => '$ref' in part && enums.has(part.$ref))
          ) {
            left.push(`${name}.${key}`);
          }
        }
      }
      expect(left).toEqual([]);
      // The fields that are null in ordinary use: a pending child, non-clinical staff, a
      // therapist waiting for clinical access, an audit action without a category.
      expect(properties(document, 'ChildListItemDto').patientStatus).toEqual({
        oneOf: [ref('PatientStatus'), { enum: [null] }],
      });
      expect(properties(document, 'EmployeeSummaryDto').clinicalAccess).toMatchObject({
        oneOf: [ref('ClinicalAccessState'), { enum: [null] }],
      });
      expect(properties(document, 'ClinicalAccessEntryDto').approvalMethod).toEqual({
        oneOf: [ref('ClinicalAccessApprovalMethod'), { enum: [null] }],
      });
      expect(properties(document, 'AuditLogEntryDto').category).toEqual({
        oneOf: [ref('AuditCategory'), { enum: [null] }],
      });
    });
  });
});
