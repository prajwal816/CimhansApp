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
