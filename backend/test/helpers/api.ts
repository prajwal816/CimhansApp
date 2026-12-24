import request from 'supertest';
import { type IdentityProvider, type VerifiedIdentity } from '../../src/core/auth/identity';
import { FakeIdentityProvider } from './fake-identity-provider';
import { type TestApp } from './test-app';

export const MINUTE = 60_000;

/** A sign-in time that many milliseconds ago, in whole seconds like a token's auth_time. */
export const ago = (ms: number) => new Date(Math.floor((Date.now() - ms) / 1000) * 1000);

export function expectProblem(response: request.Response, status: number, code: string): void {
  expect({ status: response.status, body: response.body as unknown }).toMatchObject({
    status,
    body: { status, code },
  });
  expect(response.headers['content-type']).toMatch(/^application\/problem\+json/);
}

type Body = string | object | undefined;

/**
 * Calls /api/v1 on a test app. token() issues tokens from the fake identity provider; with the
 * Auth emulator (createEmulatorTestApp) tokens come from the emulator instead.
 */
export class Api {
  constructor(private readonly testApp: TestApp<IdentityProvider>) {}

  /** A token for a subject. Staff sign in with a second factor unless the identity says otherwise. */
  token(subject: string, identity: Partial<VerifiedIdentity> = {}): string {
    if (!(this.testApp.identities instanceof FakeIdentityProvider)) {
      throw new Error('This app verifies real tokens: sign in at the Auth emulator instead.');
    }
    return this.testApp.identities.issue({
      subject,
      secondFactor: subject.includes('parent') ? null : 'totp',
      ...identity,
    });
  }

  get(path: string, token?: string) {
    return this.authorised(request(this.testApp.server).get(`/api/v1${path}`), token);
  }

  post(path: string, token?: string, body?: Body) {
    return this.authorised(request(this.testApp.server).post(`/api/v1${path}`), token).send(body);
  }

  patch(path: string, token?: string, body?: Body, headers: Record<string, string> = {}) {
    return this.authorised(request(this.testApp.server).patch(`/api/v1${path}`), token)
      .set(headers)
      .send(body);
  }

  put(path: string, token?: string, body?: Body) {
    return this.authorised(request(this.testApp.server).put(`/api/v1${path}`), token).send(body);
  }

  delete(path: string, token?: string) {
    return this.authorised(request(this.testApp.server).delete(`/api/v1${path}`), token);
  }

  private authorised(call: request.Test, token: string | undefined): request.Test {
    return token ? call.set('Authorization', `Bearer ${token}`) : call;
  }
}
