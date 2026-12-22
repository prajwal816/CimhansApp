// Local check of the web app in a real browser (development only).
//
// Drives a web build made with config/dev.json through the sign-in flows, in headless Chrome or
// Edge with a phone user agent, against the Firebase Auth emulator and the local API, and fails
// if the page contacts any other server (ADR-016). Synthetic accounts only; the identity
// provider is always the emulator. See README.md for the servers this expects.
//
//   node web-check.mjs [--flow all|parent|staff|invitation] [--chrome PATH] [--out DIR]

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

const PROJECT = 'demo-cimhans-care';
const REPO = resolve(dirname(fileURLToPath(import.meta.url)), '../../..');
const RUN = Date.now().toString(36);
// On phones the Firebase SDK would prepare its pop-up sign-in at start-up and load a script
// from apis.google.com; the resolver shim in web/flutter_bootstrap.js must prevent that.
const PHONE_USER_AGENT =
  'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) ' +
  'Chrome/131.0.0.0 Mobile Safari/537.36';

// Synthetic people only (AGENTS.md §1). The therapist is the dev seed's "Sample Speech Therapist".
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
// The 555-01xx range is reserved for fiction.
const PHONE_TYPED = '+1 555 555 0100';
const PHONE = '+15555550100';

const sleep = (ms) => new Promise((done) => setTimeout(done, ms));
const log = (...parts) => console.log(new Date().toISOString().slice(11, 19), ...parts);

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

function emulatorHost() {
  const url = new URL(options.emulator);
  if (!['127.0.0.1', 'localhost'].includes(url.hostname)) {
    throw new Error('The emulator must run on this machine (127.0.0.1 or localhost).');
  }
  return url.host;
}

/** Gives the seeded therapist a fresh emulator sign-in: same uid, verified, no second factor. */
async function resetTherapistInEmulator() {
  // Only ever the emulator: firebase-admin talks to it, not to Firebase, when this is set.
  process.env.FIREBASE_AUTH_EMULATOR_HOST = emulatorHost();
  const require = createRequire(join(REPO, 'backend', 'package.json'));
  const { initializeApp, getApps } = require('firebase-admin/app');
  const { getAuth } = require('firebase-admin/auth');
  const app = getApps()[0] ?? initializeApp({ projectId: PROJECT });
  const auth = getAuth(app);
  await auth.deleteUser(THERAPIST.uid).catch(() => {});
  await auth.createUser({
    uid: THERAPIST.uid,
    email: THERAPIST.email,
    emailVerified: true,
    password: THERAPIST.password,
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
      if (isAllowed(request.url)) {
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
    throw new Error(`timed out waiting for ${description}`);
  }

  async at(path) {
    await this.waitFor(`the address ${path}`, `location.hash.split('?')[0] === '#${path}'`);
    log(this.name, 'at', path);
  }

  shows(prefix) {
    return `__all('flt-semantics').some((node) => __label(node).startsWith(${JSON.stringify(prefix)}))`;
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

// Finds elements in the page, including inside open shadow roots.
const DOM_HELPERS = `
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

async function verificationLink(email) {
  const { oobCodes = [] } = await emulatorJson('oobCodes');
  return oobCodes.filter((code) => code.email === email && code.requestType === 'VERIFY_EMAIL').at(-1)?.oobLink;
}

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

/**
 * Opens the app again in the same browser: the kept sign-in must be restored, and checked with
 * the emulator, not with Firebase's real servers (which the final check of requests would see).
 */
async function returnLater(page, home) {
  await page.open();
  await page.at(home);
}

const FLOWS = {
  /** Sign-up, email verification, registration, sign out of all devices, sign in again. */
  async parent(page) {
    await page.open();
    await page.at('/welcome');
    const shim = await page.evaluate(`({
      phone: navigator.userAgent.includes('Android'),
      prepares: window.firebase_auth?.browserPopupRedirectResolver?.prototype?._shouldInitProactively,
    })`);
    if (!shim.phone || shim.prepares !== false) {
      throw new Error('the pop-up resolver would prepare itself at start-up on phones');
    }
    await page.tap('Create a parent account');
    await page.at('/sign-up');
    await page.type('Email address', PARENT.email);
    await page.type('Password', PARENT.password);
    await page.tap('Create sign-in');
    await page.at('/verify-email');
    await page.tap("I've opened the link");
    await page.waitFor('the not-yet notice', page.shows('Your email address is not confirmed yet'));
    let link;
    for (let attempt = 0; attempt < 20 && !link; attempt++) {
      link = await verificationLink(PARENT.email);
      if (!link) await sleep(250);
    }
    if (!link) throw new Error('no verification link in the emulator');
    await fetch(link);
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
    await signIn(page, PARENT);
    await page.at('/parent');
    await returnLater(page, '/parent');
  },

  /** Staff: set up the text-message second factor, sign out, sign in with a code. */
  async staff(page) {
    await resetTherapistInEmulator();
    await page.open();
    await page.at('/welcome');
    await signIn(page, THERAPIST);
    await page.at('/second-factor');
    const beforeEnrolment = await latestTextMessage();
    await page.type('Mobile number', PHONE_TYPED);
    await page.tap('Send code');
    const enrolmentCode = await newTextMessageCode(beforeEnrolment);
    await page.waitFor('the code step', page.shows(`Enter the 6-digit code we sent to ${PHONE}`));
    if (enrolmentCode !== '000000') {
      await page.type('6-digit code', '000000');
      await page.tap('Confirm');
      await page.waitFor('the wrong-code notice', page.shows('The code is not correct'));
    }
    await page.type('6-digit code', enrolmentCode);
    await page.tap('Confirm');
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

  /** An invitation link keeps its token through the start-up and leads to the invited sign-up. */
  async invitation(page) {
    await page.open('#/invitation');
    await page.waitFor('the missing-token notice', page.shows('This link is incomplete'));
    await page.open('#/invitation?token=synthetic-invitation-token');
    await page.at('/invitation');
    await page.waitFor('the invitation', page.shows('You have been invited to join CIMHANS Care'));
    await page.tap('Create sign-in');
    await page.at('/sign-up');
    await page.waitFor('the invited sign-up', page.shows('Create your sign-in'));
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

let failures = 0;
for (const name of names) {
  const page = new Browser(name, outDir);
  try {
    await page.launch();
    await FLOWS[name](page);
    const foreign = page.foreignHosts();
    if (foreign.length > 0) throw new Error(`the page contacted other servers: ${foreign.join(', ')}`);
    log(name, 'PASSED', `(${page.requests.length} requests, app, API and emulator only)`);
  } catch (error) {
    failures++;
    log(name, 'FAILED:', error.message);
    const foreign = page.foreignHosts();
    if (foreign.length > 0) log(name, 'also tried to contact (refused):', foreign.join(', '));
  } finally {
    writeFileSync(join(page.outDir, 'requests.txt'), page.requests.join('\n'));
    writeFileSync(join(page.outDir, 'console.txt'), page.console.join('\n'));
    await page.close();
  }
}
process.exit(failures === 0 ? 0 : 1);
