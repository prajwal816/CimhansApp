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
  parentThree: id('0001', 9),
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

export const parents = { one: id('0004', 7), two: id('0004', 8), three: id('0004', 9) } as const;

/**
 * Child One: active, guardian Parent One verified, assigned to the speech therapist. Child Two:
 * prospective. Child Three and Child Four (seed 0003): active, guardian Parent Three verified;
 * Child Three assigned to the trainee therapist, Child Four to nobody yet.
 */
export const patients = {
  childOne: id('0005', 1),
  childTwo: id('0005', 2),
  childThree: id('0005', 3),
  childFour: id('0005', 4),
} as const;

export const guardianLinks = {
  childOneParentOne: id('0006', 1),
  childTwoParentTwo: id('0006', 2),
  childThreeParentThree: id('0006', 3),
  childFourParentThree: id('0006', 4),
} as const;
export const assignments = { childOneSpeech: id('0007', 1), childThreeTrainee: id('0007', 2) } as const;
/**
 * lastWeek: completed. nextWeek: confirmed, next Monday 10:00–10:45 clinic time (Child One).
 * Seed 0003: childThreeToday confirmed today 15:00–16:00; childThreeCancelled on Wednesday of this
 * week 11:00, cancelled; childOneRequest pending, the Monday after next 11:00–11:45.
 */
export const appointments = {
  lastWeek: id('0008', 1),
  nextWeek: id('0008', 2),
  childThreeToday: id('0008', 3),
  childThreeCancelled: id('0008', 4),
  childOneRequest: id('0008', 5),
} as const;
export const plans = { childOneSpeech: id('0009', 1) } as const;
export const goals = { parentVisible: id('000a', 1), internal: id('000a', 2) } as const;
/**
 * pictureNaming (Child One, speech therapist): occurrence 1 reviewed, 2 overdue, 3–7 assigned.
 * calmDown (Child Three, trainee therapist, seed 0003): from yesterday, occurrence 1 submitted
 * (waiting for review), 2 due today, 3–7 assigned.
 */
export const tasks = { pictureNaming: id('000b', 1), calmDown: id('000b', 2) } as const;
export const resources = { pictureCards: id('000c', 1) } as const;
export const notes = { signedSession: id('000d', 1) } as const;
export const conversations = { childOneHomePractice: id('000e', 1) } as const;
export const consentDocuments = {
  privacyNotice: id('000f', 1),
  terms: id('000f', 2),
  treatment: id('000f', 3),
} as const;
export const reports = { draft: id('0010', 1) } as const;
export const submissions = { first: id('0011', 1), childThreeFirst: id('0011', 2) } as const;
/** Seed 0003: administrative is raised by the front desk; clinical about Child One by the speech therapist. */
export const escalations = { administrative: id('0012', 1), clinical: id('0012', 2) } as const;
export const privacyRequests = { parentThreeAccess: id('0013', 1) } as const;
export const announcements = { staff: id('0014', 1) } as const;
