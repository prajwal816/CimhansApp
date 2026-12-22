import 'package:cimhans_care/core/session/session.dart';

/// Route paths. Each account type has its own area; nothing outside an area is role-specific.
abstract final class AppPaths {
  static const String root = '/';
  static const String welcome = '/welcome';
  static const String parentHome = '/parent';
  static const String therapistHome = '/therapist';
  static const String adminHome = '/admin';

  /// Developer tools: registered only in `dev` builds.
  static const String devGallery = '/dev/gallery';
  static const String devDiagnostics = '/dev/diagnostics';

  static String homeOf(AccountType type) => switch (type) {
    AccountType.parent => parentHome,
    AccountType.therapist => therapistHome,
    AccountType.admin => adminHome,
  };

  /// The account type whose area [path] belongs to, or null when it belongs to none.
  static AccountType? areaOf(String path) {
    for (final type in AccountType.values) {
      final home = homeOf(type);
      if (path == home || path.startsWith('$home/')) {
        return type;
      }
    }
    return null;
  }
}
