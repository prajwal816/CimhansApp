import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';

/// Where the router sends a navigation to [location]; null lets it through.
///
/// - Loading: everything waits on `/loading`, which remembers where it came from and returns
///   there once the session is known (the rules below then apply to that place).
/// - Signed out: `/`, every account type's area and the steps after signing in lead to
///   `/welcome`, or to `/sign-in` when the sign-in ended by itself (docs/06-ui-spec.md §7).
/// - Each step after signing in (verify the email address, create the account, set up the
///   second factor, accept documents, or a failed lookup) has one screen, and every other place
///   leads to it. `/invitation` also serves to create the account.
/// - Signed in: `/`, the signed-out screens, the steps and the area of any other account type
///   lead to the user's own home. There is no way into another account type's screens, and no
///   role switcher.
///
/// This only keeps people on screens they can use. The server enforces the same rules on every
/// request and answers 401, 403 or 404 regardless of what the app shows.
String? redirectFor({required Session session, required Uri location}) {
  final path = normalisePath(location.path);
  if (path == AppPaths.loading && session is! SessionLoading) {
    return _returnTarget(location) ?? AppPaths.root;
  }
  final area = AppPaths.areaOf(path);
  String? only(String screen) => path == screen ? null : screen;
  return switch (session) {
    SessionLoading() =>
      path == AppPaths.loading ? null : AppPaths.loadingFor(location),
    SignedOut(:final ended) =>
      (path == AppPaths.root ||
              area != null ||
              AppPaths.sessionSteps.contains(path))
          ? (ended ? AppPaths.signIn : AppPaths.welcome)
          : null,
    EmailNotVerified() => only(AppPaths.verifyEmail),
    RegistrationRequired() =>
      (path == AppPaths.register || path == AppPaths.invitation)
          ? null
          : AppPaths.register,
    SecondFactorSetupRequired() => only(AppPaths.secondFactor),
    ConsentRequired() => only(AppPaths.consents),
    SessionFailed() => only(AppPaths.sessionError),
    SignedIn(:final accountType) =>
      (path == AppPaths.root ||
              AppPaths.signedOutScreens.contains(path) ||
              AppPaths.sessionSteps.contains(path) ||
              (area != null && area != accountType))
          ? AppPaths.homeOf(accountType)
          : null,
  };
}

/// The place `/loading?from=…` should return to: a path within the app, never another site.
String? _returnTarget(Uri location) {
  final from = location.queryParameters['from'];
  final target = from == null ? null : Uri.tryParse(from);
  if (target == null ||
      target.hasScheme ||
      target.hasAuthority ||
      !target.path.startsWith('/')) {
    return null;
  }
  final path = normalisePath(target.path);
  if (path == AppPaths.loading) {
    return null;
  }
  return Uri(
    path: path,
    queryParameters: target.queryParameters.isEmpty
        ? null
        : target.queryParameters,
  ).toString();
}

/// Decodes percent-escapes and removes `.` and `..` segments, duplicate slashes and a trailing
/// slash, so that no spelling of a path (such as `/%61dmin` or `/parent/../admin`) can slip past
/// [redirectFor].
String normalisePath(String path) {
  final segments = <String>[];
  for (final raw in path.split('/')) {
    final segment = _decode(raw);
    if (segment.isEmpty || segment == '.') {
      continue;
    }
    if (segment == '..') {
      if (segments.isNotEmpty) {
        segments.removeLast();
      }
      continue;
    }
    segments.add(segment);
  }
  return '/${segments.join('/')}';
}

String _decode(String segment) {
  try {
    return Uri.decodeComponent(segment);
  } on ArgumentError {
    // Malformed escape: keep it as written. It matches no route and no area.
    return segment;
  }
}
