import 'package:cimhans_care/core/config/app_config.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/routing/redirect.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/account_creation.dart';
import 'package:cimhans_care/features/auth/consent_review_page.dart';
import 'package:cimhans_care/features/auth/invitation_page.dart';
import 'package:cimhans_care/features/auth/reset_password_page.dart';
import 'package:cimhans_care/features/auth/second_factor_page.dart';
import 'package:cimhans_care/features/auth/session_pages.dart';
import 'package:cimhans_care/features/auth/sign_in_page.dart';
import 'package:cimhans_care/features/auth/sign_up_page.dart';
import 'package:cimhans_care/features/auth/verify_email_page.dart';
import 'package:cimhans_care/features/auth/welcome_page.dart';
import 'package:cimhans_care/features/clinic/admin_allocation.dart';
import 'package:cimhans_care/features/clinic/admin_audit.dart';
import 'package:cimhans_care/features/clinic/admin_clinic.dart';
import 'package:cimhans_care/features/clinic/admin_employees.dart';
import 'package:cimhans_care/features/clinic/admin_guardians.dart';
import 'package:cimhans_care/features/clinic/admin_patients.dart';
import 'package:cimhans_care/features/clinic/parent_children.dart';
import 'package:cimhans_care/features/clinic/therapist_clinic.dart';
import 'package:cimhans_care/features/dashboards/admin_overview_page.dart';
import 'package:cimhans_care/features/dashboards/parent_home_page.dart';
import 'package:cimhans_care/features/dashboards/therapist_today_page.dart';
import 'package:cimhans_care/features/dev/dev_routes.dart';
import 'package:cimhans_care/features/settings/privacy_requests.dart';
import 'package:cimhans_care/features/settings/second_factor_settings.dart';
import 'package:cimhans_care/features/settings/settings_page.dart';
import 'package:cimhans_care/features/shared/not_found_page.dart';
import 'package:cimhans_care/features/shells/more_page.dart';
import 'package:cimhans_care/features/shells/placeholder_page.dart';
import 'package:cimhans_care/features/shells/role_shell.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The app's router. Created once; it re-runs the redirect whenever the session changes.
final routerProvider = Provider<GoRouter>((ref) {
  final config = ref.watch(appConfigProvider);
  final sessionChanges = ValueNotifier<Session>(ref.read(sessionProvider));
  ref.listen<Session>(
    sessionProvider,
    (previous, next) => sessionChanges.value = next,
  );
  final router = createRouter(
    config: config,
    session: () => ref.read(sessionProvider),
    refreshListenable: sessionChanges,
  );
  ref.onDispose(() {
    router.dispose();
    sessionChanges.dispose();
  });
  return router;
});

/// Builds the router. [session] is read on every navigation, so the guard always sees the
/// current session.
GoRouter createRouter({
  required AppConfig config,
  required Session Function() session,
  Listenable? refreshListenable,
  String initialLocation = AppPaths.root,
}) => GoRouter(
  initialLocation: initialLocation,
  refreshListenable: refreshListenable,
  redirect: (context, state) =>
      redirectFor(session: session(), location: state.uri),
  errorBuilder: (context, state) => const NotFoundPage(),
  routes: buildRoutes(config: config, session: session),
);

/// Every route of the app for [config]. Developer tools exist only in `dev`.
List<RouteBase> buildRoutes({
  required AppConfig config,
  required Session Function() session,
}) => <RouteBase>[
  GoRoute(path: AppPaths.root, redirect: (context, state) => AppPaths.welcome),
  GoRoute(
    path: AppPaths.welcome,
    builder: (context, state) => const WelcomePage(),
  ),
  GoRoute(
    path: AppPaths.signIn,
    builder: (context, state) => const SignInPage(),
  ),
  GoRoute(
    path: AppPaths.signUp,
    builder: (context, state) => const SignUpPage(),
  ),
  GoRoute(
    path: AppPaths.resetPassword,
    builder: (context, state) => const ResetPasswordPage(),
  ),
  GoRoute(
    path: AppPaths.invitation,
    builder: (context, state) =>
        InvitationPage(token: state.uri.queryParameters['token']),
  ),
  GoRoute(
    path: AppPaths.loading,
    builder: (context, state) => const SessionLoadingPage(),
  ),
  GoRoute(
    path: AppPaths.verifyEmail,
    builder: (context, state) => const VerifyEmailPage(),
  ),
  GoRoute(
    path: AppPaths.register,
    builder: (context, state) => const RegistrationPage(),
  ),
  GoRoute(
    path: AppPaths.secondFactor,
    builder: (context, state) => const SecondFactorPage(),
  ),
  GoRoute(
    path: AppPaths.consents,
    builder: (context, state) => const ConsentReviewPage(),
  ),
  GoRoute(
    path: AppPaths.sessionError,
    builder: (context, state) => const SessionErrorPage(),
  ),
  for (final spec in RoleShellSpec.all) _shellRoute(spec, session),
  if (kDevToolsCompiledIn && config.isDev) ...devToolRoutes(),
];

StatefulShellRoute _shellRoute(
  RoleShellSpec spec,
  Session Function() session,
) => StatefulShellRoute.indexedStack(
  builder: (context, state, navigationShell) => RoleShell(
    spec: spec,
    navigationShell: navigationShell,
    location: state.uri.path,
  ),
  branches: <StatefulShellBranch>[
    for (final destination in spec.primary)
      StatefulShellBranch(
        routes: <RouteBase>[
          GoRoute(
            path: destination.path,
            builder: (context, state) => _primaryPage(spec, destination.item),
            routes: _primaryRoutes(spec, destination.item, session),
          ),
        ],
      ),
    StatefulShellBranch(
      routes: <RouteBase>[
        GoRoute(
          path: spec.morePath,
          builder: (context, state) => _RoutedMorePage(spec: spec),
          routes: <RouteBase>[
            for (final destination in spec.more)
              GoRoute(
                path: destination.segment,
                // Sections that need a permission the user lacks lead back to "More".
                redirect: (context, state) =>
                    destination.visibleTo(session()) ? null : spec.morePath,
                builder: (context, state) => _morePage(destination.item),
                routes: <RouteBase>[
                  if (destination.item == NavItem.settings)
                    ..._settingsRoutes(spec, session),
                  ..._moreRoutes(destination.item),
                ],
              ),
          ],
        ),
      ],
    ),
  ],
);

/// The main destinations of each shell: the dashboards (M03), the patients and queues (M04), or
/// the stand-in for a destination a later milestone builds.
Widget _primaryPage(RoleShellSpec spec, NavItem item) => switch (item) {
  NavItem.home => const ParentHomePage(),
  NavItem.today => const TherapistTodayPage(),
  NavItem.overview => const AdminOverviewPage(),
  NavItem.patients when spec.accountType == AccountType.therapist =>
    const TherapistPatientsPage(),
  NavItem.patients when spec.accountType == AccountType.admin =>
    const AdminPatientsPage(),
  NavItem.queues => const AdminQueuesPage(),
  _ => PlaceholderPage(item: item),
};

/// Pages below a main destination. A record the user may not see answers 404 from the API, and
/// the page then shows "not found".
List<RouteBase> _primaryRoutes(
  RoleShellSpec spec,
  NavItem item,
  Session Function() session,
) => switch ((spec.accountType, item)) {
  (AccountType.parent, NavItem.home) => <RouteBase>[
    GoRoute(
      path: 'children',
      builder: (context, state) => const ChildrenPage(),
      routes: <RouteBase>[
        GoRoute(
          path: 'register',
          builder: (context, state) => const RegisterChildPage(),
        ),
        GoRoute(
          path: ':patientId',
          builder: (context, state) =>
              ChildProfilePage(patientId: state.pathParameters['patientId']!),
          routes: <RouteBase>[
            // A member of the child's care team, opened from the child's profile.
            GoRoute(
              path: 'team/:id',
              builder: (context, state) => DirectoryProfilePage(
                id: state.pathParameters['id']!,
                origin: FromChild(state.pathParameters['patientId']!),
              ),
            ),
          ],
        ),
      ],
    ),
  ],
  (AccountType.therapist, NavItem.patients) => <RouteBase>[
    GoRoute(
      path: ':patientId',
      builder: (context, state) => TherapistPatientOverviewPage(
        patientId: state.pathParameters['patientId']!,
      ),
    ),
  ],
  (AccountType.admin, NavItem.patients) => <RouteBase>[
    GoRoute(
      path: 'new',
      redirect: (context, state) =>
          _holds(session(), Permissions.patientsManage)
          ? null
          : AdminPatientsPaths.list,
      builder: (context, state) => const AdminPatientCreatePage(),
    ),
    GoRoute(
      path: ':id',
      builder: (context, state) =>
          AdminPatientDetailPage(patientId: state.pathParameters['id']!),
      routes: <RouteBase>[
        // Allocation for this patient opens below the patient's page and closes back to it.
        GoRoute(
          path: 'allocate',
          redirect: (context, state) =>
              _holds(session(), Permissions.assignmentsManage)
              ? null
              : AdminPatientsPaths.patient(state.pathParameters['id']!),
          builder: (context, state) => AllocationCreatePage(
            patientId: state.pathParameters['id'],
            fromPatient: true,
          ),
        ),
      ],
    ),
  ],
  _ => const <RouteBase>[],
};

bool _holds(Session session, String permission) => switch (session) {
  SignedIn(:final permissions) => permissions.contains(permission),
  _ => false,
};

/// The pages of the "More" destinations.
Widget _morePage(NavItem item) => switch (item) {
  NavItem.settings => const SettingsPage(),
  NavItem.support => const SupportPage(),
  NavItem.careTeam => const CareTeamPage(),
  NavItem.directory => const DirectoryPage(),
  NavItem.clinicalAccess => const ClinicalAccessPage(),
  NavItem.guardians => const GuardianQueuePage(),
  NavItem.parents => const ParentAccountsPage(),
  NavItem.employees => const EmployeesPage(),
  NavItem.allocation => const AllocationPage(),
  NavItem.services => const ServicesPage(),
  NavItem.auditLog => const AuditLogPage(),
  _ => PlaceholderPage(item: item),
};

/// Pages below a "More" destination; the destination's permission check covers them too.
List<RouteBase> _moreRoutes(NavItem item) => switch (item) {
  NavItem.careTeam => <RouteBase>[
    GoRoute(
      path: ':id',
      builder: (context, state) => DirectoryProfilePage(
        id: state.pathParameters['id']!,
        origin: const FromCareTeam(),
      ),
    ),
  ],
  NavItem.directory => <RouteBase>[
    GoRoute(
      path: ':id',
      builder: (context, state) =>
          DirectoryProfilePage(id: state.pathParameters['id']!),
    ),
  ],
  NavItem.guardians => <RouteBase>[
    GoRoute(
      path: ':id',
      builder: (context, state) =>
          GuardianLinkPage(linkId: state.pathParameters['id']!),
    ),
  ],
  NavItem.parents => <RouteBase>[
    GoRoute(
      path: ':userId',
      builder: (context, state) =>
          ParentAccountPage(userId: state.pathParameters['userId']!),
    ),
  ],
  NavItem.employees => <RouteBase>[
    GoRoute(
      path: 'new',
      builder: (context, state) => const EmployeeCreatePage(),
    ),
    GoRoute(
      path: 'profile-changes',
      builder: (context, state) => const ProfileChangesPage(),
    ),
    GoRoute(
      path: ':id',
      builder: (context, state) =>
          EmployeeDetailPage(employeeId: state.pathParameters['id']!),
    ),
  ],
  NavItem.allocation => <RouteBase>[
    GoRoute(
      path: 'new',
      builder: (context, state) => AllocationCreatePage(
        patientId: state.uri.queryParameters['patientId'],
      ),
    ),
  ],
  NavItem.services => <RouteBase>[
    GoRoute(path: 'new', builder: (context, state) => const ServiceFormPage()),
    GoRoute(
      path: ':id',
      builder: (context, state) =>
          ServiceFormPage(serviceId: state.pathParameters['id']),
    ),
  ],
  _ => const <RouteBase>[],
};

/// Pages inside Settings.
List<RouteBase> _settingsRoutes(
  RoleShellSpec spec,
  Session Function() session,
) => <RouteBase>[
  // Parents choose a second factor themselves (AUTH-04); staff have one before they reach
  // their shell.
  if (spec.accountType == AccountType.parent)
    GoRoute(
      path: 'second-factor',
      builder: (context, state) => const AddSecondFactorPage(),
    ),
  // Privacy requests (AUTH-13), for accounts with the permission; the API checks it again.
  GoRoute(
    path: 'privacy-requests',
    redirect: (context, state) => switch (session()) {
      SignedIn(:final permissions)
          when permissions.contains(Permissions.privacySubmitOwn) =>
        null,
      _ => AppPaths.settingsOf(spec.accountType),
    },
    builder: (context, state) => PrivacyRequestsPage(area: spec.accountType),
    routes: <RouteBase>[
      GoRoute(
        path: 'new',
        builder: (context, state) =>
            NewPrivacyRequestPage(area: spec.accountType),
      ),
    ],
  ),
  // The therapist's directory profile and proposed changes (THR-12).
  if (spec.accountType == AccountType.therapist)
    GoRoute(
      path: 'professional-profile',
      redirect: (context, state) =>
          _holds(session(), Permissions.profileManageOwn)
          ? null
          : AppPaths.settingsOf(spec.accountType),
      builder: (context, state) => const ProfessionalProfilePage(),
    ),
  // Clinic settings and roles (M04), for the roles that hold the permission.
  if (spec.accountType == AccountType.admin) ...<RouteBase>[
    GoRoute(
      path: 'clinic',
      redirect: (context, state) =>
          _holds(session(), Permissions.settingsManage)
          ? null
          : AppPaths.settingsOf(spec.accountType),
      builder: (context, state) => const ClinicSettingsPage(),
    ),
    GoRoute(
      path: 'roles',
      redirect: (context, state) => _holds(session(), Permissions.rolesView)
          ? null
          : AppPaths.settingsOf(spec.accountType),
      builder: (context, state) => const RolesPage(),
    ),
  ],
];

class _RoutedMorePage extends ConsumerWidget {
  const _RoutedMorePage({required this.spec});

  final RoleShellSpec spec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return MorePage(
      spec: spec,
      permissions: session is SignedIn ? session.permissions : const <String>{},
      onOpen: (path) => context.go(path),
    );
  }
}
