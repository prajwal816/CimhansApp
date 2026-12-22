# ADR-020 · Second factor and App Check outside the emulator

| | |
|---|---|
| Status | **Proposed**: needs CIMHANS decisions (below) |
| Written | 2026-12-22, M02.5 engineering verification |
| Decide by | When the Firebase project is created (D3), at the latest before the M09 security review. It does not block M03. |
| Related | AUTH-04 (second factor), AUTH-12 (App Check), ADR-004 (Firebase / Identity Platform), ADR-016 (no third-party requests from the web app), D2 (region), D3 (identity provider) |

## Question

How do staff (required) and parents (optional) prove a second factor, and how does the app prove
it is the real app (App Check), on the web, Android and iOS, once a real Firebase project replaces
the emulator, without silently breaking ADR-016?

## What is built today

- Text-message (SMS) second factor: required for staff before first use, optional for parents in
  Settings (enrol, sign in with a code, remove). Built on the Firebase SDK's phone multi-factor
  API; the number is stored only by the identity provider.
- Verified only against the Firebase Auth emulator in a browser (`infrastructure/local/web-check`:
  `staff`, `invitation`, `security` flows) and with the fake identity provider in widget tests.
  The emulator accepts SMS codes without reCAPTCHA because a `dev` build sets
  `appVerificationDisabledForTesting` (`lib/core/auth/firebase_auth_gateway.dart`).
- No TOTP (authenticator app), no App Check, no reCAPTCHA. Android and iOS have never been built.

## Facts this decision rests on

From the official Firebase and Google Cloud documentation, read on 2026-12-22 (pages change;
re-read them when deciding), and from local checks:

| # | Fact | Source |
|---|---|---|
| F1 | SMS codes on the web need a reCAPTCHA verifier (visible or invisible). Turning app verification off is for testing only: "Make sure app verification is not disabled for production apps". | firebase.google.com/docs/auth/web/phone-auth, …/web/multi-factor |
| F2 | The vendored SDK (`web/firebase/13.4.0/firebase-auth.js`) loads reCAPTCHA from `https://www.google.com/recaptcha/api.js` or `…/enterprise.js`, that is, from Google's servers, not from the app's origin. | local: `grep` of the vendored file |
| F3 | SMS sign-in and SMS multi-factor need the pay-as-you-go (Blaze) plan; Firebase lists per-project, per-number and per-address SMS limits. | firebase.google.com/docs/auth/limits, pricing pages |
| F4 | Firebase's Flutter multi-factor guide documents SMS only, and says "Avoid the use of SMS-based MFA" where stronger factors are available; Windows is not supported (not a target here). | firebase.google.com/docs/auth/flutter/multi-factor |
| F5 | TOTP multi-factor needs Firebase Authentication with Identity Platform, verified email addresses, the modular Web SDK 9.19.1 or later (vendored: 13.4.0) and, for project set-up, the Admin SDK (Node 11.6.0 or later; backend: firebase-admin 14.7.0). It is switched on per project (`multiFactorConfig`, `totpProviderConfig`). The TOTP guide covers the web. | firebase.google.com/docs/auth/web/totp-mfa |
| F6 | The installed FlutterFire `firebase_auth` 7.2.0 has a Dart TOTP API (`TotpMultiFactorGenerator`, `TotpSecret`). Whether it works on Android and iOS was not checked: nothing was built for them. | local: pub cache |
| F7 | The Auth emulator refuses TOTP. `POST …/accounts/mfaEnrollment:start` with `totpEnrollmentInfo` answered `400 INVALID_ARGUMENT : ((Missing phoneEnrollmentInfo.))`; the same call with `phoneEnrollmentInfo` answered `200`. TOTP can only be tested with a real (test) project. | local probe, 2026-12-22 |
| F8 | The emulator "does not support reCAPTCHA and APN flows" and does not reproduce production rate limiting or anti-abuse features. | firebase.google.com/docs/emulator-suite/connect_auth |
| F9 | App Check providers: Play Integrity (Android), DeviceCheck and App Attest (Apple), reCAPTCHA Enterprise (all three) and reCAPTCHA v3 or a custom provider (web). App Check for Firebase Authentication is a **Preview**. When enforced, requests without a valid attestation are rejected. | firebase.google.com/docs/app-check |
| F10 | "The Firebase Authentication service is run only from US data centers", so sign-in data is processed in the United States. No region choice is documented for it. | firebase.google.com/support/privacy |
| F11 | Identity Platform adds multi-factor authentication (incl. TOTP), blocking functions, multi-tenancy, OIDC/SAML and an SLA; it is a paid service with a no-cost daily allowance. | docs.cloud.google.com/identity-platform |

This document draws no legal conclusion from F10 or from anything else; that is for CIMHANS's
privacy advisers (D2, M09).

## Options

### Second factor

| Option | For | Against |
|---|---|---|
| **S1** SMS on every platform; on the web, an invisible reCAPTCHA on the two screens that send codes (set-up, sign-in), as a documented ADR-016 exception | Already built and tested against the emulator; same flow for staff and parents | Google's script runs on a mental-health clinic's sign-in screens (it learns who signs in, from where; F2); visual challenges can block some users (an audio challenge exists); SMS costs money (F3) and is the weaker factor (F4); delivery depends on carriers; untestable locally (F8) |
| **S2** Authenticator app (TOTP) as the staff factor everywhere; SMS only where CIMHANS accepts reCAPTCHA (or not at all on the web) | AUTH-04's preferred factor; no third-party script for TOTP; no SMS cost; stronger | Needs Identity Platform (F5, F11) and a test project (F7); Android/iOS support unverified (F6); a set-up screen with a QR code and the key as text (for screen readers) must be built; lost-phone recovery needs an audited admin reset |
| **S3** No second factor on the web | Nothing to load | Breaks AUTH-04 for staff, who need the web console; rejected |

Parents: their second factor is optional. Under S2 they could keep SMS on Android and iOS, and
on the web be offered it only if CIMHANS accepts S1's exception (the app can hide the option on
the web).

### App Check (AUTH-12)

| Option | For | Against |
|---|---|---|
| **A1** Play Integrity and App Attest/DeviceCheck on mobile; reCAPTCHA Enterprise on the web | Covers every client | reCAPTCHA Enterprise loads from Google on every web page load: a wider ADR-016 exception than S1; for Auth it is a Preview (F9) |
| **A2** App Check on mobile only, in monitoring mode first; web protected by the API's rate limits and Identity Platform's own limits | No third-party script on the web; enforcement only once metrics show the real apps pass | Web clients are not attested; enforcement for Auth stays off while the web app uses the same project |
| **A3** Custom web provider (own attestation) | No Google script | Building an attestation service is out of proportion for one clinic |

## Recommendation

1. **Staff: S2.** TOTP as the second factor on all platforms, after it is proven on a test
   project. SMS remains the fallback only where CIMHANS accepts reCAPTCHA (S1's exception, limited
   to the two code screens).
2. **Parents:** keep the optional SMS factor on Android and iOS; on the web only if CIMHANS
   accepts S1's exception, otherwise the app hides the option on the web.
3. **App Check: A2** until App Check for Authentication leaves Preview and the web question is
   answered; then decide on enforcement.
4. Until the decision: keep developing against the emulator (no change), and say in every
   report that SMS outside the emulator, TOTP and App Check are not verified.

## Approvals needed from CIMHANS

| # | Decision | Who |
|---|---|---|
| 1 | May Google reCAPTCHA load on the web app's second-factor screens (ADR-016 exception)? With which wording in the privacy notice? | Clinic management with privacy adviser |
| 2 | Upgrade to Identity Platform and the Blaze plan (SMS and TOTP); budget for SMS (financial commitment) | Clinic management (D3) |
| 3 | Staff factor policy: TOTP required, SMS fallback or not; who may reset a lost factor (proposal: super admin, with step-up and an audit entry) | Clinic management, security reviewer |
| 4 | Parents' optional factor on the web: yes (with reCAPTCHA) or mobile only | Clinic management |
| 5 | App Check: enforcement scope and timing | Security reviewer (M09) |
| 6 | Authentication data processed in the US (F10): acceptable or not | Privacy adviser (D2, D3) |

## Consequences

If accepted, the work (none started) is:

- TOTP: set-up screen (`TotpMultiFactorGenerator.generateSecret`, QR code plus the key as text),
  sign-in step, the project's `multiFactorConfig`, tests against a test project (not the
  emulator, F7); possibly one dependency for drawing QR codes (to be approved).
- Admin reset of a lost factor: endpoint with step-up, audit entry, tests.
- If (1) is accepted: an invisible reCAPTCHA verifier on the two screens; ADR-016 amended to name
  `www.google.com/recaptcha`; the browser check's allowed hosts widened for those screens only.
- App Check: `firebase_app_check` (new dependency, to be approved), providers per platform,
  monitoring first.
- `08-milestones.md` M02 notes and this ADR's status updated; `02-architecture.md` §12 row
  changed from Proposed.
