import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_api.dart';

// Synthetic API bodies for the clinic management screens (M04, docs/04-api-spec.md § M04).
// Fictional people only: "Sample …" names, @example.com addresses and 555-01xx numbers.

const String v1 = '/api/v1';

/// Lets requests that start after another one answered finish too. The API client starts each
/// request a few event-loop turns later, which `pumpAndSettle` alone does not wait for once no
/// frame is scheduled.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

// Ids. Children reuse the M03 ones (sampleChildOneId…).
const String speechTherapistProfileId = '00000000-0000-4000-8000-000000000101';
const String occupationalTherapistProfileId =
    '00000000-0000-4000-8000-000000000102';
const String directorProfileId = '00000000-0000-4000-8000-000000000103';
const String speechEmployeeId = '00000000-0000-4000-8000-000000000201';
const String occupationalEmployeeId = '00000000-0000-4000-8000-000000000202';
const String directorEmployeeId = '00000000-0000-4000-8000-000000000203';
const String frontDeskEmployeeId = '00000000-0000-4000-8000-000000000204';
const String speechUserId = '00000000-0000-4000-8000-000000000301';
const String occupationalUserId = '00000000-0000-4000-8000-000000000302';
const String directorUserId = '00000000-0000-4000-8000-000000000303';
const String parentUserId = '00000000-0000-4000-8000-000000000304';
const String otherParentUserId = '00000000-0000-4000-8000-000000000305';
const String pendingLinkId = '00000000-0000-4000-8000-000000000401';
const String verifiedLinkId = '00000000-0000-4000-8000-000000000402';
const String assignmentId = '00000000-0000-4000-8000-000000000501';
const String speechServiceId = '00000000-0000-4000-8000-000000000601';
const String unconfiguredServiceId = '00000000-0000-4000-8000-000000000602';
const String branchId = '00000000-0000-4000-8000-000000000701';
const String holidayId = '00000000-0000-4000-8000-000000000702';
const String profileChangeId = '00000000-0000-4000-8000-000000000801';
const String invitationId = '00000000-0000-4000-8000-000000000802';
const String auditEntryId = '1001';

// Sessions, with the permissions of the roles in docs/05-permissions.md.

const SignedIn parentSession = SignedIn(
  accountType: AccountType.parent,
  permissions: <String>{
    'profile.manage_own',
    'directory.view',
    'children.register',
    'children.view_own',
    'privacy.submit_own',
  },
  fullName: 'Sample Parent',
);

const SignedIn therapistSession = SignedIn(
  accountType: AccountType.therapist,
  permissions: <String>{
    'profile.manage_own',
    'patients.view_assigned',
    'privacy.submit_own',
  },
  fullName: 'Sample Speech Therapist',
  idleLockMinutes: 30,
);

const SignedIn directorSession = SignedIn(
  accountType: AccountType.therapist,
  permissions: <String>{
    'profile.manage_own',
    'patients.view_assigned',
    'clinical_access.approve',
    'roles.grant_clinical',
    'privacy.submit_own',
  },
  fullName: 'Sample Clinical Director',
  idleLockMinutes: 30,
);

const SignedIn frontDeskSession = SignedIn(
  accountType: AccountType.admin,
  permissions: <String>{
    'patients.view_admin',
    'patients.manage',
    'guardians.verify',
    'privacy.submit_own',
  },
  fullName: 'Sample Front Desk',
  idleLockMinutes: 30,
);

const SignedIn clinicAdminSession = SignedIn(
  accountType: AccountType.admin,
  permissions: <String>{
    'patients.view_admin',
    'patients.manage',
    'guardians.verify',
    'parents.manage',
    'employees.manage',
    'invitations.manage',
    'assignments.manage',
    'services.manage',
    'settings.manage',
    'roles.view',
    'privacy.submit_own',
  },
  fullName: 'Sample Clinic Admin',
  idleLockMinutes: 30,
);

const SignedIn superAdminSession = SignedIn(
  accountType: AccountType.admin,
  permissions: <String>{
    'invitations.manage',
    'settings.manage',
    'roles.view',
    'roles.manage',
    'audit.view',
    'users.manage_security',
    'privacy.submit_own',
  },
  fullName: 'Sample Super Admin',
  idleLockMinutes: 30,
);

/// A billing officer: sees the patient list but changes nothing in it.
const SignedIn billingSession = SignedIn(
  accountType: AccountType.admin,
  permissions: <String>{'patients.view_admin', 'privacy.submit_own'},
  fullName: 'Sample Billing Officer',
  idleLockMinutes: 30,
);

Map<String, Object?> serviceRef([
  String code = 'speech_therapy',
  String name = 'Sample speech therapy',
]) => <String, Object?>{'code': code, 'name': name};

const Map<String, Object?> allFlags = <String, Object?>{
  'canBook': true,
  'canViewClinicalReports': true,
  'canMessage': true,
  'canManageBilling': true,
};

// Parent (PAR-03, PAR-04, PAR-07, PAR-13).

Map<String, Object?> childItem(
  String id,
  String name, {
  String linkStatus = 'verified',
  String relationship = 'mother',
}) => <String, Object?>{
  'patientId': id,
  'displayName': name,
  'linkStatus': linkStatus,
  'relationship': relationship,
  'requestedAt': '2026-12-20T05:00:00.000Z',
  // The API tells a parent nothing about a child before the link is verified.
  'patientStatus': linkStatus == 'verified' ? 'active' : null,
  'patientNumber': linkStatus == 'verified' ? 'CIM-SAMPLE-0001' : null,
};

/// One verified child, one waiting for the clinic, one refused.
Map<String, Object?> childListBody({List<Map<String, Object?>>? items}) =>
    <String, Object?>{
      'items':
          items ??
          <Map<String, Object?>>[
            childItem(sampleChildOneId, 'Sample Child One'),
            childItem(
              sampleChildThreeId,
              'Sample Child Three',
              linkStatus: 'pending',
            ),
            childItem(
              sampleChildTwoId,
              'Sample Child Two',
              linkStatus: 'rejected',
              relationship: 'caregiver',
            ),
          ],
    };

Map<String, Object?> careTeamMember({
  String name = 'Sample Speech Therapist',
  String? directoryId = speechEmployeeId,
}) => <String, Object?>{
  'name': name,
  'designation': 'Speech therapist',
  'role': 'primary',
  'service': serviceRef(),
  'directoryId': directoryId,
};

Map<String, Object?> childProfileBody({
  String id = sampleChildOneId,
  String name = 'Sample Child One',
  Map<String, Object?> permissions = allFlags,
}) => <String, Object?>{
  'patientId': id,
  'displayName': name,
  'firstName': name.split(' ').first,
  'lastName': 'Child One',
  'preferredName': null,
  'dateOfBirth': '2019-04-12',
  'preferredLanguage': 'te',
  'patientNumber': 'CIM-SAMPLE-0001',
  'status': 'active',
  'branchName': 'Sample branch',
  'relationship': 'mother',
  'isPrimary': true,
  'permissions': permissions,
  'services': <Object?>[serviceRef()],
  'careTeam': <Object?>[careTeamMember()],
  'otherGuardians': <Object?>[
    <String, Object?>{
      'name': 'Sample Other Guardian',
      'relationship': 'father',
    },
  ],
};

Map<String, Object?> careTeamBody({bool empty = false}) => <String, Object?>{
  'items': empty ? <Object?>[] : <Object?>[careTeamMember()],
};

Map<String, Object?> directoryEmployee({
  String id = speechEmployeeId,
  String name = 'Sample Speech Therapist',
}) => <String, Object?>{
  'id': id,
  'displayName': name,
  'designation': 'Speech therapist',
  'category': 'speech_language_pathologist',
  'isClinical': true,
  'bio': 'Synthetic biography text.',
  'experienceYears': 6,
  'languages': <String>['en', 'te'],
  'specializations': <String>['Sample speech delay'],
  'consultationModes': <String>['in_person'],
  'services': <Object?>[serviceRef()],
  'credentials': <Object?>[
    <String, Object?>{
      'title': 'Sample degree in speech therapy',
      'issuingBody': 'Sample University',
    },
  ],
};

Map<String, Object?> directoryPage({bool empty = false}) => <String, Object?>{
  'items': empty ? <Object?>[] : <Object?>[directoryEmployee()],
  'nextCursor': null,
};

Map<String, Object?> directoryFiltersBody() => <String, Object?>{
  'specializations': <String>['Sample speech delay'],
  'services': <Object?>[serviceRef()],
  'languages': <String>['en', 'te'],
};

// Therapist (THR-02, THR-03, THR-12, M04-C).

Map<String, Object?> therapistPatient({
  String id = sampleChildOneId,
  String name = 'Sample Child One',
}) => <String, Object?>{
  'patientId': id,
  'displayName': name,
  'dateOfBirth': '2019-04-12',
  'patientNumber': 'CIM-SAMPLE-0001',
  'status': 'active',
  'services': <Object?>[serviceRef()],
  'roles': <String>['primary'],
  'assignedSince': '2026-12-01',
};

Map<String, Object?> therapistPatientPage({
  String clinicalAccess = 'approved',
  List<Map<String, Object?>>? items,
}) => <String, Object?>{
  'clinicalAccess': clinicalAccess,
  'items':
      items ??
      (clinicalAccess == 'approved'
          ? <Map<String, Object?>>[therapistPatient()]
          : <Map<String, Object?>>[]),
  'nextCursor': null,
};

Map<String, Object?> guardianContact({
  required String name,
  required bool canMessage,
  bool isPrimary = false,
}) => <String, Object?>{
  'name': name,
  'relationship': isPrimary ? 'mother' : 'father',
  'isPrimary': isPrimary,
  'canMessage': canMessage,
  // The API sends contact details only for guardians the care team may contact.
  'email': canMessage ? 'sample.parent@example.com' : null,
  'phoneE164': canMessage ? '+15555550123' : null,
};

Map<String, Object?> therapistOverviewBody() => <String, Object?>{
  'patientId': sampleChildOneId,
  'displayName': 'Sample Child One',
  'firstName': 'Sample',
  'lastName': 'Child One',
  'preferredName': null,
  'dateOfBirth': '2019-04-12',
  'preferredLanguage': 'en',
  'patientNumber': 'CIM-SAMPLE-0001',
  'status': 'active',
  'branchName': 'Sample branch',
  'myServices': <Object?>[serviceRef()],
  'careTeam': <Object?>[
    <String, Object?>{
      'therapistName': 'Sample Speech Therapist',
      'designation': 'Speech therapist',
      'role': 'primary',
      'service': serviceRef(),
      'startsOn': '2026-12-01',
      'isMe': true,
    },
    <String, Object?>{
      'therapistName': 'Sample Occupational Therapist',
      'designation': 'Occupational therapist',
      'role': 'secondary',
      'service': serviceRef(
        'occupational_therapy',
        'Sample occupational therapy',
      ),
      'startsOn': '2026-12-05',
      'isMe': false,
    },
  ],
  'guardians': <Object?>[
    guardianContact(name: 'Sample Parent', canMessage: true, isPrimary: true),
    guardianContact(name: 'Sample Other Guardian', canMessage: false),
  ],
};

Map<String, Object?> clinicalAccessEntry({
  required String profileId,
  required String name,
  String state = 'approved',
  bool isSelf = false,
  List<String> roles = const <String>['therapist'],
  String? userId = speechUserId,
  int activeAssignments = 2,
}) => <String, Object?>{
  'therapistProfileId': profileId,
  'employeeId': speechEmployeeId,
  'fullName': name,
  'designation': 'Therapist',
  'employmentStatus': 'active',
  'account': userId == null
      ? null
      : <String, Object?>{'userId': userId, 'status': 'active', 'roles': roles},
  'state': state,
  'approvalMethod': state == 'approved' ? 'clinical_director' : null,
  'approvedAt': state == 'approved' ? '2026-12-01T05:00:00.000Z' : null,
  'approvedBy': state == 'approved' ? 'Sample Clinical Director' : null,
  'revokedAt': state == 'revoked' ? '2026-12-10T05:00:00.000Z' : null,
  'activeAssignments': state == 'approved' ? activeAssignments : 0,
  'isSelf': isSelf,
};

/// The director themself, an approved therapist and one waiting for access.
Map<String, Object?> clinicalAccessPage() => <String, Object?>{
  'items': <Object?>[
    clinicalAccessEntry(
      profileId: directorProfileId,
      name: 'Sample Clinical Director',
      isSelf: true,
      userId: directorUserId,
      roles: <String>['clinical_director', 'therapist'],
    ),
    clinicalAccessEntry(
      profileId: speechTherapistProfileId,
      name: 'Sample Speech Therapist',
    ),
    clinicalAccessEntry(
      profileId: occupationalTherapistProfileId,
      name: 'Sample Occupational Therapist',
      state: 'pending',
      userId: occupationalUserId,
    ),
  ],
  'nextCursor': null,
};

Map<String, Object?> profileValues({
  String? bio = 'Synthetic biography text.',
  int? experienceYears = 6,
  List<String> languages = const <String>['en', 'te'],
  List<String> specializations = const <String>['Sample speech delay'],
}) => <String, Object?>{
  'bio': bio,
  'experienceYears': experienceYears,
  'languages': languages,
  'specializations': specializations,
};

Map<String, Object?> ownProfileBody({
  bool published = true,
  Map<String, Object?>? pendingChange,
  Map<String, Object?>? lastDecision,
}) => <String, Object?>{
  'employeeProfileId': speechEmployeeId,
  'fullName': 'Sample Speech Therapist',
  'designation': 'Speech therapist',
  'category': 'speech_language_pathologist',
  'directoryPublished': published,
  'current': profileValues(),
  'pendingChange': pendingChange,
  'lastDecision': lastDecision,
};

// Admin: patients, guardians and parents (ADM-03, M04-B).

Map<String, Object?> linkedParent({
  String userId = parentUserId,
  String name = 'Sample Parent',
  String status = 'active',
}) => <String, Object?>{
  'userId': userId,
  'fullName': name,
  'email': 'sample.parent@example.com',
  'phoneE164': '+15555550123',
  'accountStatus': status,
};

Map<String, Object?> linkedPatient({String status = 'prospective'}) =>
    <String, Object?>{
      'id': sampleChildThreeId,
      'displayName': 'Sample Child Three',
      'dateOfBirth': '2020-08-30',
      'isMinor': true,
      'patientNumber': null,
      'status': status,
    };

Map<String, Object?> adminPatientSummary({
  String id = sampleChildOneId,
  String name = 'Sample Child One',
  String status = 'active',
  String? number = 'CIM-SAMPLE-0001',
}) => <String, Object?>{
  'id': id,
  'patientNumber': number,
  'displayName': name,
  'firstName': name.split(' ').first,
  'lastName': null,
  'preferredName': null,
  'dateOfBirth': '2019-04-12',
  'isMinor': true,
  'status': status,
  'branchCode': 'sample',
  'guardians': <String, Object?>{'verified': 1, 'pending': 0},
  'activeAssignments': status == 'active' ? 1 : 0,
  'createdAt': '2026-12-01T05:00:00.000Z',
};

Map<String, Object?> adminPatientPage({bool empty = false}) =>
    <String, Object?>{
      'items': empty
          ? <Object?>[]
          : <Object?>[
              adminPatientSummary(),
              adminPatientSummary(
                id: sampleChildThreeId,
                name: 'Sample Child Three',
                status: 'prospective',
                number: null,
              ),
            ],
      'nextCursor': null,
    };

Map<String, Object?> adminPatientBody({
  String id = sampleChildThreeId,
  String status = 'prospective',
  bool withLink = true,
  bool withAssignment = false,
  int version = 3,
}) => <String, Object?>{
  ...adminPatientSummary(
    id: id,
    name: 'Sample Child Three',
    status: status,
    number: status == 'prospective' ? null : 'CIM-SAMPLE-0003',
  ),
  'version': version,
  'preferredLanguage': 'en',
  'branchName': 'Sample branch',
  'registeredBy': <String, Object?>{
    'userId': parentUserId,
    'name': 'Sample Parent',
  },
  'activatedAt': status == 'prospective' ? null : '2026-12-02T05:00:00.000Z',
  'activatedBy': status == 'prospective'
      ? null
      : <String, Object?>{'userId': parentUserId, 'name': 'Sample Front Desk'},
  'guardianLinks': withLink
      ? <Object?>[
          <String, Object?>{
            'id': pendingLinkId,
            'status': 'pending',
            'relationship': 'mother',
            'isPrimary': true,
            'permissions': allFlags,
            'parent': linkedParent(),
            'createdAt': '2026-12-20T05:00:00.000Z',
          },
        ]
      : <Object?>[],
  'assignments': withAssignment
      ? <Object?>[
          <String, Object?>{
            'id': assignmentId,
            'therapistName': 'Sample Speech Therapist',
            'service': serviceRef(),
            'role': 'primary',
            'startsOn': '2026-12-01',
          },
        ]
      : <Object?>[],
};

Map<String, Object?> guardianLinkBody({
  String id = pendingLinkId,
  String status = 'pending',
  int version = 1,
  Map<String, Object?> permissions = allFlags,
  String? relationshipNote,
}) => <String, Object?>{
  'id': id,
  'version': version,
  'status': status,
  'relationship': 'mother',
  'relationshipNote': relationshipNote,
  'isPrimary': true,
  'permissions': permissions,
  'validFrom': '2026-12-20',
  'validUntil': null,
  'requestedByParent': true,
  'createdAt': '2026-12-20T05:00:00.000Z',
  'patient': linkedPatient(),
  'parent': linkedParent(),
  'verification': status == 'verified'
      ? <String, Object?>{
          'method': 'in_person_documents',
          'note': 'Synthetic: documents seen at the desk.',
          'verifiedAt': '2026-12-21T05:00:00.000Z',
          'verifiedBy': 'Sample Front Desk',
        }
      : null,
  'rejectedReason': null,
  'revocation': null,
};

Map<String, Object?> guardianLinkDetail({
  String id = pendingLinkId,
  String status = 'pending',
  int version = 1,
  String? relationshipNote,
}) => <String, Object?>{
  ...guardianLinkBody(
    id: id,
    status: status,
    version: version,
    relationshipNote: relationshipNote,
  ),
  'history': <Object?>[
    <String, Object?>{
      'action': 'child.register',
      'occurredAt': '2026-12-20T05:00:00.000Z',
      'actorName': 'Sample Parent',
    },
    if (status == 'verified')
      <String, Object?>{
        'action': 'guardian_link.verify',
        'occurredAt': '2026-12-21T05:00:00.000Z',
        'actorName': 'Sample Front Desk',
      },
  ],
};

Map<String, Object?> guardianLinkPage({bool empty = false}) =>
    <String, Object?>{
      'items': empty ? <Object?>[] : <Object?>[guardianLinkBody()],
      'nextCursor': null,
    };

Map<String, Object?> parentSummary({String status = 'active'}) =>
    <String, Object?>{
      'userId': parentUserId,
      'fullName': 'Sample Parent',
      'email': 'sample.parent@example.com',
      'phoneE164': '+15555550123',
      'status': status,
      'links': <String, Object?>{'verified': 1, 'pending': 1},
      'createdAt': '2026-12-01T05:00:00.000Z',
    };

Map<String, Object?> parentAccountBody({
  String status = 'active',
}) => <String, Object?>{
  ...parentSummary(status: status),
  'preferredLanguage': 'en',
  'emailVerified': true,
  'deactivatedAt': status == 'deactivated' ? '2026-12-22T05:00:00.000Z' : null,
  'guardianLinks': <Object?>[
    <String, Object?>{
      'id': verifiedLinkId,
      'status': 'verified',
      'relationship': 'mother',
      'isPrimary': true,
      'permissions': allFlags,
      'patient': linkedPatient(status: 'active'),
    },
  ],
};

// Admin: employees, profile changes and invitations (M04-A).

Map<String, Object?> employeeSummary({
  String id = speechEmployeeId,
  String name = 'Sample Speech Therapist',
  bool isClinical = true,
  bool withAccount = true,
  String employmentStatus = 'active',
  bool published = true,
  bool pendingChange = false,
}) => <String, Object?>{
  'id': id,
  'employeeCode': 'EMP-SAMPLE-01',
  'fullName': name,
  'designation': isClinical ? 'Speech therapist' : 'Front desk',
  'category': isClinical ? 'speech_language_pathologist' : 'administration',
  'isClinical': isClinical,
  'employmentStatus': employmentStatus,
  'account': withAccount
      ? <String, Object?>{
          'userId': speechUserId,
          'accountType': isClinical ? 'therapist' : 'admin',
          'status': 'active',
          'roles': <String>[isClinical ? 'therapist' : 'front_desk'],
        }
      : null,
  'invitation': null,
  'credentials': <String, Object?>{
    'verified': 1,
    'unverified': 1,
    'rejected': 0,
    'expired': 0,
  },
  'directoryPublished': published,
  // Non-clinical staff have no therapist profile and so no clinical access state.
  'clinicalAccess': isClinical ? 'approved' : null,
  'services': isClinical ? <Object?>[serviceRef()] : <Object?>[],
  'pendingProfileChange': pendingChange,
};

Map<String, Object?> employeePage() => <String, Object?>{
  'items': <Object?>[
    employeeSummary(pendingChange: true),
    employeeSummary(
      id: frontDeskEmployeeId,
      name: 'Sample Front Desk',
      isClinical: false,
      published: false,
    ),
  ],
  'nextCursor': null,
};

Map<String, Object?> employeeBody({
  String id = speechEmployeeId,
  bool isClinical = true,
  bool withAccount = true,
  List<String> roles = const <String>['therapist'],
  List<Map<String, Object?>> invitations = const <Map<String, Object?>>[],
}) {
  final summary = employeeSummary(
    id: id,
    name: isClinical ? 'Sample Speech Therapist' : 'Sample Front Desk',
    isClinical: isClinical,
    withAccount: withAccount,
  );
  return <String, Object?>{
    ...summary,
    if (withAccount)
      'account': <String, Object?>{
        'userId': speechUserId,
        'accountType': isClinical ? 'therapist' : 'admin',
        'status': 'active',
        'roles': roles,
      },
    'version': 2,
    'branchCode': 'sample',
    'workEmail': 'sample.therapist@example.com',
    'workPhoneE164': '+15555550142',
    'joinedOn': '2026-01-05',
    'leftOn': null,
    'bio': 'Synthetic biography text.',
    'experienceYears': 6,
    'languages': <String>['en', 'te'],
    'directoryApprovedAt': '2026-12-01T05:00:00.000Z',
    'therapist': isClinical
        ? <String, Object?>{
            'therapistProfileId': speechTherapistProfileId,
            'specializations': <String>['Sample speech delay'],
            'consultationModes': <String>['in_person'],
            'clinicalAccess': 'approved',
            'clinicalAccessApprovedAt': '2026-12-01T05:00:00.000Z',
            'requiresSupervision': false,
            'isSupervisor': false,
          }
        : null,
    'credentialList': <Object?>[
      <String, Object?>{
        'id': '00000000-0000-4000-8000-000000000901',
        'type': 'degree',
        'title': 'Sample degree in speech therapy',
        'issuingBody': 'Sample University',
        'credentialNumber': null,
        'validUntil': null,
        'status': 'unverified',
        'verifiedAt': null,
        'verifiedByName': null,
        'showInDirectory': false,
      },
    ],
    'serviceList': isClinical
        ? <Object?>[
            <String, Object?>{
              'code': 'speech_therapy',
              'name': 'Sample speech therapy',
              'isClinical': true,
            },
          ]
        : <Object?>[],
    'invitations': invitations,
    'profileChange': null,
  };
}

Map<String, Object?> openInvitation() => <String, Object?>{
  'id': invitationId,
  'status': 'open',
  'roleKey': 'therapist',
  'expiresAt': '2026-12-26T05:00:00.000Z',
  'createdAt': '2026-12-23T05:00:00.000Z',
};

Map<String, Object?> createdInvitationBody() => <String, Object?>{
  'invitation': <String, Object?>{
    'id': invitationId,
    'email': 'sample.therapist@example.com',
    'accountType': 'therapist',
    'roleKey': 'therapist',
    'employeeProfileId': speechEmployeeId,
    'employeeName': 'Sample Speech Therapist',
    'status': 'open',
    'expiresAt': '2026-12-26T05:00:00.000Z',
    'invitedBy': directorUserId,
    'createdAt': '2026-12-23T05:00:00.000Z',
    'acceptedAt': null,
    'revokedAt': null,
  },
  'token': 'synthetic-invitation-token',
};

Map<String, Object?> profileChangeBody({String status = 'pending'}) =>
    <String, Object?>{
      'id': profileChangeId,
      'employeeProfileId': speechEmployeeId,
      'employeeName': 'Sample Speech Therapist',
      'status': status,
      'proposed': profileValues(experienceYears: 7),
      'current': profileValues(),
      'submittedAt': '2026-12-22T05:00:00.000Z',
      'reviewedAt': null,
      'reviewNote': null,
    };

Map<String, Object?> profileChangePage({bool empty = false}) =>
    <String, Object?>{
      'items': empty ? <Object?>[] : <Object?>[profileChangeBody()],
      'nextCursor': null,
    };

// Admin: allocation (M04-C).

Map<String, Object?> assignmentBody({String status = 'active'}) =>
    <String, Object?>{
      'id': assignmentId,
      'status': status,
      'role': 'primary',
      'startsOn': '2026-12-01',
      'endsOn': status == 'ended' ? '2026-12-22' : null,
      'endReason': status == 'ended' ? 'Synthetic: therapy goals met.' : null,
      'patient': <String, Object?>{
        'id': sampleChildOneId,
        'displayName': 'Sample Child One',
        'patientNumber': 'CIM-SAMPLE-0001',
        'status': 'active',
      },
      'therapist': <String, Object?>{
        'therapistProfileId': speechTherapistProfileId,
        'name': 'Sample Speech Therapist',
        'designation': 'Speech therapist',
      },
      'service': serviceRef(),
      'assignedBy': 'Sample Clinic Admin',
      'assignedAt': '2026-12-01T05:00:00.000Z',
      'endedBy': status == 'ended' ? 'Sample Clinic Admin' : null,
    };

Map<String, Object?> assignmentPage({bool empty = false}) => <String, Object?>{
  'items': empty ? <Object?>[] : <Object?>[assignmentBody()],
  'nextCursor': null,
};

Map<String, Object?> allocatableTherapist({
  String profileId = occupationalTherapistProfileId,
  String name = 'Sample Second Speech Therapist',
}) => <String, Object?>{
  'therapistProfileId': profileId,
  'employeeId': occupationalEmployeeId,
  'fullName': name,
  'designation': 'Speech therapist',
  'employmentStatus': 'active',
  'acceptsNewPatients': true,
  'services': <Object?>[serviceRef()],
  'activeAssignments': 1,
};

Map<String, Object?> allocatableTherapistPage() => <String, Object?>{
  'items': <Object?>[
    allocatableTherapist(
      profileId: speechTherapistProfileId,
      name: 'Sample Speech Therapist',
    ),
    allocatableTherapist(),
  ],
  'nextCursor': null,
};

// Admin: services and clinic settings (M04-D). No real fees, durations or availability.

Map<String, Object?> adminServiceBody({
  String id = speechServiceId,
  String code = 'speech_therapy',
  String name = 'Sample speech therapy',
  bool configured = true,
  bool isClinical = true,
  int version = 4,
}) => <String, Object?>{
  'id': id,
  'version': version,
  'code': code,
  'division': 'child_development_centre',
  'name': name,
  'description': null,
  'isClinical': isClinical,
  'isActive': configured,
  'consultationModes': <String>['in_person'],
  // Synthetic values: CIMHANS has not confirmed any fee or duration (decision D5).
  'defaultDurationMinutes': configured ? 45 : null,
  'feePaise': configured ? 123456 : null,
  'bookableByParent': false,
  'bookableForProspective': false,
  'sortOrder': 10,
  'offeredBy': configured ? 2 : 0,
  'activeAssignments': configured ? 1 : 0,
  'readyForParentBooking': false,
};

Map<String, Object?> adminServiceList({bool empty = false}) =>
    <String, Object?>{
      'items': empty
          ? <Object?>[]
          : <Object?>[
              adminServiceBody(),
              adminServiceBody(
                id: unconfiguredServiceId,
                code: 'sample_assessment',
                name: 'Sample assessment',
                configured: false,
              ),
            ],
    };

Map<String, Object?> clinicSettingsBody({bool confirmed = false}) =>
    <String, Object?>{
      'name': 'Sample Clinic',
      'website': 'https://clinic.example.com/',
      'consultationModes': <String>['in_person', 'online'],
      'languages': <String>['en', 'te', 'hi'],
      'detailsConfirmed': confirmed,
      'supportDetailsConfirmed': confirmed,
      'branches': <Object?>[
        <String, Object?>{
          'id': branchId,
          'version': 2,
          'code': 'sample',
          'name': 'Sample branch',
          'addressLine1': 'Sample Street 1',
          'addressLine2': null,
          'city': 'Sample City',
          'state': 'Sample State',
          'postalCode': null,
          'countryCode': 'IN',
          'timezone': 'Asia/Kolkata',
          'phoneE164': '+15555550100',
          'email': 'clinic@example.com',
          'isActive': true,
          'hours': <Object?>[
            <String, Object?>{
              'weekday': 1,
              'opensAt': '09:00',
              'closesAt': '18:00',
            },
          ],
        },
      ],
    };

Map<String, Object?> holidayList({bool empty = false}) => <String, Object?>{
  'items': empty
      ? <Object?>[]
      : <Object?>[
          <String, Object?>{
            'id': holidayId,
            'date': '2027-01-26',
            'name': 'Sample holiday',
            'branchCode': null,
          },
        ],
};

Map<String, Object?> roleListBody() => <String, Object?>{
  'items': <Object?>[
    <String, Object?>{
      'key': 'front_desk',
      'name': 'Front desk',
      'description': 'Synthetic description of the front desk role.',
      'accountType': 'admin',
      'grantRequiresClinicalDirector': false,
      'permissions': <String>['patients.view_admin', 'guardians.verify'],
      'holderCount': 1,
      'holders': <Object?>[
        <String, Object?>{
          'userId': speechUserId,
          'fullName': 'Sample Front Desk',
          'status': 'active',
          'grantedAt': '2026-12-01T05:00:00.000Z',
          'grantedBy': null,
        },
      ],
    },
    <String, Object?>{
      'key': 'clinical_director',
      'name': 'Clinical director',
      'description': 'Synthetic description of the clinical director role.',
      'accountType': 'therapist',
      'grantRequiresClinicalDirector': true,
      'permissions': <String>['clinical_access.approve'],
      'holderCount': 1,
      'holders': <Object?>[
        <String, Object?>{
          'userId': directorUserId,
          'fullName': 'Sample Clinical Director',
          'status': 'active',
          'grantedAt': '2026-12-01T05:00:00.000Z',
          'grantedBy': null,
        },
      ],
    },
  ],
};

// Admin: audit log (M04-E).

Map<String, Object?> auditEntry({
  String action = 'guardian_link.verify',
  String? category = 'patients',
  String outcome = 'success',
}) => <String, Object?>{
  'id': auditEntryId,
  'occurredAt': '2026-12-21T05:00:00.000Z',
  'actor': <String, Object?>{
    'userId': parentUserId,
    'accountType': 'admin',
    'name': 'Sample Front Desk',
  },
  'action': action,
  'category': category,
  'outcome': outcome,
  'entityType': 'guardian_link',
  'entityId': pendingLinkId,
  'patientId': sampleChildThreeId,
  'requestId': 'synthetic-request-id',
  'ipAddress': null,
  'details': <Object?>[
    <String, Object?>{'key': 'method', 'value': 'in_person_documents'},
  ],
};

Map<String, Object?> auditPage({List<Map<String, Object?>>? items}) =>
    <String, Object?>{
      'items': items ?? <Map<String, Object?>>[auditEntry()],
      'nextCursor': null,
    };
