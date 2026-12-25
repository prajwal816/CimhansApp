import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Every navigation destination of the three shells (`docs/06-ui-spec.md` §5).
enum NavItem {
  home(Icons.home_outlined, Icons.home),
  activities(Icons.assignment_outlined, Icons.assignment),
  appointments(Icons.event_outlined, Icons.event),
  messages(Icons.chat_bubble_outline, Icons.chat_bubble),
  careTeam(Icons.groups_outlined, Icons.groups),
  directory(Icons.contacts_outlined, Icons.contacts),
  progress(Icons.timeline_outlined, Icons.timeline),
  bills(Icons.receipt_long_outlined, Icons.receipt_long),
  support(Icons.support_outlined, Icons.support),
  settings(Icons.settings_outlined, Icons.settings),
  today(Icons.today_outlined, Icons.today),
  patients(Icons.people_outline, Icons.people),
  review(Icons.rate_review_outlined, Icons.rate_review),
  reports(Icons.description_outlined, Icons.description),
  availability(Icons.event_available_outlined, Icons.event_available),
  resources(Icons.library_books_outlined, Icons.library_books),
  overview(Icons.dashboard_outlined, Icons.dashboard),
  queues(Icons.inbox_outlined, Icons.inbox),
  guardians(Icons.verified_user_outlined, Icons.verified_user),
  parents(Icons.family_restroom_outlined, Icons.family_restroom),
  employees(Icons.badge_outlined, Icons.badge),
  allocation(Icons.assignment_ind_outlined, Icons.assignment_ind),
  services(Icons.list_alt_outlined, Icons.list_alt),
  announcements(Icons.campaign_outlined, Icons.campaign),
  billing(Icons.request_quote_outlined, Icons.request_quote),
  analytics(Icons.bar_chart_outlined, Icons.bar_chart),
  auditLog(Icons.history_outlined, Icons.history),
  clinicalAccess(Icons.verified_outlined, Icons.verified),
  more(Icons.menu, Icons.menu_open);

  const NavItem(this.icon, this.selectedIcon);

  final IconData icon;
  final IconData selectedIcon;

  String label(AppLocalizations l10n) => switch (this) {
    NavItem.home => l10n.navHome,
    NavItem.activities => l10n.navActivities,
    NavItem.appointments => l10n.navAppointments,
    NavItem.messages => l10n.navMessages,
    NavItem.careTeam => l10n.navCareTeam,
    NavItem.directory => l10n.navDirectory,
    NavItem.progress => l10n.navProgress,
    NavItem.bills => l10n.navBills,
    NavItem.support => l10n.navSupport,
    NavItem.settings => l10n.navSettings,
    NavItem.today => l10n.navToday,
    NavItem.patients => l10n.navPatients,
    NavItem.review => l10n.navReview,
    NavItem.reports => l10n.navReports,
    NavItem.availability => l10n.navAvailability,
    NavItem.resources => l10n.navResources,
    NavItem.overview => l10n.navOverview,
    NavItem.queues => l10n.navQueues,
    NavItem.guardians => l10n.navGuardians,
    NavItem.parents => l10n.navParents,
    NavItem.employees => l10n.navEmployees,
    NavItem.allocation => l10n.navAllocation,
    NavItem.services => l10n.navServices,
    NavItem.announcements => l10n.navAnnouncements,
    NavItem.billing => l10n.navBilling,
    NavItem.analytics => l10n.navAnalytics,
    NavItem.auditLog => l10n.navAuditLog,
    NavItem.clinicalAccess => l10n.navClinicalAccess,
    NavItem.more => l10n.navMore,
  };
}

/// A destination in a shell: its full path, what it shows, and the permission needed to see it
/// (null: everyone with this account type).
@immutable
final class ShellDestination {
  const ShellDestination(this.path, this.item, {this.permission});

  final String path;
  final NavItem item;
  final String? permission;

  /// The last path segment, used for nested routes.
  String get segment => path.substring(path.lastIndexOf('/') + 1);

  bool visibleWith(Set<String> permissions) =>
      permission == null || permissions.contains(permission);

  bool visibleTo(Session session) => switch (session) {
    SignedIn(:final permissions) => visibleWith(permissions),
    // Every other state is redirected out of the shells before this is asked.
    _ => false,
  };
}

/// The navigation of one account type's shell: four main destinations plus "More".
@immutable
final class RoleShellSpec {
  const RoleShellSpec._(this.accountType, this.primary, this.more);

  static const RoleShellSpec parent = RoleShellSpec._(
    AccountType.parent,
    <ShellDestination>[
      ShellDestination('/parent', NavItem.home),
      ShellDestination('/parent/activities', NavItem.activities),
      ShellDestination('/parent/appointments', NavItem.appointments),
      ShellDestination('/parent/messages', NavItem.messages),
    ],
    <ShellDestination>[
      ShellDestination('/parent/more/care-team', NavItem.careTeam),
      ShellDestination('/parent/more/directory', NavItem.directory),
      ShellDestination('/parent/more/progress', NavItem.progress),
      ShellDestination('/parent/more/bills', NavItem.bills),
      ShellDestination('/parent/more/support', NavItem.support),
      ShellDestination('/parent/more/settings', NavItem.settings),
    ],
  );

  static const RoleShellSpec therapist = RoleShellSpec._(
    AccountType.therapist,
    <ShellDestination>[
      ShellDestination('/therapist', NavItem.today),
      ShellDestination('/therapist/patients', NavItem.patients),
      ShellDestination('/therapist/review', NavItem.review),
      ShellDestination('/therapist/appointments', NavItem.appointments),
    ],
    <ShellDestination>[
      ShellDestination('/therapist/more/messages', NavItem.messages),
      ShellDestination('/therapist/more/reports', NavItem.reports),
      ShellDestination('/therapist/more/availability', NavItem.availability),
      ShellDestination('/therapist/more/resources', NavItem.resources),
      // Clinical access approval and clinical role grants: the clinical director (M04).
      ShellDestination(
        '/therapist/more/clinical-access',
        NavItem.clinicalAccess,
        permission: Permissions.clinicalAccessApprove,
      ),
      ShellDestination('/therapist/more/settings', NavItem.settings),
    ],
  );

  static const RoleShellSpec admin = RoleShellSpec._(
    AccountType.admin,
    <ShellDestination>[
      ShellDestination('/admin', NavItem.overview),
      ShellDestination('/admin/patients', NavItem.patients),
      ShellDestination('/admin/appointments', NavItem.appointments),
      ShellDestination('/admin/queues', NavItem.queues),
    ],
    <ShellDestination>[
      ShellDestination(
        '/admin/more/guardians',
        NavItem.guardians,
        permission: Permissions.guardiansVerify,
      ),
      ShellDestination(
        '/admin/more/parents',
        NavItem.parents,
        permission: Permissions.parentsManage,
      ),
      ShellDestination(
        '/admin/more/employees',
        NavItem.employees,
        permission: Permissions.employeesManage,
      ),
      ShellDestination(
        '/admin/more/allocation',
        NavItem.allocation,
        permission: Permissions.assignmentsManage,
      ),
      ShellDestination(
        '/admin/more/services',
        NavItem.services,
        permission: Permissions.servicesManage,
      ),
      ShellDestination(
        '/admin/more/announcements',
        NavItem.announcements,
        permission: Permissions.announcementsManage,
      ),
      ShellDestination(
        '/admin/more/billing',
        NavItem.billing,
        permission: Permissions.billingViewAll,
      ),
      ShellDestination(
        '/admin/more/analytics',
        NavItem.analytics,
        permission: Permissions.analyticsView,
      ),
      ShellDestination(
        '/admin/more/audit-log',
        NavItem.auditLog,
        permission: Permissions.auditView,
      ),
      // Personal settings: every admin account has them.
      ShellDestination('/admin/more/settings', NavItem.settings),
    ],
  );

  static const List<RoleShellSpec> all = <RoleShellSpec>[
    parent,
    therapist,
    admin,
  ];

  static RoleShellSpec of(AccountType type) => switch (type) {
    AccountType.parent => parent,
    AccountType.therapist => therapist,
    AccountType.admin => admin,
  };

  final AccountType accountType;

  /// The four main destinations, in navigation order.
  final List<ShellDestination> primary;

  /// Destinations listed under "More" (shown directly in the side navigation on wide screens).
  final List<ShellDestination> more;

  String get homePath => AppPaths.homeOf(accountType);

  String get morePath => '$homePath/more';

  ShellDestination get moreDestination =>
      ShellDestination(morePath, NavItem.more);

  /// The main destinations followed by "More", as shown in the bottom bar and the rail.
  List<ShellDestination> get barDestinations => <ShellDestination>[
    ...primary,
    moreDestination,
  ];

  /// Index into [barDestinations] for [path]; the home destination when nothing matches.
  int barIndexFor(String path) {
    if (path == morePath || path.startsWith('$morePath/')) {
      return primary.length;
    }
    for (var i = primary.length - 1; i > 0; i--) {
      final candidate = primary[i].path;
      if (path == candidate || path.startsWith('$candidate/')) {
        return i;
      }
    }
    return 0;
  }
}
