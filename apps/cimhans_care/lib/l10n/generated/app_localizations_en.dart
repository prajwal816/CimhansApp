// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'CIMHANS Care';

  @override
  String get brandLogoLabel => 'CIMHANS';

  @override
  String get brandLogoPlaceholder => 'CIMHANS Care';

  @override
  String get welcomeTitle => 'Welcome to CIMHANS Care';

  @override
  String get welcomeBody =>
      'Parents, therapists and clinic staff will sign in here. Sign-in is not available in this version yet.';

  @override
  String get welcomeDeveloperTools => 'Developer tools';

  @override
  String get notFoundTitle => 'We couldn\'t find this.';

  @override
  String get notFoundAction => 'Go to the start';

  @override
  String get placeholderBody =>
      'This section will be added in a later version of the app.';

  @override
  String get navHome => 'Home';

  @override
  String get navActivities => 'Activities';

  @override
  String get navAppointments => 'Appointments';

  @override
  String get navMessages => 'Messages';

  @override
  String get navMore => 'More';

  @override
  String get navCareTeam => 'Care team';

  @override
  String get navDirectory => 'Directory';

  @override
  String get navProgress => 'Progress';

  @override
  String get navBills => 'Bills';

  @override
  String get navSupport => 'Support';

  @override
  String get navSettings => 'Settings';

  @override
  String get navToday => 'Today';

  @override
  String get navPatients => 'Patients';

  @override
  String get navReview => 'Review';

  @override
  String get navReports => 'Reports';

  @override
  String get navAvailability => 'Availability';

  @override
  String get navResources => 'Resources';

  @override
  String get navOverview => 'Overview';

  @override
  String get navQueues => 'Queues';

  @override
  String get navGuardians => 'Guardians';

  @override
  String get navParents => 'Parents';

  @override
  String get navEmployees => 'Employees';

  @override
  String get navAllocation => 'Allocation';

  @override
  String get navServices => 'Services';

  @override
  String get navAnnouncements => 'Announcements';

  @override
  String get navBilling => 'Billing';

  @override
  String get navAnalytics => 'Analytics';

  @override
  String get navAuditLog => 'Audit log';

  @override
  String get navigationLabel => 'Main navigation';

  @override
  String get actionCancel => 'Cancel';

  @override
  String get actionRetry => 'Try again';

  @override
  String errorReference({required String requestId}) {
    return 'Reference: $requestId';
  }

  @override
  String get offlineMessage =>
      'You\'re offline. Screens you have opened stay readable, but changes are paused until you\'re back online.';

  @override
  String get loadingLabel => 'Loading';

  @override
  String get statusAssigned => 'Assigned';

  @override
  String get statusSubmitted => 'Submitted';

  @override
  String get statusReviewed => 'Reviewed';

  @override
  String get statusNeedsRevision => 'Needs revision';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusOverdue => 'Past due — you can still submit';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get galleryTitle => 'Design gallery';

  @override
  String get galleryColours => 'Colours';

  @override
  String get galleryTypography => 'Type';

  @override
  String get galleryButtons => 'Buttons';

  @override
  String get galleryStatusChips => 'Status chips';

  @override
  String get galleryTextFields => 'Text fields';

  @override
  String get galleryCards => 'Cards';

  @override
  String get galleryStates => 'Empty, error, offline and loading states';

  @override
  String get galleryDialogs => 'Confirmation dialog';

  @override
  String get galleryLogo => 'Logo';

  @override
  String get galleryShells => 'Shells (synthetic preview)';

  @override
  String get galleryShellParent => 'Parent';

  @override
  String get galleryShellTherapist => 'Therapist';

  @override
  String get galleryShellAdmin => 'Admin (all permissions)';

  @override
  String get gallerySampleHeadline => 'Sample headline';

  @override
  String get gallerySampleTitle => 'Sample title';

  @override
  String get gallerySampleBody =>
      'Sample body text for instructions and forms. It stays readable at large text sizes.';

  @override
  String get gallerySampleLabel => 'Sample label';

  @override
  String get gallerySamplePrimary => 'Primary action';

  @override
  String get gallerySampleSecondary => 'Secondary action';

  @override
  String get gallerySampleText => 'Text action';

  @override
  String get gallerySampleDisabled => 'Not available';

  @override
  String get gallerySampleFieldLabel => 'Sample field';

  @override
  String get gallerySampleFieldHelper => 'Helper text explains what to enter.';

  @override
  String get gallerySampleFieldError => 'This field is required.';

  @override
  String get gallerySampleCardTitle => 'Sample card';

  @override
  String get gallerySampleCardBody =>
      'Cards are separated by a thin outline instead of shadows.';

  @override
  String get gallerySampleEmpty =>
      'Activities from your child\'s therapist will appear here.';

  @override
  String get gallerySampleErrorTitle =>
      'The service is not available right now.';

  @override
  String get galleryOpenDialog => 'Open the dialog';

  @override
  String get gallerySampleDialogTitle => 'Sign this note?';

  @override
  String get gallerySampleDialogMessage => 'Signing makes this note permanent.';

  @override
  String get gallerySampleDialogConfirm => 'Sign';

  @override
  String get diagnosticsTitle => 'Diagnostics';

  @override
  String get diagnosticsEnvironment => 'Environment';

  @override
  String get diagnosticsApiAddress => 'API address';

  @override
  String get diagnosticsCheck => 'Check the API';

  @override
  String get diagnosticsChecking => 'Checking…';

  @override
  String diagnosticsHealthy({required String status}) {
    return 'The API is reachable (status: $status).';
  }

  @override
  String get diagnosticsUnreachable => 'The API could not be reached.';
}
