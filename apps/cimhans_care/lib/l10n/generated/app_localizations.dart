import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Name of the app, shown in the task switcher and browser tab.
  ///
  /// In en, this message translates to:
  /// **'CIMHANS Care'**
  String get appTitle;

  /// Accessible name of the official CIMHANS logo image.
  ///
  /// In en, this message translates to:
  /// **'CIMHANS'**
  String get brandLogoLabel;

  /// Text shown in place of the logo until the official logo files are added.
  ///
  /// In en, this message translates to:
  /// **'CIMHANS Care'**
  String get brandLogoPlaceholder;

  /// Heading of the first screen, before signing in.
  ///
  /// In en, this message translates to:
  /// **'Welcome to CIMHANS Care'**
  String get welcomeTitle;

  /// Explains on the first screen that sign-in is not available yet.
  ///
  /// In en, this message translates to:
  /// **'Parents, therapists and clinic staff will sign in here. Sign-in is not available in this version yet.'**
  String get welcomeBody;

  /// Heading above links that exist only in development builds.
  ///
  /// In en, this message translates to:
  /// **'Developer tools'**
  String get welcomeDeveloperTools;

  /// Shown for unknown addresses and for records the user cannot see. Never reveals whether something exists.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t find this.'**
  String get notFoundTitle;

  /// Button on the not-found screen that opens the user's start screen.
  ///
  /// In en, this message translates to:
  /// **'Go to the start'**
  String get notFoundAction;

  /// Body text of screens that are not built yet.
  ///
  /// In en, this message translates to:
  /// **'This section will be added in a later version of the app.'**
  String get placeholderBody;

  /// Parent navigation: start screen.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Parent navigation: home activities assigned by therapists.
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get navActivities;

  /// Navigation: appointments.
  ///
  /// In en, this message translates to:
  /// **'Appointments'**
  String get navAppointments;

  /// Navigation: secure messages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get navMessages;

  /// Navigation: list of further sections.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// Parent navigation: the child's therapists and contacts.
  ///
  /// In en, this message translates to:
  /// **'Care team'**
  String get navCareTeam;

  /// Navigation: clinic directory.
  ///
  /// In en, this message translates to:
  /// **'Directory'**
  String get navDirectory;

  /// Parent navigation: released progress reports. Never a score.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get navProgress;

  /// Parent navigation: invoices and payments.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get navBills;

  /// Navigation: clinic contact details and urgent-help numbers.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get navSupport;

  /// Navigation: settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Therapist navigation: today's schedule and work.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get navToday;

  /// Navigation: patients.
  ///
  /// In en, this message translates to:
  /// **'Patients'**
  String get navPatients;

  /// Therapist navigation: submissions waiting for review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get navReview;

  /// Therapist navigation: progress reports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// Therapist navigation: working hours and leave.
  ///
  /// In en, this message translates to:
  /// **'Availability'**
  String get navAvailability;

  /// Therapist navigation: approved activity resources.
  ///
  /// In en, this message translates to:
  /// **'Resources'**
  String get navResources;

  /// Admin navigation: clinic overview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get navOverview;

  /// Admin navigation: requests waiting for action.
  ///
  /// In en, this message translates to:
  /// **'Queues'**
  String get navQueues;

  /// Admin navigation: guardian verification.
  ///
  /// In en, this message translates to:
  /// **'Guardians'**
  String get navGuardians;

  /// Admin navigation: parent accounts.
  ///
  /// In en, this message translates to:
  /// **'Parents'**
  String get navParents;

  /// Admin navigation: employee accounts.
  ///
  /// In en, this message translates to:
  /// **'Employees'**
  String get navEmployees;

  /// Admin navigation: therapist assignments.
  ///
  /// In en, this message translates to:
  /// **'Allocation'**
  String get navAllocation;

  /// Admin navigation: clinic services.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get navServices;

  /// Admin navigation: clinic announcements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get navAnnouncements;

  /// Admin navigation: billing.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get navBilling;

  /// Admin navigation: aggregated clinic statistics.
  ///
  /// In en, this message translates to:
  /// **'Analytics'**
  String get navAnalytics;

  /// Admin navigation: record of security-relevant actions.
  ///
  /// In en, this message translates to:
  /// **'Audit log'**
  String get navAuditLog;

  /// Accessible name of the main navigation.
  ///
  /// In en, this message translates to:
  /// **'Main navigation'**
  String get navigationLabel;

  /// Button that closes a dialog without doing anything.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get actionCancel;

  /// Button that repeats a failed request.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get actionRetry;

  /// Small text under an error, for support. The placeholder is the request id from the server.
  ///
  /// In en, this message translates to:
  /// **'Reference: {requestId}'**
  String errorReference({required String requestId});

  /// Banner shown while the device has no connection.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Screens you have opened stay readable, but changes are paused until you\'re back online.'**
  String get offlineMessage;

  /// Accessible name of placeholder shapes shown while content loads.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loadingLabel;

  /// Activity status chip.
  ///
  /// In en, this message translates to:
  /// **'Assigned'**
  String get statusAssigned;

  /// Activity status chip.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get statusSubmitted;

  /// Activity status chip.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get statusReviewed;

  /// Activity status chip.
  ///
  /// In en, this message translates to:
  /// **'Needs revision'**
  String get statusNeedsRevision;

  /// Activity status chip.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// Activity status chip for an activity past its due date. Gentle wording on purpose.
  ///
  /// In en, this message translates to:
  /// **'Past due — you can still submit'**
  String get statusOverdue;

  /// Activity status chip.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// Development builds only: title of the screen that shows the design system.
  ///
  /// In en, this message translates to:
  /// **'Design gallery'**
  String get galleryTitle;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Colours'**
  String get galleryColours;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get galleryTypography;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Buttons'**
  String get galleryButtons;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Status chips'**
  String get galleryStatusChips;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Text fields'**
  String get galleryTextFields;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get galleryCards;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Empty, error, offline and loading states'**
  String get galleryStates;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Confirmation dialog'**
  String get galleryDialogs;

  /// Design gallery section heading.
  ///
  /// In en, this message translates to:
  /// **'Logo'**
  String get galleryLogo;

  /// Design gallery section heading for previews of the parent, therapist and admin layouts.
  ///
  /// In en, this message translates to:
  /// **'Shells (synthetic preview)'**
  String get galleryShells;

  /// Caption of the parent layout preview.
  ///
  /// In en, this message translates to:
  /// **'Parent'**
  String get galleryShellParent;

  /// Caption of the therapist layout preview.
  ///
  /// In en, this message translates to:
  /// **'Therapist'**
  String get galleryShellTherapist;

  /// Caption of the admin layout preview.
  ///
  /// In en, this message translates to:
  /// **'Admin (all permissions)'**
  String get galleryShellAdmin;

  /// Design gallery: sample text.
  ///
  /// In en, this message translates to:
  /// **'Sample headline'**
  String get gallerySampleHeadline;

  /// Design gallery: sample text.
  ///
  /// In en, this message translates to:
  /// **'Sample title'**
  String get gallerySampleTitle;

  /// Design gallery: sample text.
  ///
  /// In en, this message translates to:
  /// **'Sample body text for instructions and forms. It stays readable at large text sizes.'**
  String get gallerySampleBody;

  /// Design gallery: sample text.
  ///
  /// In en, this message translates to:
  /// **'Sample label'**
  String get gallerySampleLabel;

  /// Design gallery: sample button.
  ///
  /// In en, this message translates to:
  /// **'Primary action'**
  String get gallerySamplePrimary;

  /// Design gallery: sample button.
  ///
  /// In en, this message translates to:
  /// **'Secondary action'**
  String get gallerySampleSecondary;

  /// Design gallery: sample button.
  ///
  /// In en, this message translates to:
  /// **'Text action'**
  String get gallerySampleText;

  /// Design gallery: sample disabled button.
  ///
  /// In en, this message translates to:
  /// **'Not available'**
  String get gallerySampleDisabled;

  /// Design gallery: label of a sample text field.
  ///
  /// In en, this message translates to:
  /// **'Sample field'**
  String get gallerySampleFieldLabel;

  /// Design gallery: helper text of a sample text field.
  ///
  /// In en, this message translates to:
  /// **'Helper text explains what to enter.'**
  String get gallerySampleFieldHelper;

  /// Design gallery: error text of a sample text field.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get gallerySampleFieldError;

  /// Design gallery: title of a sample card.
  ///
  /// In en, this message translates to:
  /// **'Sample card'**
  String get gallerySampleCardTitle;

  /// Design gallery: body of a sample card.
  ///
  /// In en, this message translates to:
  /// **'Cards are separated by a thin outline instead of shadows.'**
  String get gallerySampleCardBody;

  /// Design gallery: sample empty state.
  ///
  /// In en, this message translates to:
  /// **'Activities from your child\'s therapist will appear here.'**
  String get gallerySampleEmpty;

  /// Design gallery: sample error title.
  ///
  /// In en, this message translates to:
  /// **'The service is not available right now.'**
  String get gallerySampleErrorTitle;

  /// Design gallery: button that opens the sample dialog.
  ///
  /// In en, this message translates to:
  /// **'Open the dialog'**
  String get galleryOpenDialog;

  /// Design gallery: title of the sample confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Sign this note?'**
  String get gallerySampleDialogTitle;

  /// Design gallery: message of the sample confirmation dialog, naming the consequence.
  ///
  /// In en, this message translates to:
  /// **'Signing makes this note permanent.'**
  String get gallerySampleDialogMessage;

  /// Design gallery: confirm button of the sample dialog.
  ///
  /// In en, this message translates to:
  /// **'Sign'**
  String get gallerySampleDialogConfirm;

  /// Development builds only: title of the screen that checks the API connection.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnosticsTitle;

  /// Diagnostics: label of the build environment (dev, staging or prod).
  ///
  /// In en, this message translates to:
  /// **'Environment'**
  String get diagnosticsEnvironment;

  /// Diagnostics: label of the API base address.
  ///
  /// In en, this message translates to:
  /// **'API address'**
  String get diagnosticsApiAddress;

  /// Diagnostics: button that calls the API health endpoint.
  ///
  /// In en, this message translates to:
  /// **'Check the API'**
  String get diagnosticsCheck;

  /// Diagnostics: shown while the health check runs.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get diagnosticsChecking;

  /// Diagnostics: result when the API answered.
  ///
  /// In en, this message translates to:
  /// **'The API is reachable (status: {status}).'**
  String diagnosticsHealthy({required String status});

  /// Diagnostics: result when the API did not answer.
  ///
  /// In en, this message translates to:
  /// **'The API could not be reached.'**
  String get diagnosticsUnreachable;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
