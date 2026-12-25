/// Permission keys the app uses to decide what to show. They mirror
/// `backend/src/core/auth/permissions.ts` and `docs/05-permissions.md`; the server enforces
/// them regardless of what the app shows.
abstract final class Permissions {
  static const String guardiansVerify = 'guardians.verify';
  static const String parentsManage = 'parents.manage';
  static const String employeesManage = 'employees.manage';
  static const String assignmentsManage = 'assignments.manage';
  static const String servicesManage = 'services.manage';
  static const String announcementsManage = 'announcements.manage';
  static const String billingViewAll = 'billing.view_all';
  static const String analyticsView = 'analytics.view';
  static const String auditView = 'audit.view';

  // Clinic management (M04).
  static const String patientsViewAdmin = 'patients.view_admin';
  static const String patientsManage = 'patients.manage';
  static const String invitationsManage = 'invitations.manage';
  static const String settingsManage = 'settings.manage';
  static const String rolesView = 'roles.view';
  static const String rolesManage = 'roles.manage';
  static const String usersManageSecurity = 'users.manage_security';
  static const String clinicalAccessApprove = 'clinical_access.approve';
  static const String rolesGrantClinical = 'roles.grant_clinical';
  static const String profileManageOwn = 'profile.manage_own';

  /// Privacy requests about one's own data, in Settings (AUTH-13): parents, therapists and
  /// every admin role.
  static const String privacySubmitOwn = 'privacy.submit_own';

  /// Every permission that unlocks a section of the admin shell. Used for previews and tests;
  /// a real user's permissions always come from the server.
  static const Set<String> adminSections = <String>{
    guardiansVerify,
    parentsManage,
    employeesManage,
    assignmentsManage,
    servicesManage,
    announcementsManage,
    billingViewAll,
    analyticsView,
    auditView,
  };
}
