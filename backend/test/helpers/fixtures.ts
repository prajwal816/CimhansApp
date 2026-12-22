/**
 * Ids of the synthetic records created by database/seed/dev/0001_synthetic_demo.sql.
 * Pattern 00000000-TTTT-4000-8000-0000000000NN (TTTT = entity type).
 */
const id = (type: string, n: number) => `00000000-${type}-4000-8000-${n.toString(16).padStart(12, '0')}`;

export const users = {
  superAdmin: id('0001', 1),
  frontDesk: id('0001', 2),
  clinicAdmin: id('0001', 3),
  clinicalDirector: id('0001', 4),
  speechTherapist: id('0001', 5),
  traineeTherapist: id('0001', 6),
  parentOne: id('0001', 7),
  parentTwo: id('0001', 8),
} as const;

export const employees = {
  frontDesk: id('0002', 2),
  clinicalDirector: id('0002', 4),
  speechTherapist: id('0002', 5),
  traineeTherapist: id('0002', 6),
} as const;

export const therapists = {
  clinicalDirector: id('0003', 4),
  speech: id('0003', 5),
  trainee: id('0003', 6),
} as const;

export const parents = { one: id('0004', 7), two: id('0004', 8) } as const;

/** Child One: active, guardian Parent One verified, assigned to the speech therapist. Child Two: prospective. */
export const patients = { childOne: id('0005', 1), childTwo: id('0005', 2) } as const;

export const guardianLinks = { childOneParentOne: id('0006', 1), childTwoParentTwo: id('0006', 2) } as const;
export const assignments = { childOneSpeech: id('0007', 1) } as const;
/** lastWeek: completed. nextWeek: confirmed, next Monday 10:00–10:45 clinic time. */
export const appointments = { lastWeek: id('0008', 1), nextWeek: id('0008', 2) } as const;
export const plans = { childOneSpeech: id('0009', 1) } as const;
export const goals = { parentVisible: id('000a', 1), internal: id('000a', 2) } as const;
/** Daily task: occurrence 1 reviewed, 2 overdue, 3–7 assigned. */
export const tasks = { pictureNaming: id('000b', 1) } as const;
export const resources = { pictureCards: id('000c', 1) } as const;
export const notes = { signedSession: id('000d', 1) } as const;
export const conversations = { childOneHomePractice: id('000e', 1) } as const;
export const consentDocuments = {
  privacyNotice: id('000f', 1),
  terms: id('000f', 2),
  treatment: id('000f', 3),
} as const;
export const reports = { draft: id('0010', 1) } as const;
export const submissions = { first: id('0011', 1) } as const;
