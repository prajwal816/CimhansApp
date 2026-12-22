import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';

/// Where the router sends a navigation to [location]; null lets it through.
///
/// - Signed out: `/` and every account type's area lead to `/welcome`.
/// - Signed in: `/`, `/welcome` and the area of any other account type lead to the user's own
///   home. There is no way into another account type's screens, and no role switcher.
///
/// This only keeps people on screens they can use. The server enforces the same separation on
/// every request and answers 403 or 404 regardless of what the app shows.
String? redirectFor({required Session session, required Uri location}) {
  final path = normalisePath(location.path);
  final area = AppPaths.areaOf(path);
  return switch (session) {
    SignedOut() =>
      (path == AppPaths.root || area != null) ? AppPaths.welcome : null,
    SignedIn(:final accountType) =>
      (path == AppPaths.root ||
              path == AppPaths.welcome ||
              (area != null && area != accountType))
          ? AppPaths.homeOf(accountType)
          : null,
  };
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
