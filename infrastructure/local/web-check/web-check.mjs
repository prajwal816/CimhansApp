// Local check of the web app in a real browser (development only).
//
// Drives a web build made with config/dev.json through the sign-in flows, in headless Chrome or
// Edge with a phone user agent, against the Firebase Auth emulator and the local API, and fails
// if the page contacts any other server (ADR-016). Synthetic accounts only; the identity
// provider is always the emulator. See README.md for the servers this expects.
//
//   node web-check.mjs [--flow all|<flow>] [--chrome PATH] [--out DIR]
//   WEB_CHECK_DATABASE_URL=postgres://…@127.0.0.1:…/… for the flows that need preconditions

import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const { values: options } = parseArgs({
  options: {
    flow: { type: 'string', default: 'all' },
    chrome: { type: 'string', default: process.env.CHROME_PATH },
    app: { type: 'string', default: 'http://localhost:8080/' },
    api: { type: 'string', default: 'http://localhost:3000' },
    emulator: { type: 'string', default: 'http://127.0.0.1:9099' },
    out: { type: 'string' },
    port: { type: 'string', default: '9333' },
  },
});
// The API's PostgreSQL database on this machine, for synthetic preconditions that no endpoint
// creates yet: an employee to invite, documents to accept again, an account the clinic
// deactivated. From the environment only, so that its password is not on a command line.
const DATABASE_URL = process.env.WEB_CHECK_DATABASE_URL;

const PROJECT = 'demo-cimhans-care';
// The emulator accepts any API key; real keys are never needed.
const API_KEY = 'demo-api-key';
const REPO = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const RUN = Date.now().toString(36);
// On phones and in Safari the Firebase SDK's pop-up resolver would prepare itself at start-up
// and load a script from apis.google.com; web/flutter_bootstrap.js starts Auth without one.
const PHONE_USER_AGENT =
  'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) ' +
  'Chrome/131.0.0.0 Mobile Safari/537.36';

// Synthetic people only (AGENTS.md §1). Seeded accounts keep the dev seed's uids and addresses.
const PARENT = {
  email: `sample.web.check.${RUN}@example.com`,
  password: 'synthetic-password-1',
  name: 'Sample Web Check Parent',
};
const THERAPIST = {
  uid: 'dev-speech-therapist',
  email: 'speech.therapist@example.com',
  password: 'synthetic-password-2',
};
const SUPER_ADMIN = {
  uid: 'dev-super-admin',
  email: 'super.admin@example.com',
  password: 'synthetic-password-3',
};
// Sample Parent One has accepted the documents; Sample Parent Two has not (dev seed 0002).
const PARENT_ONE = {
  uid: 'dev-parent-one',
  email: 'parent.one@example.com',
  password: 'synthetic-password-4',
};
const PARENT_TWO = {
  uid: 'dev-parent-two',
  email: 'parent.two@example.com',
  password: 'synthetic-password-5',
};
const INVITEE = {
  email: `sample.web.check.invitee.${RUN}@example.com`,
  password: 'synthetic-password-6',
  name: `Sample Web Check Invitee ${RUN}`,
};
const INACTIVE_PARENT = {
  email: `sample.web.check.inactive.${RUN}@example.com`,
  password: 'synthetic-password-7',
  name: 'Sample Web Check Inactive Parent',
};
const PRIVACY_PARENT = {
  email: `sample.web.check.privacy.${RUN}@example.com`,
  password: 'synthetic-password-8',
  name: 'Sample Web Check Privacy Parent',
};
// M03 dashboards: Sample Parent Three has two verified children (dev seed 0003); Sample Clinic
// Admin holds every permission the admin overview has sections for.
const PARENT_THREE = {
  uid: 'dev-parent-three',
  email: 'parent.three@example.com',
  password: 'synthetic-password-9',
};
const CLINIC_ADMIN = {
  uid: 'dev-clinic-admin',
  email: 'clinic.admin@example.com',
  password: 'synthetic-password-10',
};
const WRONG_PASSWORD = 'synthetic-wrong-password';
// The 555-01xx range is reserved for fiction.
const PHONE_TYPED = '+1 555 555 0100';
const PHONE = '+15555550100';
const ADMIN_PHONE = '+15555550101';
const INACTIVE_PARENT_PHONE = '+15555550102';
const PRIVACY_PARENT_PHONE = '+15555550103';

const sleep = (ms) => new Promise((done) => setTimeout(done, ms));
const log = (...parts) => console.log(new Date().toISOString().slice(11, 19), ...parts);
const backendRequire = createRequire(join(REPO, 'backend', 'package.json'));

function findChrome() {
  const candidates = [
    options.chrome,
    'C:/Program Files/Google/Chrome/Application/chrome.exe',
    process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA, 'Google/Chrome/Application/chrome.exe'),
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    '/usr/bin/google-chrome',
    '/usr/bin/chromium',
    '/usr/bin/chromium-browser',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  ];
  const found = candidates.find((path) => path && existsSync(path));
  if (!found) {
    throw new Error('No Chrome, Chromium or Edge found: pass --chrome PATH or set CHROME_PATH.');
  }
  return found;
}

const isLocal = (hostname) => ['127.0.0.1', 'localhost'].includes(hostname);

function emulatorHost() {
  const url = new URL(options.emulator);
  if (!isLocal(url.hostname)) {
    throw new Error('The emulator must run on this machine (127.0.0.1 or localhost).');
  }
  return url.host;
}

/** firebase-admin, from the backend's dependencies, pointed at the emulator. */
function emulatorAdmin() {
  // Only ever the emulator: firebase-admin talks to it, not to Firebase, when this is set.
  process.env.FIREBASE_AUTH_EMULATOR_HOST = emulatorHost();
  const { initializeApp, getApps } = backendRequire('firebase-admin/app');
  const { getAuth } = backendRequire('firebase-admin/auth');
  return getAuth(getApps()[0] ?? initializeApp({ projectId: PROJECT }));
}

/** Gives a seeded account a fresh emulator sign-in: same uid, verified, no second factor. */
async function resetSeededSignIn(account) {
  const auth = emulatorAdmin();
  await auth.deleteUser(account.uid).catch(() => {});
  await auth.createUser({
    uid: account.uid,
    email: account.email,
    emailVerified: true,
    password: account.password,
  });
}

/** The emulator's REST interface, as the Firebase SDK uses it. */
async function identityToolkit(path, body) {
  emulatorHost();
  const response = await fetch(`${options.emulator}/identitytoolkit.googleapis.com/${path}?key=${API_KEY}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  const json = await response.json();
  if (!response.ok) throw new Error(`Auth emulator ${path}: ${json.error?.message ?? response.status}`);
  return json;
}

const passwordSignIn = (account) =>
  identityToolkit('v1/accounts:signInWithPassword', {
    email: account.email,
    password: account.password,
    returnSecureToken: true,
  });

/** The local API, as the app calls it. */
async function callApi(method, path, token, body) {
  const response = await fetch(`${options.api}/api/v1${path}`, {
    method,
    headers: {
      ...(token ? { authorization: `Bearer ${token}` } : {}),
      ...(body ? { 'content-type': 'application/json' } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await response.text();
  const json = text ? JSON.parse(text) : undefined;
  if (!response.ok) throw new Error(`API ${method} ${path}: ${response.status} ${json?.code ?? ''}`);
  return json;
}

let databaseClient;

/** The API's database, or null when WEB_CHECK_DATABASE_URL is not set. */
async function database() {
  if (!DATABASE_URL) return null;
  if (!databaseClient) {
    const url = new URL(DATABASE_URL);
    if (!['postgres:', 'postgresql:'].includes(url.protocol) || !isLocal(url.hostname)) {
      throw new Error('WEB_CHECK_DATABASE_URL must name PostgreSQL on this machine (127.0.0.1 or localhost).');
    }
    const { Client } = backendRequire('pg');
    databaseClient = new Client({ connectionString: DATABASE_URL, application_name: 'cimhans-web-check' });
    await databaseClient.connect();
  }
  return databaseClient;
}

const NEEDS_DATABASE = 'needs WEB_CHECK_DATABASE_URL (the API running on PostgreSQL on this machine)';

/** The super admin, signed in with a text-message second factor as invitations require. */
async function adminIdToken() {
  await resetSeededSignIn(SUPER_ADMIN);
  const signedIn = await passwordSignIn(SUPER_ADMIN);
  const started = await identityToolkit('v2/accounts/mfaEnrollment:start', {
    idToken: signedIn.idToken,
    phoneEnrollmentInfo: { phoneNumber: ADMIN_PHONE },
  });
  const { sessionInfo } = started.phoneSessionInfo;
  const { verificationCodes = [] } = await emulatorJson('verificationCodes');
  const code = verificationCodes.find((entry) => entry.sessionInfo === sessionInfo)?.code;
  if (!code) throw new Error('no text message code for the admin in the emulator');
  const enrolled = await identityToolkit('v2/accounts/mfaEnrollment:finalize', {
    idToken: signedIn.idToken,
    phoneVerificationInfo: { sessionInfo, code },
    displayName: 'Text message',
  });
  return enrolled.idToken;
}

/** A new synthetic employee without an account, invited by the super admin through the API. */
async function newInvitation(db) {
  const { rows } = await db.query(
    `insert into employee_profiles (branch_id, full_name, designation, directory_category, is_clinical)
     select id, $1, 'Occupational Therapist', 'occupational_therapist', true
       from clinic_branches where code = 'nizampet'
     returning id`,
    [INVITEE.name],
  );
  const created = await callApi('POST', '/admin/invitations', await adminIdToken(), {
    employeeProfileId: rows[0].id,
    email: INVITEE.email,
    roleKey: 'therapist',
  });
  return created.token;
}

/** Makes the current documents pending for a seeded account again (consent records only grow). */
async function documentsPendingAgain(db, account) {
  await db.query(
    `insert into consent_records (user_id, consent_document_id, decision, method)
     select u.id, d.id, 'withdrawn', 'in_app'
       from users u
      cross join lateral current_required_consent_documents(u.preferred_language) d
      where u.auth_subject = $1
        and not exists (select 1 from pending_consent_documents(u.id) p where p.id = d.id)`,
    [account.uid],
  );
}

/** A parent account made through the API: sign-up, verified address, registration. */
async function registeredParent(account, phoneE164) {
  const signedUp = await identityToolkit('v1/accounts:signUp', {
    email: account.email,
    password: account.password,
    returnSecureToken: true,
  });
  await identityToolkit('v1/accounts:sendOobCode', { requestType: 'VERIFY_EMAIL', idToken: signedUp.idToken });
  await fetch(await emailLink(account.email, 'VERIFY_EMAIL'));
  const signedIn = await passwordSignIn(account);
  const documents = await callApi('GET', '/consent-documents/current?language=en');
  await callApi('POST', '/auth/register-parent', signedIn.idToken, {
    fullName: account.name,
    phoneE164,
    preferredLanguage: 'en',
    acceptedConsentDocumentIds: documents.items.map((document) => document.id),
  });
}

/** One headless browser with a fresh profile, driven over the DevTools protocol. */
class Browser {
  constructor(name, outDir) {
    this.name = name;
    this.outDir = join(outDir, name);
    mkdirSync(this.outDir, { recursive: true });
    this.requests = [];
    this.console = [];
    this.nextId = 1;
    this.pending = new Map();
    this.handlers = new Map();
    // Servers (host:port) the page cannot reach for now, as if the network were down.
    this.unreachable = new Set();
    // Parts of the flow that could not run here, with the reason.
    this.skipped = [];
  }

  async launch() {
    const port = Number(options.port);
    this.process = spawn(
      findChrome(),
      [
        '--headless=new',
        `--remote-debugging-port=${port}`,
        // A new profile every time, also with a reused --out: the flows start signed out.
        `--user-data-dir=${mkdtempSync(join(this.outDir, 'profile-'))}`,
        // The browser cannot look up any other server, also for its own background requests.
        `--host-resolver-rules=MAP * ~NOTFOUND, ${ALLOWED_HOSTNAMES.map((name) => `EXCLUDE ${name}`).join(', ')}`,
        '--no-proxy-server',
        '--no-first-run',
        '--no-default-browser-check',
        '--disable-extensions',
        '--disable-sync',
        '--disable-background-networking',
        '--disable-component-update',
        '--window-size=412,915',
        'about:blank',
      ],
      { stdio: 'ignore' },
    );
    let url;
    for (let attempt = 0; attempt < 75 && !url; attempt++) {
      try {
        const targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
        url = targets.find((target) => target.type === 'page')?.webSocketDebuggerUrl;
      } catch {
        // Not listening yet.
      }
      if (!url) await sleep(200);
    }
    if (!url) throw new Error('the browser did not start');
    this.socket = new WebSocket(url);
    this.socket.onmessage = (event) => this.receive(JSON.parse(event.data));
    await new Promise((opened, failed) => {
      this.socket.onopen = opened;
      this.socket.onerror = failed;
    });
    this.on('Network.requestWillBeSent', ({ request }) => this.requests.push(request.url));
    this.on('Network.webSocketCreated', ({ url }) => this.requests.push(url));
    // Requests to any other server are recorded and refused, so that nothing leaves the
    // machine even when the check fails.
    this.on('Fetch.requestPaused', ({ requestId, request }) => {
      if (isAllowed(request.url) && this.unreachable.has(new URL(request.url).host)) {
        this.send('Fetch.failRequest', { requestId, errorReason: 'InternetDisconnected' }).catch(() => {});
      } else if (isAllowed(request.url)) {
        this.send('Fetch.continueRequest', { requestId }).catch(() => {});
      } else {
        this.requests.push(request.url);
        this.send('Fetch.failRequest', { requestId, errorReason: 'BlockedByClient' }).catch(() => {});
      }
    });
    await this.send('Fetch.enable', { patterns: [{ urlPattern: '*', requestStage: 'Request' }] });
    this.on('Runtime.consoleAPICalled', ({ type, args }) =>
      this.console.push(`${type}: ${args.map((arg) => arg.value ?? arg.description ?? '').join(' ')}`),
    );
    this.on('Runtime.exceptionThrown', ({ exceptionDetails }) =>
      this.console.push(`exception: ${exceptionDetails.exception?.description ?? exceptionDetails.text}`),
    );
    for (const domain of ['Network', 'Runtime', 'Page']) await this.send(`${domain}.enable`);
    await this.send('Network.setUserAgentOverride', { userAgent: PHONE_USER_AGENT });
    await this.send('Emulation.setDeviceMetricsOverride', {
      width: 412,
      height: 915,
      deviceScaleFactor: 1,
      mobile: false,
    });
  }

  receive(message) {
    if (message.id && this.pending.has(message.id)) {
      const { done, failed } = this.pending.get(message.id);
      this.pending.delete(message.id);
      message.error ? failed(new Error(JSON.stringify(message.error))) : done(message.result);
    } else if (message.method) {
      for (const handler of this.handlers.get(message.method) ?? []) handler(message.params);
    }
  }

  send(method, params = {}) {
    const id = this.nextId++;
    this.socket.send(JSON.stringify({ id, method, params }));
    return new Promise((done, failed) => this.pending.set(id, { done, failed }));
  }

  on(method, handler) {
    this.handlers.set(method, [...(this.handlers.get(method) ?? []), handler]);
  }

  async close() {
    await this.send('Browser.close').catch(() => {});
    await sleep(500);
    if (this.process?.exitCode === null) this.process.kill();
  }

  async evaluate(expression) {
    const { result, exceptionDetails } = await this.send('Runtime.evaluate', {
      expression: `(() => { ${DOM_HELPERS} return (${expression}); })()`,
      awaitPromise: true,
      returnByValue: true,
    });
    if (exceptionDetails) throw new Error(`page script failed: ${exceptionDetails.text}`);
    return result.value;
  }

  async screenshot(name) {
    await sleep(500); // Lets state animations (e.g. a button becoming enabled) finish.
    const { data } = await this.send('Page.captureScreenshot', { format: 'png' });
    writeFileSync(join(this.outDir, `${name}.png`), Buffer.from(data, 'base64'));
  }

  async waitFor(description, expression, timeout = 20000) {
    const start = Date.now();
    while (Date.now() - start < timeout) {
      if (await this.evaluate(`Boolean(${expression})`)) return;
      await sleep(250);
    }
    await this.screenshot('timeout');
    // What the accessibility tree held instead (synthetic data only).
    const labels = await this.evaluate(
      `__all(__NODES).map((node) => (node.getAttribute('role') || node.tagName.toLowerCase()) + ' | ' + __label(node))`,
    );
    writeFileSync(join(this.outDir, 'timeout-semantics.txt'), labels.join('\n'));
    throw new Error(`timed out waiting for ${description}`);
  }

  async at(path) {
    await this.waitFor(`the address ${path}`, `location.hash.split('?')[0] === '#${path}'`);
    log(this.name, 'at', path);
  }

  shows(prefix) {
    return `__all(__NODES).some((node) => __label(node).startsWith(${JSON.stringify(prefix)}))`;
  }

  /** Loads the app afresh and turns on Flutter's accessibility tree, which the steps use. */
  async open(hash = '') {
    // Through about:blank, because a change of the #… part alone would not reload the page.
    await this.send('Page.navigate', { url: 'about:blank' });
    await sleep(200);
    await this.send('Page.navigate', { url: `${options.app}${hash}` });
    await this.waitFor('the app to start', `__all('flt-semantics-placeholder').length > 0`, 60000);
    // On phones Flutter turns the tree on only for a tap at the exact centre of the placeholder
    // (where TalkBack taps), so a real mouse event is sent there.
    const centre = await this.evaluate(`(() => {
      const rect = __all('flt-semantics-placeholder')[0].getBoundingClientRect();
      return { x: rect.left + rect.width / 2, y: rect.top + rect.height / 2 };
    })()`);
    for (const type of ['mousePressed', 'mouseReleased']) {
      await this.send('Input.dispatchMouseEvent', { type, ...centre, button: 'left', clickCount: 1 });
    }
    await this.waitFor('the accessibility tree', `__all('flt-semantics').length > 3`);
    // Flutter ignores taps from the tree for a moment after real pointer events.
    await sleep(1500);
  }

  async tap(label, role = 'button') {
    const node = `__find('flt-semantics[role="${role}"]', ${JSON.stringify(label)})`;
    await this.waitFor(`${role} "${label}"`, node);
    await this.evaluate(`${node}.click()`);
    await sleep(400);
  }

  async type(label, text) {
    const field = `__all('input, textarea').find((input) =>
      (input.getAttribute('aria-label') || '').startsWith(${JSON.stringify(label)}))`;
    await this.waitFor(`the field "${label}"`, field);
    // A screen that has just opened may still connect its field to the keyboard and overwrite
    // what was typed: try again until the field keeps it.
    let value;
    for (let attempt = 0; attempt < 4; attempt++) {
      await this.evaluate(`(() => { const input = ${field}; input.click(); input.focus(); })()`);
      await sleep(300);
      await this.evaluate(`${field}.select()`); // Replaces what the field holds.
      await sleep(200);
      await this.send('Input.insertText', { text });
      await sleep(500);
      value = await this.evaluate(`${field}.value`);
      if (value === text) return;
    }
    // Synthetic values only, so they can be shown.
    throw new Error(`the field "${label}" holds ${JSON.stringify(value)}, not ${JSON.stringify(text)}`);
  }

  /** Records a part of the flow that cannot run here. */
  skip(reason) {
    this.skipped.push(reason);
    log(this.name, 'skips', reason);
  }

  /** Every server the page tried to contact other than the app, the API and the emulator. */
  foreignHosts() {
    const hosts = new Set();
    for (const url of this.requests) {
      if (!isAllowed(url)) {
        const parsed = new URL(url);
        hosts.add(`${parsed.protocol}//${parsed.host}`);
      }
    }
    return [...hosts];
  }
}

const ALLOWED_URLS = [options.app, options.api, options.emulator].map((url) => new URL(url));
const ALLOWED_HOSTS = new Set(ALLOWED_URLS.map((url) => url.host));
const ALLOWED_HOSTNAMES = [...new Set(ALLOWED_URLS.map((url) => url.hostname))];

/** The app, the API and the emulator; data:, blob: and about: URLs stay in the browser. */
function isAllowed(url) {
  const parsed = new URL(url);
  if (['data:', 'blob:', 'about:'].includes(parsed.protocol)) return true;
  return ['http:', 'https:', 'ws:', 'wss:'].includes(parsed.protocol) && ALLOWED_HOSTS.has(parsed.host);
}

// Finds elements in the page, including inside open shadow roots. __NODES: the accessibility
// tree's nodes; headings are h1…h6 elements rather than flt-semantics.
const DOM_HELPERS = `
  const __NODES = 'flt-semantics, h1, h2, h3, h4, h5, h6, header';
  const __all = (selector) => {
    const found = [];
    const visit = (root) => {
      found.push(...root.querySelectorAll(selector));
      for (const element of root.querySelectorAll('*')) if (element.shadowRoot) visit(element.shadowRoot);
    };
    visit(document);
    return found;
  };
  const __label = (element) =>
    (element.getAttribute('aria-label') || element.textContent || '').trim().replace(/\\s+/g, ' ');
  const __find = (selector, label) =>
    __all(selector).find((element) => __label(element) === label) ||
    __all(selector).find((element) => __label(element).startsWith(label));
`;

async function emulatorJson(path) {
  return (await fetch(`${options.emulator}/emulator/v1/projects/${PROJECT}/${path}`)).json();
}

/** The newest email of this kind (VERIFY_EMAIL, PASSWORD_RESET) the emulator "sent" to the address. */
async function emailCode(email, requestType) {
  for (let attempt = 0; attempt < 40; attempt++) {
    const { oobCodes = [] } = await emulatorJson('oobCodes');
    const code = oobCodes.filter((entry) => entry.email === email && entry.requestType === requestType).at(-1);
    if (code) return code;
    await sleep(250);
  }
  throw new Error(`no ${requestType} email in the emulator`);
}

const emailLink = async (email, requestType) => (await emailCode(email, requestType)).oobLink;

async function latestTextMessage() {
  const { verificationCodes = [] } = await emulatorJson('verificationCodes');
  return verificationCodes.filter((entry) => entry.phoneNumber === PHONE).at(-1);
}

async function newTextMessageCode(previous) {
  for (let attempt = 0; attempt < 60; attempt++) {
    const latest = await latestTextMessage();
    if (latest && latest.sessionInfo !== previous?.sessionInfo) return latest.code;
    await sleep(250);
  }
  throw new Error('no new text message code in the emulator');
}

async function signIn(page, account) {
  await page.tap('Sign in');
  await page.at('/sign-in');
  await page.type('Email address', account.email);
  await page.type('Password', account.password);
  await page.tap('Sign in');
}

/** A wrong password on the sign-in screen: the message, then the right password. */
async function wrongPasswordFirst(page, rightPassword) {
  await page.waitFor('the wrong-password notice', page.shows('The email address or password is not correct'));
  await page.type('Password', rightPassword);
  await page.tap('Sign in');
}

/** Sets up the text-message second factor on /second-factor. */
async function enrolTextMessages(page, { wrongCodeFirst = false } = {}) {
  await page.at('/second-factor');
  const before = await latestTextMessage();
  await page.type('Mobile number', PHONE_TYPED);
  await page.tap('Send code');
  const code = await newTextMessageCode(before);
  await page.waitFor('the code step', page.shows(`Enter the 6-digit code we sent to ${PHONE}`));
  if (wrongCodeFirst && code !== '000000') {
    await page.type('6-digit code', '000000');
    await page.tap('Confirm');
    await page.waitFor('the wrong-code notice', page.shows('The code is not correct'));
  }
  await page.type('6-digit code', code);
  await page.tap('Confirm');
}

/**
 * Opens the app again in the same browser: the kept sign-in must be restored, and checked with
 * the emulator, not with Firebase's real servers (which the final check of requests would see).
 */
async function returnLater(page, home) {
  await page.open();
  await page.at(home);
}

/**
 * A viewport tall enough for a whole dashboard: Flutter puts only what is on screen into the
 * accessibility tree, so that "not shown" really means not on the page.
 */
async function wholePage(page) {
  await page.send('Emulation.setDeviceMetricsOverride', {
    width: 412,
    height: 3200,
    deviceScaleFactor: 1,
    mobile: false,
  });
  await sleep(1000);
}

/** Fails when any of these texts is anywhere in the page's accessibility tree. */
async function expectNotShown(page, texts) {
  for (const text of texts) {
    const anywhere = `__all(__NODES).some((node) => __label(node).includes(${JSON.stringify(text)}))`;
    if (await page.evaluate(anywhere)) throw new Error(`the page shows "${text}"`);
  }
}

/**
 * Sets the page's clock (Date.now, which the app's clock reads) [minutes] ahead of the real
 * time, as if that time had passed without input. Gone when the page is loaded again.
 */
async function clockAhead(page, minutes) {
  await page.evaluate(`(() => {
    if (!window.__webCheckRealNow) {
      window.__webCheckRealNow = Date.now.bind(Date);
      Date.now = () => window.__webCheckRealNow() + (window.__webCheckOffset || 0);
    }
    window.__webCheckOffset = ${Number(minutes)} * 60000;
    return true;
  })()`);
}

/** Waits [ms] and fails if the app left [path] meanwhile (for example signed out). */
async function stillAt(page, path, ms) {
  await sleep(ms);
  const hash = (await page.evaluate('location.hash')).split('?')[0];
  if (hash !== `#${path}`) throw new Error(`the app left ${path} for ${hash}`);
}

/**
 * Firebase Auth started without a pop-up and redirect resolver (web/flutter_bootstrap.js). Asked
 * through the SDK's public API: without a resolver, getRedirectResult() fails at once.
 */
async function expectNoPopupRedirectResolver(page) {
  const start = await page.evaluate(`(async () => ({
    phone: navigator.userAgent.includes('Android'),
    redirect: await window.firebase_auth.getRedirectResult(window.firebase_auth.getAuth()).then(
      () => 'a resolver is set',
      (error) => error.code,
    ),
  }))()`);
  if (!start.phone || start.redirect !== 'auth/argument-error') {
    throw new Error(
      `Firebase Auth has a pop-up and redirect resolver (${start.redirect}); on phones it loads a script from apis.google.com`,
    );
  }
}

const FLOWS = {
  /** Sign-up, email verification, registration, sign out of all devices, wrong and right password. */
  async parent(page) {
    await page.open();
    await page.at('/welcome');
    await expectNoPopupRedirectResolver(page);
    await page.tap('Create a parent account');
    await page.at('/sign-up');
    await page.type('Email address', PARENT.email);
    await page.type('Password', PARENT.password);
    await page.tap('Create sign-in');
    await page.at('/verify-email');
    await page.tap("I've opened the link");
    await page.waitFor('the not-yet notice', page.shows('Your email address is not confirmed yet'));
    await fetch(await emailLink(PARENT.email, 'VERIFY_EMAIL'));
    await page.tap("I've opened the link");
    await page.at('/register');
    await page.type('Full name', PARENT.name);
    await page.type('Mobile number', PHONE_TYPED);
    await page.tap('I have read and accept these documents.', 'checkbox');
    await page.screenshot('register');
    await page.tap('Create account');
    await page.at('/parent');
    await page.evaluate(`location.hash = '#/parent/more/settings'`);
    await page.at('/parent/more/settings');
    await page.waitFor('the account', page.shows(`Signed in as ${PARENT.name}`));
    await page.tap('Sign out of all devices');
    await page.tap('Sign out everywhere');
    await page.at('/welcome');
    await signIn(page, { ...PARENT, password: WRONG_PASSWORD });
    await wrongPasswordFirst(page, PARENT.password);
    await page.at('/parent');
    await returnLater(page, '/parent');
  },

  /** Staff: set up the text-message second factor, sign out, sign in with a code. */
  async staff(page) {
    await resetSeededSignIn(THERAPIST);
    await page.open();
    await page.at('/welcome');
    await signIn(page, THERAPIST);
    await enrolTextMessages(page, { wrongCodeFirst: true });
    await page.at('/therapist');
    await page.evaluate(`location.hash = '#/therapist/more/settings'`);
    await page.at('/therapist/more/settings');
    await page.tap('Sign out');
    await page.at('/welcome');
    const beforeSignIn = await latestTextMessage();
    await signIn(page, THERAPIST);
    const signInCode = await newTextMessageCode(beforeSignIn);
    await page.waitFor('the sign-in code step', page.shows('We sent a 6-digit code by text message to'));
    await page.screenshot('sign-in-code');
    await page.type('6-digit code', signInCode);
    await page.tap('Confirm');
    await page.at('/therapist');
    await returnLater(page, '/therapist');
  },

  /** A parent's optional second factor (AUTH-04): added in Settings, used to sign in, removed. */
  async security(page) {
    await resetSeededSignIn(PARENT_ONE);
    await page.open();
    await page.at('/welcome');
    await signIn(page, PARENT_ONE);
    await page.at('/parent');
    await page.evaluate(`location.hash = '#/parent/more/settings'`);
    await page.at('/parent/more/settings');
    await page.waitFor('the second step off', page.shows('You sign in with your password only'));
    await page.tap('Add a second step');
    await page.at('/parent/more/settings/second-factor');
    const before = await latestTextMessage();
    await page.type('Mobile number', PHONE_TYPED);
    await page.tap('Send code');
    const code = await newTextMessageCode(before);
    await page.waitFor('the code step', page.shows(`Enter the 6-digit code we sent to ${PHONE}`));
    await page.type('6-digit code', code);
    await page.tap('Confirm');
    await page.at('/parent/more/settings');
    await page.waitFor('the second step on', page.shows('Each sign-in also needs a code sent by text message to the number ending in 0100'));
    await page.screenshot('parent-second-factor');
    await page.tap('Sign out');
    await page.at('/welcome');
    const beforeSignIn = await latestTextMessage();
    await signIn(page, PARENT_ONE);
    const signInCode = await newTextMessageCode(beforeSignIn);
    await page.waitFor('the sign-in code step', page.shows('We sent a 6-digit code by text message to'));
    await page.type('6-digit code', signInCode);
    await page.tap('Confirm');
    await page.at('/parent');
    await page.evaluate(`location.hash = '#/parent/more/settings'`);
    await page.at('/parent/more/settings');
    await page.tap('Remove the second step');
    await page.tap('Remove');
    // Firebase may end the sign-in as the factor goes; either way the password alone works next.
    await page.waitFor(
      'the second step removed',
      `location.hash === '#/welcome' || ${page.shows('You sign in with your password only')}`,
    );
    if ((await page.evaluate('location.hash')) !== '#/welcome') {
      await page.tap('Sign out');
      await page.at('/welcome');
    }
    await signIn(page, PARENT_ONE);
    await page.at('/parent');
  },

  /**
   * Invitation links: incomplete, no longer valid (used, revoked, expired and unknown tokens are
   * answered alike), and a real one from an admin, accepted through to the second factor.
   */
  async invitation(page) {
    await page.open('#/invitation');
    await page.waitFor('the missing-token notice', page.shows('This link is incomplete'));
    await page.open(`#/invitation?token=${'A'.repeat(43)}`);
    await page.at('/invitation');
    await page.waitFor('the invitation', page.shows('You have been invited to join CIMHANS Care'));
    await page.tap('Create sign-in');
    await page.at('/sign-up');
    await page.waitFor('the invited sign-up', page.shows('Create your sign-in'));
    await page.type('Email address', INVITEE.email);
    await page.type('Password', INVITEE.password);
    await page.tap('Create sign-in');
    await page.at('/verify-email');
    await fetch(await emailLink(INVITEE.email, 'VERIFY_EMAIL'));
    await page.tap("I've opened the link");
    // A verified sign-in without an account: with the link's token kept, /register accepts it.
    await page.at('/register');
    await page.waitFor('the documents', page.shows('Accept the documents below'));
    await page.tap('I have read and accept these documents.', 'checkbox');
    await page.tap('Accept invitation');
    await page.waitFor('the invalid-invitation notice', page.shows('This invitation link is no longer valid'));
    await page.screenshot('invitation-invalid');

    const db = await database();
    if (!db) return page.skip(`accepting a real invitation ${NEEDS_DATABASE}`);
    // The same verified sign-in opens a real invitation's link.
    await page.open(`#/invitation?token=${await newInvitation(db)}`);
    await page.at('/invitation');
    await page.waitFor('the documents', page.shows('Accept the documents below'));
    await page.tap('I have read and accept these documents.', 'checkbox');
    await page.tap('Accept invitation');
    await enrolTextMessages(page);
    await page.at('/therapist');
    await returnLater(page, '/therapist');
  },

  /** Sample Parent Two has documents to accept: the review screen, then the parent area. */
  async consent(page) {
    await resetSeededSignIn(PARENT_TWO);
    const db = await database();
    if (db) {
      await documentsPendingAgain(db, PARENT_TWO);
    } else {
      const me = await callApi('GET', '/me', (await passwordSignIn(PARENT_TWO)).idToken);
      if (me.pendingConsents.length === 0) {
        return page.skip(`Sample Parent Two accepted the documents in an earlier run; again ${NEEDS_DATABASE}`);
      }
    }
    await page.open();
    await page.at('/welcome');
    await signIn(page, PARENT_TWO);
    await page.at('/consents');
    await page.waitFor('the updated documents', page.shows('The clinic has published new versions'));
    await page.waitFor('the placeholder marking', page.shows('NOT LEGAL TEXT'));
    await page.screenshot('consents');
    await page.tap('Accept and continue');
    await page.waitFor('the documents reminder', page.shows('Please read and accept the documents'));
    await page.tap('I have read and accept these documents.', 'checkbox');
    await page.tap('Accept and continue');
    await page.at('/parent');
    await returnLater(page, '/parent');
  },

  /** A forgotten password: the reset email, then the old password refused and the new one used. */
  async password(page) {
    await resetSeededSignIn(PARENT_ONE);
    await page.open();
    await page.at('/welcome');
    await page.tap('Sign in');
    await page.at('/sign-in');
    await page.tap('Forgot your password?');
    await page.at('/reset-password');
    await page.type('Email address', PARENT_ONE.email);
    await page.tap('Send the link');
    await page.waitFor('the sent notice', page.shows('If this address has a sign-in, we have sent a link'));
    // What the emulator's own page for the link does when the person chooses a new password.
    const newPassword = `${PARENT_ONE.password}-new`;
    const { oobCode } = await emailCode(PARENT_ONE.email, 'PASSWORD_RESET');
    await identityToolkit('v1/accounts:resetPassword', { oobCode, newPassword });
    await page.tap('Back to sign in');
    await page.at('/sign-in');
    await page.type('Email address', PARENT_ONE.email);
    await page.type('Password', PARENT_ONE.password);
    await page.tap('Sign in');
    await wrongPasswordFirst(page, newPassword);
    await page.at('/parent');
  },

  /** The API cannot be reached: the account screen says so, and trying again works once it can. */
  async offline(page) {
    await resetSeededSignIn(PARENT_ONE);
    await page.open();
    await page.at('/welcome');
    await signIn(page, PARENT_ONE);
    await page.at('/parent');
    page.unreachable.add(new URL(options.api).host);
    await page.open();
    await page.at('/session-error');
    await page.waitFor('the connection notice', page.shows("We couldn't reach CIMHANS Care"));
    await page.screenshot('api-unreachable');
    page.unreachable.clear();
    await page.tap('Try again');
    await page.at('/parent');
  },

  /**
   * Parent home (PAR-01, PAR-02) and Support (PAR-14): two children never mixed, no idle lock
   * for parents, and no trace of this family once another parent signs in on the same browser.
   */
  async home(page) {
    await resetSeededSignIn(PARENT_THREE);
    await resetSeededSignIn(PARENT_ONE);
    await page.open();
    await page.at('/welcome');
    await signIn(page, PARENT_THREE);
    await page.at('/parent');
    await wholePage(page);
    await page.waitFor('the greeting', page.shows('Hello, Sample Parent Three'));
    await page.tap('Sample Child Three', 'checkbox');
    await page.waitFor('the activity due today', page.shows('Sample calm-down routine'));
    await page.waitFor('the care team', page.shows('Sample Trainee Therapist'));
    await page.screenshot('parent-home');
    await page.tap('Sample Child Four', 'checkbox');
    await page.waitFor('no appointment', page.shows('No appointment is booked.'));
    await page.waitFor('no care team yet', page.shows("The clinic assigns your child's care team."));
    await expectNotShown(page, ['Sample calm-down routine', 'Sample Trainee Therapist']);
    await page.screenshot('parent-home-second-child');
    await page.tap('Need urgent help?');
    await page.at('/parent/more/support');
    await page.waitFor('the notice', page.shows('Messages are answered during clinic hours'));
    await page.waitFor('the urgent help', page.shows('Urgent help'));
    // The numbers themselves reach screen readers: as a text field they were only a value, which
    // the web does not expose.
    await page.waitFor('the emergency number', page.shows('National emergency number 112'));
    await page.waitFor('the helpline', page.shows('Tele-MANAS national mental health helpline 14416'));
    await page.waitFor('the clinic phone', page.shows('Phone +91 95156 90010'));
    await page.waitFor('the unconfirmed marking', page.shows('Not yet confirmed by CIMHANS'));
    await page.waitFor('the clinic', page.shows('CIMHANS – Child Development Center and Psychology Clinic'));
    await page.waitFor('the opening hours', page.shows('Opening hours'));
    await page.screenshot('support');
    // Parents have no idle lock: three hours later they are still signed in.
    await clockAhead(page, 180);
    await stillAt(page, '/parent/more/support', 20000);
    await returnLater(page, '/parent');
    await page.evaluate(`location.hash = '#/parent/more/settings'`);
    await page.at('/parent/more/settings');
    await page.tap('Sign out');
    await page.at('/welcome');
    await signIn(page, PARENT_ONE);
    await page.at('/parent');
    await page.waitFor('the other family', page.shows('Hello, Sample Parent One'));
    await page.waitFor('their child', page.shows('Sample Child One'));
    await expectNotShown(page, ['Sample Child Three', 'Sample Child Four', 'Sample calm-down routine']);
    await page.screenshot('parent-home-other-family');
  },

  /**
   * The therapist's "Today" (THR-01) with their own patients only; the idle lock (AUTH-11),
   * counting a click on the accessibility tree (as a screen reader sends it) as activity.
   */
  async today(page) {
    await resetSeededSignIn(THERAPIST);
    await page.open();
    await page.at('/welcome');
    await signIn(page, THERAPIST);
    await enrolTextMessages(page);
    await page.at('/therapist');
    await wholePage(page);
    await page.waitFor('the greeting', page.shows('Hello, Sample Speech Therapist'));
    await page.waitFor('the counts', page.shows('Assigned patients'));
    await page.waitFor('their patient', page.shows('Sample Child One'));
    // Child Three is the trainee therapist's patient, Child Four nobody's yet.
    await expectNotShown(page, ['Sample Child Three', 'Sample Child Four', 'Sample calm-down routine']);
    await page.screenshot('therapist-today');
    // The app's tabs share the sign-in, so they share activity too (a BroadcastChannel). A second
    // channel in this page stands in for another tab: the browser delivers between channels of
    // the same name, only never back to the sender.
    await page.evaluate(`(() => {
      window.__webCheckShared = 0;
      window.__webCheckTab = new BroadcastChannel('cimhans-care-activity');
      window.__webCheckTab.onmessage = () => window.__webCheckShared++;
      return true;
    })()`);
    await clockAhead(page, 20);
    await page.tap('Refresh');
    await page.waitFor('the activity told to the other tabs', 'window.__webCheckShared >= 1');
    await clockAhead(page, 40);
    await stillAt(page, '/therapist', 20000);
    // Someone uses the app in "another tab": the idle time starts again here as well.
    await page.evaluate(`(window.__webCheckTab.postMessage(null), true)`);
    await clockAhead(page, 60);
    await stillAt(page, '/therapist', 20000);
    await clockAhead(page, 71);
    await page.waitFor('the idle sign-out', `location.hash.split('?')[0] === '#/sign-in'`, 30000);
    await page.waitFor('the idle notice', page.shows('You were signed out after 30 minutes without activity'));
    await page.screenshot('idle-lock-signed-out');
  },

  /** The admin overview (ADM-01): counts by permission, the week as a chart and a table, no names. */
  async overview(page) {
    await resetSeededSignIn(CLINIC_ADMIN);
    await page.open();
    await page.at('/welcome');
    await signIn(page, CLINIC_ADMIN);
    await enrolTextMessages(page);
    await page.at('/admin');
    await wholePage(page);
    await page.waitFor('the overview', page.shows('Clinic overview'));
    await page.waitFor('the patients', page.shows('Registered'));
    await page.waitFor('the weekly chart', page.shows('This week, Monday to Sunday'));
    await page.waitFor('the queues', page.shows('Needs attention'));
    await page.screenshot('admin-overview');
    await page.tap('Show as table');
    await page.waitFor('the table', page.shows('Show as chart'));
    await page.screenshot('admin-overview-table');
    await expectNotShown(page, ['Sample Child']);
    await returnLater(page, '/admin');
  },

  /** Privacy requests in Settings (AUTH-13): the empty list, the form's checks, sending one. */
  async privacy(page) {
    await registeredParent(PRIVACY_PARENT, PRIVACY_PARENT_PHONE);
    await page.open();
    await page.at('/welcome');
    await signIn(page, PRIVACY_PARENT);
    await page.at('/parent');
    await page.evaluate(`location.hash = '#/parent/more/settings'`);
    await page.at('/parent/more/settings');
    await page.tap('Privacy requests');
    await page.at('/parent/more/settings/privacy-requests');
    await page.waitFor('the empty list', page.shows('You have not sent any privacy requests'));
    await page.waitFor('the placeholder notice', page.shows('NOT LEGAL TEXT. The clinic has not yet confirmed'));
    await page.tap('New request');
    await page.at('/parent/more/settings/privacy-requests/new');
    await page.tap('Send request');
    await page.waitFor('the missing-kind notice', page.shows('Choose what you would like to ask for'));
    // Asking to delete the account is confirmed first; cancelling sends nothing.
    await page.tap('Delete my account', 'radio');
    await page.tap('Send request');
    await page.waitFor('the deletion dialog', page.shows('Ask to delete your account?'));
    await page.screenshot('privacy-delete-dialog');
    await page.tap('Cancel');
    await page.tap('Correct my information', 'radio');
    await page.type('Details (optional)', 'Synthetic web check: my name is spelt wrongly.');
    await page.tap('Send request');
    await page.waitFor('the confirmation', page.shows('Request sent'));
    await page.screenshot('privacy-request-sent');
    const { idToken } = await passwordSignIn(PRIVACY_PARENT);
    const recorded = await callApi('GET', '/me/privacy-requests', idToken);
    if (recorded.items.length !== 1 || recorded.items[0].kind !== 'correction') {
      throw new Error(`the API holds ${recorded.items.length} requests, not one correction`);
    }
    await page.tap('Back to privacy requests');
    await page.at('/parent/more/settings/privacy-requests');
    await page.waitFor('the request in the list', page.shows('Correct my information'));
    await page.waitFor('its reference', page.shows(`Reference: ${recorded.items[0].id}`));
    await page.screenshot('privacy-requests');
  },

  /** An account the clinic deactivated: the account screen says so, and signing out works. */
  async account(page) {
    const db = await database();
    if (!db) return page.skip(`a deactivated account ${NEEDS_DATABASE}`);
    await registeredParent(INACTIVE_PARENT, INACTIVE_PARENT_PHONE);
    await db.query(
      `update users set status = 'deactivated', deactivated_at = now(), deactivation_reason = 'Sample web check'
        where lower(email) = lower($1)`,
      [INACTIVE_PARENT.email],
    );
    await page.open();
    await page.at('/welcome');
    await signIn(page, INACTIVE_PARENT);
    await page.at('/session-error');
    await page.waitFor('the inactive notice', page.shows('This account is not active'));
    await page.screenshot('account-inactive');
    await page.tap('Sign out');
    await page.at('/welcome');
  },
};

const names = options.flow === 'all' ? Object.keys(FLOWS) : [options.flow];
if (names.some((name) => !FLOWS[name])) {
  console.error(`Unknown flow. Choose one of: all, ${Object.keys(FLOWS).join(', ')}.`);
  process.exit(2);
}
const outDir = options.out ?? mkdtempSync(join(tmpdir(), 'cimhans-web-check-'));
mkdirSync(outDir, { recursive: true });
log('screenshots, requests and console output go to', outDir);
log(DATABASE_URL ? 'preconditions are written to the local PostgreSQL database' : `some parts are skipped: ${NEEDS_DATABASE}`);

const results = { passed: [], partly: [], skipped: [], failed: [] };
for (const name of names) {
  const page = new Browser(name, outDir);
  try {
    await page.launch();
    await FLOWS[name](page);
    const foreign = page.foreignHosts();
    if (foreign.length > 0) throw new Error(`the page contacted other servers: ${foreign.join(', ')}`);
    const requests = `${page.requests.length} requests, app, API and emulator only`;
    if (page.skipped.length > 0 && page.requests.length === 0) {
      results.skipped.push(name);
      log(name, 'SKIPPED:', page.skipped.join('; '));
    } else if (page.skipped.length > 0) {
      results.partly.push(name);
      log(name, 'PASSED IN PART', `(${requests}); skipped: ${page.skipped.join('; ')}`);
    } else {
      results.passed.push(name);
      log(name, 'PASSED', `(${requests})`);
    }
  } catch (error) {
    results.failed.push(name);
    log(name, 'FAILED:', error.message);
    const foreign = page.foreignHosts();
    if (foreign.length > 0) log(name, 'also tried to contact (refused):', foreign.join(', '));
  } finally {
    writeFileSync(join(page.outDir, 'requests.txt'), page.requests.join('\n'));
    writeFileSync(join(page.outDir, 'console.txt'), page.console.join('\n'));
    await page.close();
  }
}
await databaseClient?.end();
const list = (flows) => flows.join(', ') || 'none';
log(
  `passed: ${list(results.passed)}; passed in part: ${list(results.partly)};`,
  `skipped: ${list(results.skipped)}; failed: ${list(results.failed)}`,
);
process.exit(results.failed.length === 0 ? 0 : 1);
