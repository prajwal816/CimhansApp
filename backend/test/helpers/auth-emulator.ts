import { randomUUID } from 'node:crypto';
import { type App, deleteApp, initializeApp } from 'firebase-admin/app';
import { type Auth, getAuth } from 'firebase-admin/auth';

/** The emulator's project: demo-… ids never belong to a real Firebase project. */
export const EMULATOR_PROJECT_ID = 'demo-cimhans-care';
/** The emulator accepts any API key; real keys are never needed. */
const API_KEY = 'demo-api-key';

/** A signed-in session, as the app's Firebase SDK keeps it. */
export interface EmulatorSession {
  readonly uid: string;
  readonly idToken: string;
  readonly refreshToken: string;
}

interface TokenResponse {
  localId?: string;
  idToken: string;
  refreshToken: string;
}

interface PasswordSignInResponse extends Partial<TokenResponse> {
  localId: string;
  mfaPendingCredential?: string;
  mfaInfo?: { mfaEnrollmentId: string }[];
}

interface VerificationCodes {
  verificationCodes: { sessionInfo: string; code: string }[];
}

interface OobCodes {
  oobCodes: { email: string; requestType: string; oobCode: string }[];
}

/**
 * Drives the Firebase Auth emulator (FIREBASE_AUTH_EMULATOR_HOST) the way the app's Firebase SDK
 * does: sign-up, password sign-in, email verification, phone second factor and token refresh,
 * over the same REST endpoints. SMS codes and email links are read from the emulator's own
 * endpoints; account changes an operator would make use firebase-admin (`admin`).
 */
export class AuthEmulator {
  readonly admin: Auth;
  private readonly app: App;
  private readonly base: string;

  constructor() {
    const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
    if (!host) {
      throw new Error('FIREBASE_AUTH_EMULATOR_HOST is not set: start the Auth emulator first.');
    }
    this.base = `http://${host}`;
    this.app = initializeApp({ projectId: EMULATOR_PROJECT_ID }, `auth-emulator-${randomUUID()}`);
    this.admin = getAuth(this.app);
  }

  /** Deletes every account in the emulator. */
  async reset(): Promise<void> {
    await this.call('DELETE', `/emulator/v1/projects/${EMULATOR_PROJECT_ID}/accounts`);
  }

  async signUp(email: string, password: string): Promise<EmulatorSession> {
    const body = await this.client<TokenResponse>('v1/accounts:signUp', {
      email,
      password,
      returnSecureToken: true,
    });
    return { uid: body.localId!, idToken: body.idToken, refreshToken: body.refreshToken };
  }

  /** Password sign-in of an account without a second factor. */
  async signIn(email: string, password: string): Promise<EmulatorSession> {
    const body = await this.passwordSignIn(email, password);
    if (body.mfaPendingCredential || !body.idToken || !body.refreshToken) {
      throw new Error('This account has a second factor: use signInWithPhone().');
    }
    return { uid: body.localId, idToken: body.idToken, refreshToken: body.refreshToken };
  }

  /** Password sign-in, then the SMS code sent to the enrolled phone. */
  async signInWithPhone(email: string, password: string): Promise<EmulatorSession> {
    const first = await this.passwordSignIn(email, password);
    const enrolment = first.mfaInfo?.[0];
    if (!first.mfaPendingCredential || !enrolment) {
      throw new Error('This account has no second factor.');
    }
    const started = await this.client<{ phoneResponseInfo: { sessionInfo: string } }>(
      'v2/accounts/mfaSignIn:start',
      {
        mfaPendingCredential: first.mfaPendingCredential,
        mfaEnrollmentId: enrolment.mfaEnrollmentId,
        phoneSignInInfo: {},
      },
    );
    const { sessionInfo } = started.phoneResponseInfo;
    const body = await this.client<TokenResponse>('v2/accounts/mfaSignIn:finalize', {
      mfaPendingCredential: first.mfaPendingCredential,
      phoneVerificationInfo: { sessionInfo, code: await this.smsCode(sessionInfo) },
    });
    return { uid: first.localId, idToken: body.idToken, refreshToken: body.refreshToken };
  }

  /** Enrols a phone as the second factor; the session returned has signed in with it. */
  async enrolPhone(session: EmulatorSession, phoneNumber: string): Promise<EmulatorSession> {
    const started = await this.client<{ phoneSessionInfo: { sessionInfo: string } }>(
      'v2/accounts/mfaEnrollment:start',
      { idToken: session.idToken, phoneEnrollmentInfo: { phoneNumber } },
    );
    const { sessionInfo } = started.phoneSessionInfo;
    const body = await this.client<TokenResponse>('v2/accounts/mfaEnrollment:finalize', {
      idToken: session.idToken,
      phoneVerificationInfo: { sessionInfo, code: await this.smsCode(sessionInfo) },
      displayName: 'Sample phone',
    });
    return { uid: session.uid, idToken: body.idToken, refreshToken: body.refreshToken };
  }

  /** Opens the verification link the emulator "sent", then refreshes the session's token. */
  async verifyEmail(session: EmulatorSession): Promise<EmulatorSession> {
    const sent = await this.client<{ email: string }>('v1/accounts:sendOobCode', {
      requestType: 'VERIFY_EMAIL',
      idToken: session.idToken,
    });
    const { oobCodes } = await this.call<OobCodes>(
      'GET',
      `/emulator/v1/projects/${EMULATOR_PROJECT_ID}/oobCodes`,
    );
    const link = oobCodes.findLast(
      (code) => code.email === sent.email && code.requestType === 'VERIFY_EMAIL',
    );
    if (!link) {
      throw new Error('The emulator sent no verification email.');
    }
    await this.client('v1/accounts:update', { oobCode: link.oobCode });
    return this.refresh(session);
  }

  /** A new ID token from the refresh token. The sign-in time (auth_time) stays the same. */
  async refresh(session: EmulatorSession): Promise<EmulatorSession> {
    const response = await fetch(`${this.base}/securetoken.googleapis.com/v1/token?key=${API_KEY}`, {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ grant_type: 'refresh_token', refresh_token: session.refreshToken }),
    });
    const body = await AuthEmulator.json<{ id_token: string; refresh_token: string }>(response);
    return { uid: session.uid, idToken: body.id_token, refreshToken: body.refresh_token };
  }

  /**
   * An unsigned token shaped like the emulator's, for what the emulator cannot issue: a sign-in
   * long ago, an expired token, a token of another project. firebase-admin accepts unsigned
   * tokens only while FIREBASE_AUTH_EMULATOR_HOST is set, which env.ts refuses in staging and
   * production.
   */
  static unsignedToken(claims: Record<string, unknown>): string {
    const now = Math.floor(Date.now() / 1000);
    const part = (value: object) => Buffer.from(JSON.stringify(value)).toString('base64url');
    return `${part({ alg: 'none', typ: 'JWT' })}.${part({
      aud: EMULATOR_PROJECT_ID,
      iss: `https://securetoken.google.com/${EMULATOR_PROJECT_ID}`,
      iat: now,
      exp: now + 3600,
      auth_time: now,
      firebase: { sign_in_provider: 'password' },
      ...claims,
    })}.`;
  }

  /** The claims of an ID token (not verified: for assertions only). */
  static claims(token: string): Record<string, unknown> {
    return JSON.parse(Buffer.from(token.split('.')[1]!, 'base64url').toString('utf8')) as Record<
      string,
      unknown
    >;
  }

  close(): Promise<void> {
    return deleteApp(this.app);
  }

  private passwordSignIn(email: string, password: string): Promise<PasswordSignInResponse> {
    return this.client<PasswordSignInResponse>('v1/accounts:signInWithPassword', {
      email,
      password,
      returnSecureToken: true,
    });
  }

  /** The code of the SMS the emulator "sent" for this verification. */
  private async smsCode(sessionInfo: string): Promise<string> {
    const { verificationCodes } = await this.call<VerificationCodes>(
      'GET',
      `/emulator/v1/projects/${EMULATOR_PROJECT_ID}/verificationCodes`,
    );
    const sent = verificationCodes.find((entry) => entry.sessionInfo === sessionInfo);
    if (!sent) {
      throw new Error('The emulator sent no verification code.');
    }
    return sent.code;
  }

  private client<T = unknown>(path: string, body: object): Promise<T> {
    return this.call<T>('POST', `/identitytoolkit.googleapis.com/${path}`, body);
  }

  private async call<T = unknown>(method: string, path: string, body?: object): Promise<T> {
    const response = await fetch(`${this.base}${path}${path.includes('?') ? '&' : '?'}key=${API_KEY}`, {
      method,
      headers: { 'content-type': 'application/json' },
      ...(body === undefined ? {} : { body: JSON.stringify(body) }),
    });
    return AuthEmulator.json<T>(response);
  }

  private static async json<T>(response: Response): Promise<T> {
    const body = (await response.json()) as T & { error?: { message?: string } };
    if (!response.ok) {
      // The emulator's error code, e.g. USER_DISABLED or INVALID_LOGIN_CREDENTIALS.
      throw new Error(`Auth emulator: ${body.error?.message ?? response.status}`);
    }
    return body;
  }
}
