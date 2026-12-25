import 'package:cimhans_care/core/session/session.dart';

/// Route paths. Each account type has its own area; nothing outside an area is role-specific.
abstract final class AppPaths {
  static const String root = '/';
  static const String parentHome = '/parent';
  static const String therapistHome = '/therapist';
  static const String adminHome = '/admin';

  // Screens for people who are not signed in.
  static const String welcome = '/welcome';
  static const String signIn = '/sign-in';
  static const String signUp = '/sign-up';
  static const String resetPassword = '/reset-password';

  /// A staff invitation link: `/invitation?token=…`.
  static const String invitation = '/invitation';

  // Steps between signing in and the shell; each belongs to one session state.
  static const String loading = '/loading';
  static const String verifyEmail = '/verify-email';
  static const String register = '/register';
  static const String secondFactor = '/second-factor';
  static const String consents = '/consents';
  static const String sessionError = '/session-error';

  /// Parents' Settings, and their optional second factor (AUTH-04). Staff set theirs up at
  /// [secondFactor] before anything else.
  static const String parentSettings = '/parent/more/settings';
  static const String parentSecondFactor = '$parentSettings/second-factor';

  /// The parents' support screen: clinic contact details and urgent-help numbers (PAR-14).
  static const String parentSupport = '/parent/more/support';

  /// The parent's children: their registrations and profiles (M04).
  static const String parentChildren = '/parent/children';

  /// Settings in each account type's shell, and the privacy requests in it (AUTH-13).
  static String settingsOf(AccountType type) => '${homeOf(type)}/more/settings';

  static String privacyRequestsOf(AccountType type) =>
      '${settingsOf(type)}/privacy-requests';

  static String newPrivacyRequestOf(AccountType type) =>
      '${privacyRequestsOf(type)}/new';

  static const Set<String> signedOutScreens = <String>{
    welcome,
    signIn,
    signUp,
    resetPassword,
    invitation,
  };

  static const Set<String> sessionSteps = <String>{
    loading,
    verifyEmail,
    register,
    secondFactor,
    consents,
    sessionError,
  };

  /// Developer tools: registered only in `dev` builds.
  static const String devGallery = '/dev/gallery';
  static const String devDiagnostics = '/dev/diagnostics';

  /// The loading screen, remembering [location] to return to once the session is known.
  static String loadingFor(Uri location) => Uri(
    path: loading,
    queryParameters: <String, String>{'from': location.toString()},
  ).toString();

  static String invitationWith(String token) => Uri(
    path: invitation,
    queryParameters: <String, String>{'token': token},
  ).toString();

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
