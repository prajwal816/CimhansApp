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
            builder: (context, state) => _primaryPage(destination.item),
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
                builder: (context, state) => switch (destination.item) {
                  NavItem.settings => const SettingsPage(),
                  NavItem.support => const SupportPage(),
                  _ => PlaceholderPage(item: destination.item),
                },
                routes: <RouteBase>[
                  if (destination.item == NavItem.settings)
                    ..._settingsRoutes(spec, session),
                ],
              ),
          ],
        ),
      ],
    ),
  ],
);

/// The first screen of each shell (M03), or the stand-in for a destination a later milestone
/// builds.
Widget _primaryPage(NavItem item) => switch (item) {
  NavItem.home => const ParentHomePage(),
  NavItem.today => const TherapistTodayPage(),
  NavItem.overview => const AdminOverviewPage(),
  _ => PlaceholderPage(item: item),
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
