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

  /// Design gallery section heading for the notices inside a page (form errors, confirmations, warnings).
  ///
  /// In en, this message translates to:
  /// **'Notices'**
  String get galleryNotices;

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

  /// Design gallery: sample information notice.
  ///
  /// In en, this message translates to:
  /// **'We sent the email again. It can take a few minutes to arrive.'**
  String get gallerySampleNoticeInfo;

  /// Design gallery: sample confirmation notice.
  ///
  /// In en, this message translates to:
  /// **'Your changes were saved.'**
  String get gallerySampleNoticeSuccess;

  /// Design gallery: title of the sample warning notice.
  ///
  /// In en, this message translates to:
  /// **'Sample title'**
  String get gallerySampleNoticeWarningTitle;

  /// Design gallery: sample warning notice.
  ///
  /// In en, this message translates to:
  /// **'Something here needs your attention before you continue.'**
  String get gallerySampleNoticeWarning;

  /// Design gallery: sample error notice in a form.
  ///
  /// In en, this message translates to:
  /// **'The code is not correct. Check it and try again.'**
  String get gallerySampleNoticeError;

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

  /// Tooltip and accessible name of the button that returns to the previous screen.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get actionBack;

  /// Button that goes on to the next step.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get actionContinue;

  /// Button that signs the person out on this device.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get actionSignOut;

  /// Accessible name of the progress indicator inside a button while its action runs.
  ///
  /// In en, this message translates to:
  /// **'Please wait'**
  String get busyLabel;

  /// First screen, when sign-in is available.
  ///
  /// In en, this message translates to:
  /// **'Parents, therapists and clinic staff sign in here.'**
  String get welcomeSignInBody;

  /// First screen: button that opens the sign-in form.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get welcomeSignIn;

  /// First screen: button that starts a parent's registration.
  ///
  /// In en, this message translates to:
  /// **'Create a parent account'**
  String get welcomeCreateAccount;

  /// First screen: explains that staff cannot register themselves.
  ///
  /// In en, this message translates to:
  /// **'Clinic staff join through the invitation link the clinic sends them.'**
  String get welcomeStaffNote;

  /// Label of an email address field.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailLabel;

  /// Label of a password field.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// Checkbox that shows the typed password as plain text.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// Label of a mobile phone number field.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get mobileNumberLabel;

  /// Helper text under a mobile number field. Does not contain a real number.
  ///
  /// In en, this message translates to:
  /// **'With the country code: for India, +91 and the 10-digit number.'**
  String get mobileNumberHelper;

  /// Label of the field for a code sent by text message.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get codeLabel;

  /// Error under the email field when the value is not an email address.
  ///
  /// In en, this message translates to:
  /// **'Enter an email address, for example name@example.com.'**
  String get validationEmail;

  /// Error under the password field when it is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get validationPasswordRequired;

  /// Error under the new-password field when the password is too short.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters.'**
  String get validationPasswordLength;

  /// Error under the code field when it does not hold 6 digits.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code.'**
  String get validationCode;

  /// Error under the full-name field when it is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your full name.'**
  String get validationFullName;

  /// Error under a mobile number field when the value is not a full international number.
  ///
  /// In en, this message translates to:
  /// **'Enter the number with the country code, for example +91 and then 10 digits.'**
  String get validationMobileNumber;

  /// Error when the person did not tick the box that accepts the documents.
  ///
  /// In en, this message translates to:
  /// **'Please read and accept the documents to continue.'**
  String get validationAcceptDocuments;

  /// Sign-in failed. Deliberately does not say which of the two is wrong.
  ///
  /// In en, this message translates to:
  /// **'The email address or password is not correct.'**
  String get authFailureInvalidCredentials;

  /// Creating a sign-in failed because the address already has one.
  ///
  /// In en, this message translates to:
  /// **'This email address already has a sign-in. Sign in instead.'**
  String get authFailureEmailInUse;

  /// Creating a sign-in failed because the password is too weak.
  ///
  /// In en, this message translates to:
  /// **'Choose a longer password that is harder to guess.'**
  String get authFailureWeakPassword;

  /// The identity provider refused the email address.
  ///
  /// In en, this message translates to:
  /// **'This email address is not valid.'**
  String get authFailureInvalidEmail;

  /// A code sent by text message was refused.
  ///
  /// In en, this message translates to:
  /// **'The code is not correct or has expired. Try again, or ask for a new code.'**
  String get authFailureInvalidCode;

  /// The identity provider refused the mobile number.
  ///
  /// In en, this message translates to:
  /// **'This mobile number is not valid. Include the country code, for example +91.'**
  String get authFailureInvalidPhoneNumber;

  /// The identity provider is limiting attempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a few minutes and try again.'**
  String get authFailureTooManyRequests;

  /// The identity provider could not be reached.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet connection and try again.'**
  String get authFailureNetwork;

  /// Sign-in refused because the identity provider disabled it.
  ///
  /// In en, this message translates to:
  /// **'This sign-in has been disabled. Please contact the clinic.'**
  String get authFailureAccountDisabled;

  /// The action needs a fresh sign-in.
  ///
  /// In en, this message translates to:
  /// **'For your security, please sign in again.'**
  String get authFailureSignInAgain;

  /// Sign-in failed for a reason the app cannot explain.
  ///
  /// In en, this message translates to:
  /// **'Sign-in is not available right now. Please try again later.'**
  String get authFailureUnavailable;

  /// An API request got no answer.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t reach CIMHANS Care. Check your internet connection and try again.'**
  String get problemNetwork;

  /// The API answered with a server error or an unexpected answer.
  ///
  /// In en, this message translates to:
  /// **'CIMHANS Care is not available right now. Please try again later.'**
  String get problemUnavailable;

  /// The API answered 429 Too Many Requests.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a minute and try again.'**
  String get problemRateLimited;

  /// An API request failed and the server gave no description.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get problemGeneric;

  /// Heading of the sign-in screen.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// Button that signs in with the email address and password.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInSubmit;

  /// Link from the sign-in screen to the password reset screen.
  ///
  /// In en, this message translates to:
  /// **'Forgot your password?'**
  String get signInForgotPassword;

  /// Link from the sign-in screen to parent registration.
  ///
  /// In en, this message translates to:
  /// **'New here? Create a parent account'**
  String get signInCreateAccount;

  /// Shown on the sign-in screen when the sign-in ended by itself, for example after signing out of all devices elsewhere.
  ///
  /// In en, this message translates to:
  /// **'You were signed out. Please sign in again.'**
  String get signInEnded;

  /// Heading of the second sign-in step (code by text message).
  ///
  /// In en, this message translates to:
  /// **'Enter your code'**
  String get signInCodeTitle;

  /// Second sign-in step. The placeholder is the masked phone number the identity provider shows.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code by text message to {phone}.'**
  String signInCodeSentTo({required String phone});

  /// Second sign-in step, when the provider shows no number.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code by text message to your phone.'**
  String get signInCodeSent;

  /// Button that checks the code from the text message.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get signInCodeSubmit;

  /// Button that sends another code by text message.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get signInCodeResend;

  /// Heading of the first registration step (email and password).
  ///
  /// In en, this message translates to:
  /// **'Create a parent account'**
  String get signUpTitle;

  /// Explains the first registration step.
  ///
  /// In en, this message translates to:
  /// **'First create your sign-in. We will send a link to your email address to confirm it.'**
  String get signUpBody;

  /// Explains the first step for clinic staff who opened an invitation link.
  ///
  /// In en, this message translates to:
  /// **'Create your sign-in with the email address your invitation was sent to. We will send a link to that address to confirm it.'**
  String get signUpInvitedBody;

  /// Heading of the first step for invited clinic staff.
  ///
  /// In en, this message translates to:
  /// **'Create your sign-in'**
  String get signUpInvitedTitle;

  /// Helper text under the new-password field.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters.'**
  String get signUpPasswordHelper;

  /// Button that creates the sign-in.
  ///
  /// In en, this message translates to:
  /// **'Create sign-in'**
  String get signUpSubmit;

  /// Link from registration to the sign-in screen.
  ///
  /// In en, this message translates to:
  /// **'Already have a sign-in? Sign in'**
  String get signUpHaveSignIn;

  /// Heading of the email verification screen.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email address'**
  String get verifyEmailTitle;

  /// Email verification screen. The placeholder is the person's own email address.
  ///
  /// In en, this message translates to:
  /// **'We sent a link to {email}. Open it, then come back here and continue.'**
  String verifyEmailSentTo({required String email});

  /// Email verification screen, when the address is not known.
  ///
  /// In en, this message translates to:
  /// **'We sent a link to your email address. Open it, then come back here and continue.'**
  String get verifyEmailSent;

  /// Button that checks whether the email address is now verified.
  ///
  /// In en, this message translates to:
  /// **'I\'ve opened the link'**
  String get verifyEmailContinue;

  /// Button that sends the verification email again.
  ///
  /// In en, this message translates to:
  /// **'Send the email again'**
  String get verifyEmailResend;

  /// Confirmation after sending the verification email again.
  ///
  /// In en, this message translates to:
  /// **'We sent the email again. It can take a few minutes to arrive.'**
  String get verifyEmailResent;

  /// Shown when the person continues before opening the link.
  ///
  /// In en, this message translates to:
  /// **'Your email address is not confirmed yet. Open the link in the email first.'**
  String get verifyEmailNotYet;

  /// Heading of the password reset screen.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get resetPasswordTitle;

  /// Explains the password reset screen.
  ///
  /// In en, this message translates to:
  /// **'Enter the email address you sign in with. If it has a sign-in, we will send it a link to choose a new password.'**
  String get resetPasswordBody;

  /// Button that requests the password reset email.
  ///
  /// In en, this message translates to:
  /// **'Send the link'**
  String get resetPasswordSubmit;

  /// Shown after a reset request. Deliberately does not say whether the address has a sign-in.
  ///
  /// In en, this message translates to:
  /// **'If this address has a sign-in, we have sent a link to it. Check your email.'**
  String get resetPasswordSent;

  /// Link from the password reset screen to sign-in.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get resetPasswordBackToSignIn;

  /// Heading above the privacy notice and terms of use before an account is created.
  ///
  /// In en, this message translates to:
  /// **'Documents to accept'**
  String get documentsHeading;

  /// Version number of a document such as the privacy notice.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String documentsVersion({required String version});

  /// Marks a document text that is a placeholder, not the clinic's real legal text. Keep in capitals in every language.
  ///
  /// In en, this message translates to:
  /// **'NOT LEGAL TEXT'**
  String get documentsPlaceholderTitle;

  /// Explains the NOT LEGAL TEXT marker.
  ///
  /// In en, this message translates to:
  /// **'This is a placeholder for development and testing. The clinic\'s real document will replace it.'**
  String get documentsPlaceholderBody;

  /// Checkbox that accepts all documents shown above it.
  ///
  /// In en, this message translates to:
  /// **'I have read and accept these documents.'**
  String get documentsAccept;

  /// Shown when the documents changed while the person was reading them.
  ///
  /// In en, this message translates to:
  /// **'The documents have just been updated. Please read them again.'**
  String get documentsChanged;

  /// Heading of the parent registration form, after the email address is verified.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get registerTitle;

  /// Explains the parent registration form.
  ///
  /// In en, this message translates to:
  /// **'The clinic uses these details to contact you about your child\'s care.'**
  String get registerBody;

  /// Label of the parent's full name field.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get registerFullNameLabel;

  /// Helper text under the parent's mobile number field.
  ///
  /// In en, this message translates to:
  /// **'With the country code: for India, +91 and the 10-digit number. You will confirm it with a code before your first booking.'**
  String get registerPhoneHelper;

  /// Button that creates the parent account.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get registerSubmit;

  /// Note on the parent registration form for staff who reached it without their invitation link.
  ///
  /// In en, this message translates to:
  /// **'Invited as clinic staff? Open the link in your invitation instead.'**
  String get registerStaffNote;

  /// The API answered registration_unavailable.
  ///
  /// In en, this message translates to:
  /// **'Registration is not open yet: the clinic has not published its documents.'**
  String get registerUnavailable;

  /// The API answered email_in_use.
  ///
  /// In en, this message translates to:
  /// **'This email address already belongs to an account. Sign out, then sign in with that account.'**
  String get registerEmailInUse;

  /// Heading of the screen a staff invitation link opens.
  ///
  /// In en, this message translates to:
  /// **'Join CIMHANS Care'**
  String get invitationTitle;

  /// Explains a staff invitation to someone who is not signed in.
  ///
  /// In en, this message translates to:
  /// **'You have been invited to join CIMHANS Care as clinic staff. Create your sign-in with the email address the invitation was sent to, or sign in if you already have one.'**
  String get invitationBody;

  /// Invitation screen: button to create a sign-in.
  ///
  /// In en, this message translates to:
  /// **'Create sign-in'**
  String get invitationCreateSignIn;

  /// Invitation screen: button to sign in with an existing sign-in.
  ///
  /// In en, this message translates to:
  /// **'I already have a sign-in'**
  String get invitationSignIn;

  /// Invitation screen, signed in with a verified email address.
  ///
  /// In en, this message translates to:
  /// **'Accept the documents below to finish setting up your staff account.'**
  String get invitationAcceptBody;

  /// Button that accepts the staff invitation and creates the account.
  ///
  /// In en, this message translates to:
  /// **'Accept invitation'**
  String get invitationAccept;

  /// The API answered invitation_invalid.
  ///
  /// In en, this message translates to:
  /// **'This invitation link is no longer valid. It may have expired or already been used. Ask the clinic for a new invitation.'**
  String get invitationInvalid;

  /// The API answered invitation_email_mismatch.
  ///
  /// In en, this message translates to:
  /// **'This invitation was sent to a different email address. Sign out, then sign in with that address.'**
  String get invitationEmailMismatch;

  /// The invitation screen was opened without the token from the link.
  ///
  /// In en, this message translates to:
  /// **'This link is incomplete. Open the link in your invitation email again.'**
  String get invitationMissingToken;

  /// Heading of the second factor set-up screen for staff.
  ///
  /// In en, this message translates to:
  /// **'Add a second step to signing in'**
  String get secondFactorTitle;

  /// Explains why staff set up a second factor.
  ///
  /// In en, this message translates to:
  /// **'Staff accounts need a code sent by text message each time they sign in. Enter the mobile number that should receive it.'**
  String get secondFactorBody;

  /// Button that sends a code by text message to the entered number.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get secondFactorSendCode;

  /// Second factor set-up, after the code was sent. The placeholder is the number the person entered.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code we sent to {phone}.'**
  String secondFactorCodeSentTo({required String phone});

  /// Button that checks the code and finishes the second factor set-up.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get secondFactorConfirm;

  /// Button that goes back to entering the mobile number.
  ///
  /// In en, this message translates to:
  /// **'Use another number'**
  String get secondFactorOtherNumber;

  /// Parent's optional second factor set-up, opened from Settings: what it does.
  ///
  /// In en, this message translates to:
  /// **'Each time you sign in, a code will also be sent by text message to this number, so that your password alone does not open your account. Enter the mobile number that should receive it.'**
  String get secondFactorOptionalBody;

  /// Heading of the screen that shows new versions of documents to accept.
  ///
  /// In en, this message translates to:
  /// **'Updated documents'**
  String get consentsTitle;

  /// Explains the consent review screen.
  ///
  /// In en, this message translates to:
  /// **'The clinic has published new versions of these documents. Read and accept them to continue.'**
  String get consentsBody;

  /// Button that accepts the updated documents.
  ///
  /// In en, this message translates to:
  /// **'Accept and continue'**
  String get consentsSubmit;

  /// Shown while the app finds out who is signed in.
  ///
  /// In en, this message translates to:
  /// **'Signing you in…'**
  String get loadingSignIn;

  /// Heading when the account could not be loaded after signing in.
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t open your account'**
  String get sessionErrorTitle;

  /// The API answered account_inactive.
  ///
  /// In en, this message translates to:
  /// **'This account is not active. Please contact the clinic.'**
  String get sessionErrorInactive;

  /// Settings: who is signed in. The placeholder is the account's full name.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {name}'**
  String settingsSignedInAs({required String name});

  /// Settings: button that ends every sign-in of this account (AUTH-07).
  ///
  /// In en, this message translates to:
  /// **'Sign out of all devices'**
  String get settingsSignOutEverywhere;

  /// Settings: explains signing out of all devices.
  ///
  /// In en, this message translates to:
  /// **'Ends your sign-in on every phone and computer, including this one.'**
  String get settingsSignOutEverywhereHelp;

  /// Title of the confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Sign out of all devices?'**
  String get settingsSignOutEverywhereTitle;

  /// Confirmation dialog: names the consequence.
  ///
  /// In en, this message translates to:
  /// **'You will need to sign in again on every device, including this one.'**
  String get settingsSignOutEverywhereMessage;

  /// Confirm button of the dialog.
  ///
  /// In en, this message translates to:
  /// **'Sign out everywhere'**
  String get settingsSignOutEverywhereConfirm;

  /// Settings: note that more settings come later.
  ///
  /// In en, this message translates to:
  /// **'Other settings will be added in a later version of the app.'**
  String get settingsLater;

  /// Settings: heading of the section about the code sent by text message at sign-in.
  ///
  /// In en, this message translates to:
  /// **'Second step at sign-in'**
  String get settingsSecondFactorHeading;

  /// Settings: the account has a second factor. The placeholder is the last four digits of the number.
  ///
  /// In en, this message translates to:
  /// **'Each sign-in also needs a code sent by text message to the number ending in {ending}.'**
  String settingsSecondFactorOn({required String ending});

  /// Settings: a parent account without a second factor.
  ///
  /// In en, this message translates to:
  /// **'You sign in with your password only. You can add a code sent by text message to each sign-in.'**
  String get settingsSecondFactorOff;

  /// Settings: note for staff, who cannot remove their second factor.
  ///
  /// In en, this message translates to:
  /// **'Staff accounts always need this second step.'**
  String get settingsSecondFactorStaff;

  /// Settings: button that opens the second factor set-up (parents).
  ///
  /// In en, this message translates to:
  /// **'Add a second step'**
  String get settingsSecondFactorAdd;

  /// Settings: button that removes the second factor (parents).
  ///
  /// In en, this message translates to:
  /// **'Remove the second step'**
  String get settingsSecondFactorRemove;

  /// Title of the dialog that confirms removing the second factor.
  ///
  /// In en, this message translates to:
  /// **'Remove the second step?'**
  String get settingsSecondFactorRemoveTitle;

  /// Message of the dialog that confirms removing the second factor.
  ///
  /// In en, this message translates to:
  /// **'Your password alone will then open your account. You may have to sign in again.'**
  String get settingsSecondFactorRemoveMessage;

  /// Confirm button of the dialog.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get settingsSecondFactorRemoveConfirm;

  /// Settings: heading of the section about privacy requests (AUTH-13).
  ///
  /// In en, this message translates to:
  /// **'Privacy and data'**
  String get settingsPrivacyHeading;

  /// Settings: what privacy requests are for.
  ///
  /// In en, this message translates to:
  /// **'Ask the clinic for a copy of your information or a correction, to delete your account or to withdraw a consent, or make a complaint.'**
  String get settingsPrivacyBody;

  /// Settings: button that opens the privacy requests.
  ///
  /// In en, this message translates to:
  /// **'Privacy requests'**
  String get settingsPrivacyRequests;

  /// Privacy requests: link back to Settings.
  ///
  /// In en, this message translates to:
  /// **'Back to Settings'**
  String get privacyRequestsBackToSettings;

  /// Heading of the privacy requests screen.
  ///
  /// In en, this message translates to:
  /// **'Privacy requests'**
  String get privacyRequestsTitle;

  /// Privacy requests: what the screen is for.
  ///
  /// In en, this message translates to:
  /// **'Requests to the clinic about the personal information CIMHANS Care holds about you. Each one is recorded with a reference, and its status is shown here.'**
  String get privacyRequestsIntro;

  /// Placeholder until CIMHANS confirms how privacy requests are handled (decision D10). Keep the NOT LEGAL TEXT marker until the clinic supplies its wording.
  ///
  /// In en, this message translates to:
  /// **'NOT LEGAL TEXT. The clinic has not yet confirmed how it handles these requests or how long they take. Until it has, the app promises no response time.'**
  String get privacyRequestsHandlingPlaceholder;

  /// Privacy requests: button that opens the form for a new request.
  ///
  /// In en, this message translates to:
  /// **'New request'**
  String get privacyRequestsNew;

  /// Privacy requests: heading of the list of the person's requests.
  ///
  /// In en, this message translates to:
  /// **'Your requests'**
  String get privacyRequestsHistoryHeading;

  /// Privacy requests: the list is empty.
  ///
  /// In en, this message translates to:
  /// **'You have not sent any privacy requests.'**
  String get privacyRequestsEmpty;

  /// Privacy requests: loads the next page of older requests.
  ///
  /// In en, this message translates to:
  /// **'Show earlier requests'**
  String get privacyRequestsLoadMore;

  /// Privacy request: when it was sent. The placeholder is a date and time in Asia/Kolkata.
  ///
  /// In en, this message translates to:
  /// **'Sent {date}'**
  String privacyRequestSentAt({required String date});

  /// Privacy request: when the clinic closed it. The placeholder is a date and time in Asia/Kolkata.
  ///
  /// In en, this message translates to:
  /// **'Closed {date}'**
  String privacyRequestClosedAt({required String date});

  /// Privacy request: its id, to quote to the clinic.
  ///
  /// In en, this message translates to:
  /// **'Reference: {reference}'**
  String privacyRequestReference({required String reference});

  /// Privacy request: button that copies its reference to the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Copy reference'**
  String get privacyRequestCopyReference;

  /// Privacy request: short message after the reference was copied to the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Reference copied'**
  String get privacyRequestReferenceCopied;

  /// Privacy request: short message when the browser or device refused to copy the reference.
  ///
  /// In en, this message translates to:
  /// **'The reference could not be copied. It is shown on the request.'**
  String get privacyRequestReferenceNotCopied;

  /// Kind of privacy request: access to one's data.
  ///
  /// In en, this message translates to:
  /// **'A copy of my information'**
  String get privacyKindAccess;

  /// Kind of privacy request: correction.
  ///
  /// In en, this message translates to:
  /// **'Correct my information'**
  String get privacyKindCorrection;

  /// Kind of privacy request: erasure (not offered in the form, but may be listed).
  ///
  /// In en, this message translates to:
  /// **'Erase my information'**
  String get privacyKindErasure;

  /// Kind of privacy request: account deletion.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get privacyKindAccountDeletion;

  /// Kind of privacy request: withdrawing a consent.
  ///
  /// In en, this message translates to:
  /// **'Withdraw a consent'**
  String get privacyKindConsentWithdrawal;

  /// Kind of privacy request: a grievance about how personal data is handled.
  ///
  /// In en, this message translates to:
  /// **'A complaint'**
  String get privacyKindGrievance;

  /// Kind of privacy request: nominating a person to act for the user (not offered in the form, but may be listed).
  ///
  /// In en, this message translates to:
  /// **'Nominate someone'**
  String get privacyKindNomination;

  /// Privacy request form: what the access kind asks for.
  ///
  /// In en, this message translates to:
  /// **'Ask for the personal information the app holds about you.'**
  String get privacyKindAccessHelp;

  /// Privacy request form: what the correction kind asks for.
  ///
  /// In en, this message translates to:
  /// **'Say what is wrong and what it should be.'**
  String get privacyKindCorrectionHelp;

  /// Privacy request form: what the account deletion kind asks for. Nothing is deleted automatically.
  ///
  /// In en, this message translates to:
  /// **'Ask the clinic to close your account. It stays open until the clinic has handled the request.'**
  String get privacyKindAccountDeletionHelp;

  /// Privacy request form: what the consent withdrawal kind asks for.
  ///
  /// In en, this message translates to:
  /// **'Say which consent you withdraw.'**
  String get privacyKindConsentWithdrawalHelp;

  /// Privacy request form: what the complaint kind is about.
  ///
  /// In en, this message translates to:
  /// **'About how your personal information is handled.'**
  String get privacyKindGrievanceHelp;

  /// Status of a privacy request: sent, not yet reviewed.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get privacyStatusSubmitted;

  /// Status of a privacy request: the clinic is reviewing it.
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get privacyStatusInReview;

  /// Status of a privacy request: done.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get privacyStatusCompleted;

  /// Status of a privacy request: the clinic declined it.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get privacyStatusRejected;

  /// Status of a privacy request: withdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get privacyStatusWithdrawn;

  /// Heading of the form for a new privacy request.
  ///
  /// In en, this message translates to:
  /// **'New privacy request'**
  String get privacyRequestNewTitle;

  /// Privacy request form: heading of the choice of kind.
  ///
  /// In en, this message translates to:
  /// **'What would you like to ask for?'**
  String get privacyRequestKindLabel;

  /// Privacy request form: label of the details field.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get privacyRequestDetailsLabel;

  /// Privacy request form: helper text of the details field. Administrators must not receive clinical content.
  ///
  /// In en, this message translates to:
  /// **'Up to {max} characters. Please leave out health and therapy details: clinic administrators read these requests.'**
  String privacyRequestDetailsHelp({required int max});

  /// Privacy request form: submit button (also the confirm button of the deletion dialog).
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get privacyRequestSubmit;

  /// Privacy request form: no kind was chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose what you would like to ask for.'**
  String get validationPrivacyRequestKind;

  /// Privacy request form: the details are too long.
  ///
  /// In en, this message translates to:
  /// **'Use at most {max} characters.'**
  String validationPrivacyRequestDetailsTooLong({required int max});

  /// Title of the dialog that confirms an account deletion request.
  ///
  /// In en, this message translates to:
  /// **'Ask to delete your account?'**
  String get privacyRequestDeleteTitle;

  /// Message of the dialog that confirms an account deletion request.
  ///
  /// In en, this message translates to:
  /// **'This sends a request to the clinic. Nothing is deleted now, and your account stays open until the clinic has handled the request.'**
  String get privacyRequestDeleteMessage;

  /// Heading after a privacy request was sent.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get privacyRequestSentTitle;

  /// Shown after a privacy request was sent.
  ///
  /// In en, this message translates to:
  /// **'Your request is recorded. Its status is shown under Privacy requests.'**
  String get privacyRequestSentBody;

  /// After sending: button back to the list of requests.
  ///
  /// In en, this message translates to:
  /// **'Back to privacy requests'**
  String get privacyRequestBackToList;

  /// Button that loads a dashboard again.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get actionRefresh;

  /// Heading of every account type's first screen.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String dashboardGreeting({required String name});

  /// Heading of the first screen when the account has no name.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get dashboardGreetingNoName;

  /// A time range, for example of an appointment.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String dashboardTimeRange({required String start, required String end});

  /// An appointment's day and time range in clinic time.
  ///
  /// In en, this message translates to:
  /// **'{day}, {start} – {end}'**
  String dashboardDayTimeRange({
    required String day,
    required String start,
    required String end,
  });

  /// A range of days, for example this week.
  ///
  /// In en, this message translates to:
  /// **'{start} – {end}'**
  String dashboardDateRange({required String start, required String end});

  /// Marks clinic information that CIMHANS has not confirmed yet (development values).
  ///
  /// In en, this message translates to:
  /// **'Not yet confirmed by CIMHANS'**
  String get dashboardNotConfirmed;

  /// Appointment status: requested, not yet confirmed by the clinic.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the clinic to confirm'**
  String get appointmentStatusPending;

  /// Appointment status.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get appointmentStatusConfirmed;

  /// Appointment status.
  ///
  /// In en, this message translates to:
  /// **'Checked in'**
  String get appointmentStatusCheckedIn;

  /// Appointment status: the session is under way.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get appointmentStatusInProgress;

  /// Appointment status.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get appointmentStatusCompleted;

  /// Appointment status.
  ///
  /// In en, this message translates to:
  /// **'Rescheduled'**
  String get appointmentStatusRescheduled;

  /// Appointment status.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get appointmentStatusCancelled;

  /// Appointment status: the patient did not come.
  ///
  /// In en, this message translates to:
  /// **'Did not attend'**
  String get appointmentStatusNoShow;

  /// How an appointment takes place: at the clinic.
  ///
  /// In en, this message translates to:
  /// **'In person'**
  String get consultationModeInPerson;

  /// How an appointment takes place: by video.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get consultationModeOnline;

  /// Dashboard section with the clinic's announcements.
  ///
  /// In en, this message translates to:
  /// **'Clinic announcements'**
  String get announcementsHeading;

  /// No current announcements.
  ///
  /// In en, this message translates to:
  /// **'Announcements from the clinic appear here.'**
  String get announcementsNone;

  /// When an announcement was published.
  ///
  /// In en, this message translates to:
  /// **'Published {date}'**
  String announcementPublished({required String date});

  /// The announcements request failed; the rest of the screen still works.
  ///
  /// In en, this message translates to:
  /// **'Announcements could not be loaded.'**
  String get announcementsUnavailable;

  /// Label of the choice of child on Home (parents with several children).
  ///
  /// In en, this message translates to:
  /// **'Showing'**
  String get parentChildChoice;

  /// Shown for a child whose link to the parent the clinic has not verified yet.
  ///
  /// In en, this message translates to:
  /// **'{name}: the clinic has not verified your relationship yet. Their details appear here once it has.'**
  String parentChildPending({required String name});

  /// Home when the parent has no verified child yet.
  ///
  /// In en, this message translates to:
  /// **'Your child\'s details appear here once the clinic has linked them to your account and verified your relationship.'**
  String get parentNoVerifiedChild;

  /// Home section heading.
  ///
  /// In en, this message translates to:
  /// **'Next appointment'**
  String get parentNextAppointmentHeading;

  /// Home: no upcoming appointment.
  ///
  /// In en, this message translates to:
  /// **'No appointment is booked.'**
  String get parentNextAppointmentNone;

  /// Home: the service and therapist of the next appointment.
  ///
  /// In en, this message translates to:
  /// **'{service} with {therapist}'**
  String parentAppointmentWith({
    required String service,
    required String therapist,
  });

  /// Home section heading: activities due today.
  ///
  /// In en, this message translates to:
  /// **'Due today'**
  String get parentDueTodayHeading;

  /// Home: no activity due today.
  ///
  /// In en, this message translates to:
  /// **'Nothing is due today.'**
  String get parentDueTodayNone;

  /// Home: when an activity is due today.
  ///
  /// In en, this message translates to:
  /// **'Due {time}'**
  String parentDueAt({required String time});

  /// Home section heading. Counts of activities, never a measure of progress.
  ///
  /// In en, this message translates to:
  /// **'Activities this week'**
  String get parentActivitiesHeading;

  /// Home: activities to do this week (a count, not a score).
  ///
  /// In en, this message translates to:
  /// **'{count} to do'**
  String parentActivitiesToDo({required int count});

  /// Home: activities sent and waiting for the therapist's feedback (a count, not a score).
  ///
  /// In en, this message translates to:
  /// **'{count} waiting for feedback'**
  String parentActivitiesWaiting({required int count});

  /// Home: activities done this week (a count, not a score).
  ///
  /// In en, this message translates to:
  /// **'{count} done'**
  String parentActivitiesDone({required int count});

  /// Home section heading: the care team's latest feedback.
  ///
  /// In en, this message translates to:
  /// **'Recent feedback'**
  String get parentFeedbackHeading;

  /// Home: no feedback yet.
  ///
  /// In en, this message translates to:
  /// **'Feedback from the care team on your activities appears here.'**
  String get parentFeedbackNone;

  /// Home: kind, author and date of a feedback item.
  ///
  /// In en, this message translates to:
  /// **'{kind} · {author} · {date}'**
  String parentFeedbackByline({
    required String kind,
    required String author,
    required String date,
  });

  /// Kind of feedback on an activity.
  ///
  /// In en, this message translates to:
  /// **'Acknowledged'**
  String get feedbackKindAcknowledgement;

  /// Kind of feedback on an activity.
  ///
  /// In en, this message translates to:
  /// **'Asked for changes'**
  String get feedbackKindRevisionRequest;

  /// Kind of feedback on an activity.
  ///
  /// In en, this message translates to:
  /// **'Asked a question'**
  String get feedbackKindClarificationRequest;

  /// Kind of feedback on an activity.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get feedbackKindComment;

  /// Home section heading: the child's therapists.
  ///
  /// In en, this message translates to:
  /// **'Care team'**
  String get parentCareTeamHeading;

  /// Home: no care team yet.
  ///
  /// In en, this message translates to:
  /// **'The clinic assigns your child\'s care team.'**
  String get parentCareTeamNone;

  /// Home: a care team member's designation and service.
  ///
  /// In en, this message translates to:
  /// **'{designation}, {service}'**
  String parentCareTeamRole({
    required String designation,
    required String service,
  });

  /// Home: link to the support screen with the urgent-help numbers.
  ///
  /// In en, this message translates to:
  /// **'Need urgent help?'**
  String get parentUrgentHelp;

  /// Therapist Today: clinical access not approved yet.
  ///
  /// In en, this message translates to:
  /// **'Your clinical access is waiting for approval. Patient information appears here once it is approved.'**
  String get therapistAccessPending;

  /// Therapist Today: clinical access withdrawn.
  ///
  /// In en, this message translates to:
  /// **'Your clinical access is not active, so patient information is not shown. Please speak to the clinic administration.'**
  String get therapistAccessRevoked;

  /// Count tile and section heading.
  ///
  /// In en, this message translates to:
  /// **'Assigned patients'**
  String get therapistAssignedPatients;

  /// Count tile: home activities assigned and not finished.
  ///
  /// In en, this message translates to:
  /// **'Active home activities'**
  String get therapistActiveTasks;

  /// Count tile and section heading.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your review'**
  String get therapistAwaitingReview;

  /// Therapist Today section heading.
  ///
  /// In en, this message translates to:
  /// **'Today\'s appointments'**
  String get therapistScheduleHeading;

  /// Therapist Today: no appointments today.
  ///
  /// In en, this message translates to:
  /// **'No appointments today.'**
  String get therapistScheduleNone;

  /// Therapist Today section heading.
  ///
  /// In en, this message translates to:
  /// **'Next seven days'**
  String get therapistUpcomingHeading;

  /// Therapist Today: nothing upcoming.
  ///
  /// In en, this message translates to:
  /// **'No appointments in the next seven days.'**
  String get therapistUpcomingNone;

  /// Therapist Today: review queue empty.
  ///
  /// In en, this message translates to:
  /// **'No submissions are waiting for your review.'**
  String get therapistReviewNone;

  /// Therapist Today section heading.
  ///
  /// In en, this message translates to:
  /// **'Recent submissions'**
  String get therapistRecentHeading;

  /// Therapist Today: no submissions yet.
  ///
  /// In en, this message translates to:
  /// **'Submissions from families appear here.'**
  String get therapistRecentNone;

  /// Therapist Today: patient and time of a submission.
  ///
  /// In en, this message translates to:
  /// **'{patient} · sent {date}'**
  String therapistSubmittedBy({required String patient, required String date});

  /// Therapist Today: no assigned patients.
  ///
  /// In en, this message translates to:
  /// **'No patients are assigned to you yet.'**
  String get therapistPatientsNone;

  /// Therapist Today: a patient's clinic number.
  ///
  /// In en, this message translates to:
  /// **'Patient number {number}'**
  String therapistPatientNumber({required String number});

  /// Therapist Today: only part of a long list is shown.
  ///
  /// In en, this message translates to:
  /// **'{shown} of {total} shown'**
  String therapistPatientsShown({required int shown, required int total});

  /// Heading of the admin's first screen.
  ///
  /// In en, this message translates to:
  /// **'Clinic overview'**
  String get adminOverviewTitle;

  /// Admin overview for a role without any of its sections.
  ///
  /// In en, this message translates to:
  /// **'Nothing on this overview applies to your role.'**
  String get adminNothingToShow;

  /// Admin overview section heading.
  ///
  /// In en, this message translates to:
  /// **'Patients'**
  String get adminPatientsHeading;

  /// Count tile: patients registered with the clinic.
  ///
  /// In en, this message translates to:
  /// **'Registered'**
  String get adminPatientsRegistered;

  /// Count tile: active patients.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminPatientsActive;

  /// Count tile: patients registered by families, not yet admitted.
  ///
  /// In en, this message translates to:
  /// **'Prospective'**
  String get adminPatientsProspective;

  /// Admin overview section heading.
  ///
  /// In en, this message translates to:
  /// **'Employees'**
  String get adminEmployeesHeading;

  /// Count tile: active employees.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminEmployeesActive;

  /// Count tile: employees on leave.
  ///
  /// In en, this message translates to:
  /// **'On leave'**
  String get adminEmployeesOnLeave;

  /// Count tile.
  ///
  /// In en, this message translates to:
  /// **'Therapists with clinical access'**
  String get adminTherapistsWithAccess;

  /// Admin overview section heading.
  ///
  /// In en, this message translates to:
  /// **'Appointments'**
  String get adminAppointmentsHeading;

  /// Count tile: appointments scheduled today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get adminAppointmentsToday;

  /// Count tile: appointments this week.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get adminAppointmentsWeek;

  /// Admin overview: today's appointments by outcome (counts).
  ///
  /// In en, this message translates to:
  /// **'Today: {completed} completed · {noShow} did not attend · {cancelled} cancelled'**
  String adminTodayBreakdown({
    required int completed,
    required int noShow,
    required int cancelled,
  });

  /// Admin overview section heading (totals only).
  ///
  /// In en, this message translates to:
  /// **'Home activities'**
  String get adminTherapyHeading;

  /// Count tile: home activities assigned and not finished.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get adminTherapyActive;

  /// Count tile.
  ///
  /// In en, this message translates to:
  /// **'Waiting for review'**
  String get adminTherapyAwaitingReview;

  /// Count tile: activity occurrences past their due date.
  ///
  /// In en, this message translates to:
  /// **'Past due'**
  String get adminTherapyOverdue;

  /// Admin overview section heading: work queues.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get adminQueuesHeading;

  /// Admin work queue.
  ///
  /// In en, this message translates to:
  /// **'Booking requests'**
  String get queueBookingRequests;

  /// Admin work queue.
  ///
  /// In en, this message translates to:
  /// **'Guardian verifications'**
  String get queueGuardianVerifications;

  /// Admin work queue (administrative and technical).
  ///
  /// In en, this message translates to:
  /// **'Escalations'**
  String get queueEscalations;

  /// Admin work queue.
  ///
  /// In en, this message translates to:
  /// **'Privacy requests'**
  String get queuePrivacyRequests;

  /// Admin work queue.
  ///
  /// In en, this message translates to:
  /// **'Open staff invitations'**
  String get queueInvitations;

  /// Heading of the weekly appointment chart.
  ///
  /// In en, this message translates to:
  /// **'This week, Monday to Sunday'**
  String get chartWeekTitle;

  /// Chart legend and table column: confirmed appointments.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get chartConfirmed;

  /// Chart legend and table column: cancelled appointments.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get chartCancelled;

  /// Table column of the weekly appointment table.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get chartDay;

  /// Switches the weekly chart to a table.
  ///
  /// In en, this message translates to:
  /// **'Show as table'**
  String get chartShowTable;

  /// Switches the weekly table back to the chart.
  ///
  /// In en, this message translates to:
  /// **'Show as chart'**
  String get chartShowChart;

  /// Screen-reader label and tooltip of one day in the weekly chart.
  ///
  /// In en, this message translates to:
  /// **'{day}: {confirmed} confirmed, {cancelled} cancelled'**
  String chartDaySummary({
    required String day,
    required int confirmed,
    required int cancelled,
  });

  /// The weekly chart has no appointments.
  ///
  /// In en, this message translates to:
  /// **'No appointments this week yet.'**
  String get chartNoAppointments;

  /// Support screen section heading: urgent-help numbers.
  ///
  /// In en, this message translates to:
  /// **'Urgent help'**
  String get supportUrgentHeading;

  /// Support screen when the clinic has not configured urgent-help numbers.
  ///
  /// In en, this message translates to:
  /// **'Urgent-help numbers have not been set up yet.'**
  String get supportUrgentNone;

  /// Support screen section heading: clinic contact details.
  ///
  /// In en, this message translates to:
  /// **'Clinic'**
  String get supportClinicHeading;

  /// Support screen label.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get supportAddress;

  /// Support screen label.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get supportPhone;

  /// Support screen label.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get supportEmail;

  /// Support screen label.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get supportWebsite;

  /// Support screen label.
  ///
  /// In en, this message translates to:
  /// **'Opening hours'**
  String get supportHours;

  /// Support screen: the clinic is closed that day.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get supportClosed;

  /// Support screen: the time zone of the opening hours.
  ///
  /// In en, this message translates to:
  /// **'Times are India Standard Time.'**
  String get supportTimezone;

  /// Support screen label: in person, online.
  ///
  /// In en, this message translates to:
  /// **'Appointments'**
  String get supportConsultations;

  /// Support screen label: languages the clinic works in.
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get supportLanguages;

  /// Support screen when no clinic branch is configured.
  ///
  /// In en, this message translates to:
  /// **'The clinic\'s contact details are not available yet.'**
  String get supportNoBranch;

  /// Support screen when the clinic information could not be loaded. Keeps the emergency notice visible.
  ///
  /// In en, this message translates to:
  /// **'This app is not monitored for emergencies. The clinic\'s contact details and urgent-help numbers could not be loaded.'**
  String get supportUnavailable;

  /// Language name.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Language name.
  ///
  /// In en, this message translates to:
  /// **'Telugu'**
  String get languageTelugu;

  /// Language name.
  ///
  /// In en, this message translates to:
  /// **'Hindi'**
  String get languageHindi;

  /// Sign-in screen after a staff web session was signed out for inactivity.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{You were signed out after 1 minute without activity. Please sign in again.} other{You were signed out after {minutes} minutes without activity. Please sign in again.}}'**
  String signInIdleEnded({required int minutes});

  /// A protected change needs a recent sign-in.
  ///
  /// In en, this message translates to:
  /// **'For your security, sign in again to continue.'**
  String get problemReauthenticate;

  /// An update was based on an older version of the record (412/428).
  ///
  /// In en, this message translates to:
  /// **'Someone changed this record meanwhile. Reload it and make the change again.'**
  String get problemStale;

  /// The API refused a duplicate (409 already_exists).
  ///
  /// In en, this message translates to:
  /// **'A record with these details already exists.'**
  String get problemAlreadyExists;

  /// Activating or readmitting a minor without a verified guardian.
  ///
  /// In en, this message translates to:
  /// **'A patient under 18 needs a verified guardian first.'**
  String get problemVerifiedGuardianRequired;

  /// Discharging a patient who still has active assignments.
  ///
  /// In en, this message translates to:
  /// **'End the patient\'s therapist assignments first.'**
  String get problemActiveAssignments;

  /// An audit export over the limit.
  ///
  /// In en, this message translates to:
  /// **'Too many entries to export at once (at most 5,000). Narrow the filters.'**
  String get problemExportTooLarge;

  /// The API answered 403 forbidden.
  ///
  /// In en, this message translates to:
  /// **'Your account cannot do this.'**
  String get problemForbidden;

  /// The API answered 404 for a change.
  ///
  /// In en, this message translates to:
  /// **'This record was not found.'**
  String get problemNotFound;

  /// The API answered 403 approval_required.
  ///
  /// In en, this message translates to:
  /// **'This needs another authorised person.'**
  String get problemApprovalRequired;

  /// A problem message followed by the API's reasons for the fields it refused.
  ///
  /// In en, this message translates to:
  /// **'{message} ({reasons})'**
  String problemWithReasons({required String message, required String reasons});

  /// Button under a list that loads the next page.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get listShowMore;

  /// Filter choice that does not restrict the list.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get filterAny;

  /// Title of the dialog shown when a protected change needs a recent sign-in.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to continue'**
  String get stepUpTitle;

  /// Explains the step-up rule for protected changes.
  ///
  /// In en, this message translates to:
  /// **'This change needs a sign-in within the last 5 minutes. Sign in again, then make the change again.'**
  String get stepUpMessage;

  /// Signs out so that the person can sign in again.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get stepUpSignIn;

  /// Label of the reason field in confirmation dialogs.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reasonLabel;

  /// Validation message of a reason field.
  ///
  /// In en, this message translates to:
  /// **'Write between {min} and {max} characters.'**
  String reasonLength({required int min, required int max});

  /// A date field without a date yet.
  ///
  /// In en, this message translates to:
  /// **'Not chosen'**
  String get dateNotChosen;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Mother'**
  String get relationshipMother;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Father'**
  String get relationshipFather;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Legal guardian'**
  String get relationshipLegalGuardian;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Grandparent'**
  String get relationshipGrandparent;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Sibling'**
  String get relationshipSibling;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Other family member'**
  String get relationshipOtherFamily;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Caregiver'**
  String get relationshipCaregiver;

  /// Guardian relationship.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get relationshipOther;

  /// Patient status: registered, not yet in care.
  ///
  /// In en, this message translates to:
  /// **'Prospective'**
  String get patientStatusProspective;

  /// Patient status: in care.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get patientStatusActive;

  /// Patient status: care paused.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get patientStatusOnHold;

  /// Patient status: care ended.
  ///
  /// In en, this message translates to:
  /// **'Discharged'**
  String get patientStatusDischarged;

  /// Patient status: record closed.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get patientStatusArchived;

  /// Role of a therapist assignment.
  ///
  /// In en, this message translates to:
  /// **'Primary therapist'**
  String get assignmentRolePrimary;

  /// Role of a therapist assignment.
  ///
  /// In en, this message translates to:
  /// **'Secondary therapist'**
  String get assignmentRoleSecondary;

  /// Role of a therapist assignment.
  ///
  /// In en, this message translates to:
  /// **'Assessor'**
  String get assignmentRoleAssessor;

  /// Clinic division.
  ///
  /// In en, this message translates to:
  /// **'Child Development Centre'**
  String get divisionChildDevelopment;

  /// Clinic division.
  ///
  /// In en, this message translates to:
  /// **'Psychology and Memory Clinic'**
  String get divisionPsychologyMemory;

  /// Clinic division.
  ///
  /// In en, this message translates to:
  /// **'Training and Professional Development'**
  String get divisionTraining;

  /// Clinic division.
  ///
  /// In en, this message translates to:
  /// **'Research and CSR'**
  String get divisionResearch;

  /// Account status: not yet active.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get accountStatusPending;

  /// Account status.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get accountStatusActive;

  /// Account status.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get accountStatusSuspended;

  /// Account status.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get accountStatusDeactivated;

  /// A service without a published fee.
  ///
  /// In en, this message translates to:
  /// **'Fee not published'**
  String get feeNotPublished;

  /// A fee in rupees.
  ///
  /// In en, this message translates to:
  /// **'₹{amount}'**
  String feeRupees({required String amount});

  /// Heading of the parent's children list.
  ///
  /// In en, this message translates to:
  /// **'Your children'**
  String get childrenTitle;

  /// Opens the child registration form.
  ///
  /// In en, this message translates to:
  /// **'Register a child'**
  String get childrenRegister;

  /// Children list without any child.
  ///
  /// In en, this message translates to:
  /// **'No children are linked to your account yet. Register your child to start.'**
  String get childrenEmpty;

  /// A child's patient number in the list.
  ///
  /// In en, this message translates to:
  /// **'Patient number {number}'**
  String childPatientNumber({required String number});

  /// A registration waiting for verification.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the clinic to verify your relationship. The child\'s details appear once it is verified.'**
  String get childPendingGuidance;

  /// Status of a registration the clinic has not verified yet.
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification'**
  String get childLinkPending;

  /// A registration the clinic did not verify; never shows the clinic's reason.
  ///
  /// In en, this message translates to:
  /// **'The clinic could not verify this registration. Please contact the clinic, or register again with corrected details.'**
  String get childRejectedGuidance;

  /// Status of a registration the clinic did not verify.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get childLinkRejected;

  /// Registration form: missing first name.
  ///
  /// In en, this message translates to:
  /// **'Enter the child\'s first name (up to 80 characters).'**
  String get registerChildFirstNameError;

  /// A text field that is too long.
  ///
  /// In en, this message translates to:
  /// **'Up to {max} characters.'**
  String fieldTooLong({required int max});

  /// Registration form: missing date of birth.
  ///
  /// In en, this message translates to:
  /// **'Choose the date of birth.'**
  String get registerChildDateOfBirthError;

  /// Registration form: missing relationship.
  ///
  /// In en, this message translates to:
  /// **'Choose your relationship to the child.'**
  String get registerChildRelationshipError;

  /// The API refused a registration that looks like a duplicate.
  ///
  /// In en, this message translates to:
  /// **'This child may already be registered. Please contact the clinic.'**
  String get registerChildDuplicate;

  /// Heading after a child was registered.
  ///
  /// In en, this message translates to:
  /// **'Registration sent'**
  String get registerChildDoneTitle;

  /// Confirmation after a child was registered.
  ///
  /// In en, this message translates to:
  /// **'{name} is registered. The clinic will verify your relationship before the child\'s details appear in the app.'**
  String registerChildDoneMessage({required String name});

  /// Button after registering a child.
  ///
  /// In en, this message translates to:
  /// **'Back to your children'**
  String get registerChildBackToList;

  /// Heading of the child registration form.
  ///
  /// In en, this message translates to:
  /// **'Register a child'**
  String get registerChildTitle;

  /// Introduction of the child registration form.
  ///
  /// In en, this message translates to:
  /// **'Tell us about your child. The clinic verifies your relationship before you can see the child\'s records.'**
  String get registerChildIntro;

  /// Registration form field.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get registerChildFirstName;

  /// Registration form field.
  ///
  /// In en, this message translates to:
  /// **'Last name (optional)'**
  String get registerChildLastName;

  /// Registration form field.
  ///
  /// In en, this message translates to:
  /// **'Preferred name (optional)'**
  String get registerChildPreferredName;

  /// Registration form field.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get registerChildDateOfBirth;

  /// Registration form field and profile label.
  ///
  /// In en, this message translates to:
  /// **'Preferred language'**
  String get registerChildLanguage;

  /// Registration form field and profile label.
  ///
  /// In en, this message translates to:
  /// **'Your relationship to the child'**
  String get registerChildRelationship;

  /// Registration form field.
  ///
  /// In en, this message translates to:
  /// **'About the relationship (optional)'**
  String get registerChildRelationshipNote;

  /// Heading of the confirmation step of the registration.
  ///
  /// In en, this message translates to:
  /// **'Check the details'**
  String get registerChildConfirmTitle;

  /// Confirmation step of the registration.
  ///
  /// In en, this message translates to:
  /// **'Please check the details above. After you confirm, the clinic will verify your relationship.'**
  String get registerChildConfirmMessage;

  /// Sends the child registration.
  ///
  /// In en, this message translates to:
  /// **'Confirm registration'**
  String get registerChildConfirm;

  /// Returns from the confirmation step to the form.
  ///
  /// In en, this message translates to:
  /// **'Change details'**
  String get registerChildEdit;

  /// Goes from the registration form to the confirmation step.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get registerChildReview;

  /// Heading of a child's profile.
  ///
  /// In en, this message translates to:
  /// **'Child profile'**
  String get childProfileTitle;

  /// A yes/no value.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get valueYes;

  /// A yes/no value.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get valueNo;

  /// Child profile label.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get childDateOfBirth;

  /// Child profile label.
  ///
  /// In en, this message translates to:
  /// **'Patient number'**
  String get childPatientNumberLabel;

  /// Child profile label: the clinic branch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get childBranch;

  /// Child profile section about the parent's verified link.
  ///
  /// In en, this message translates to:
  /// **'Your link to this child'**
  String get childYourLink;

  /// Child profile label.
  ///
  /// In en, this message translates to:
  /// **'Primary guardian'**
  String get childPrimaryGuardian;

  /// What a guardian link allows.
  ///
  /// In en, this message translates to:
  /// **'Can book appointments'**
  String get permissionCanBook;

  /// What a guardian link allows.
  ///
  /// In en, this message translates to:
  /// **'Can view clinical reports'**
  String get permissionCanViewReports;

  /// What a guardian link allows.
  ///
  /// In en, this message translates to:
  /// **'Can message the care team'**
  String get permissionCanMessage;

  /// What a guardian link allows.
  ///
  /// In en, this message translates to:
  /// **'Can manage billing'**
  String get permissionCanManageBilling;

  /// Child profile section: the services of current assignments.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get childServices;

  /// Child profile without services.
  ///
  /// In en, this message translates to:
  /// **'No services yet.'**
  String get childServicesNone;

  /// Care team without members.
  ///
  /// In en, this message translates to:
  /// **'No therapist is assigned yet.'**
  String get careTeamNone;

  /// Child profile section.
  ///
  /// In en, this message translates to:
  /// **'Other guardians'**
  String get childOtherGuardians;

  /// Child profile without other guardians.
  ///
  /// In en, this message translates to:
  /// **'No other verified guardians.'**
  String get childOtherGuardiansNone;

  /// Care team page without a verified child.
  ///
  /// In en, this message translates to:
  /// **'Your child\'s care team appears here once the clinic has verified your child.'**
  String get careTeamNoChildren;

  /// Chooses the child whose care team is shown.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get careTeamChild;

  /// Explains the disabled entry points on the care team page.
  ///
  /// In en, this message translates to:
  /// **'Booking appointments and messaging the care team come in later updates of the app.'**
  String get careTeamLaterFeatures;

  /// Disabled entry point for booking (M05).
  ///
  /// In en, this message translates to:
  /// **'Book an appointment (coming later)'**
  String get careTeamBookLater;

  /// Disabled entry point for messaging (M07).
  ///
  /// In en, this message translates to:
  /// **'Message (coming later)'**
  String get careTeamMessageLater;

  /// Search field of the directory.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get directorySearch;

  /// Directory filter and profile label.
  ///
  /// In en, this message translates to:
  /// **'Specialisation'**
  String get directorySpecialization;

  /// Directory filter and profile label.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get directoryService;

  /// Directory filter and profile label.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get directoryLanguage;

  /// Directory without results.
  ///
  /// In en, this message translates to:
  /// **'No profiles match these filters.'**
  String get directoryEmpty;

  /// Heading of a directory profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get directoryProfileTitle;

  /// Directory profile label.
  ///
  /// In en, this message translates to:
  /// **'Experience'**
  String get directoryExperience;

  /// Years of experience.
  ///
  /// In en, this message translates to:
  /// **'{years, plural, =1{1 year} other{{years} years}}'**
  String directoryYears({required int years});

  /// Directory profile section.
  ///
  /// In en, this message translates to:
  /// **'Verified credentials'**
  String get directoryCredentials;

  /// Disabled booking button on a directory profile (M05).
  ///
  /// In en, this message translates to:
  /// **'Book an appointment'**
  String get directoryBookLater;

  /// Explains the disabled booking button.
  ///
  /// In en, this message translates to:
  /// **'Booking opens in a later update of the app.'**
  String get directoryBookLaterNote;

  /// Navigation: approval of therapists' clinical access (clinical director only).
  ///
  /// In en, this message translates to:
  /// **'Clinical access'**
  String get navClinicalAccess;

  /// My Patients: heading when the therapist's clinical access is not approved.
  ///
  /// In en, this message translates to:
  /// **'Clinical access not approved'**
  String get myPatientsNoAccessTitle;

  /// My Patients: the therapist's clinical access is pending or revoked.
  ///
  /// In en, this message translates to:
  /// **'Patients appear here once the clinical director has approved your clinical access and the clinic has assigned patients to you.'**
  String get myPatientsNoAccess;

  /// Search box of a patient list.
  ///
  /// In en, this message translates to:
  /// **'Search by name or patient number'**
  String get patientsSearch;

  /// My Patients without any patient (or none matching the search).
  ///
  /// In en, this message translates to:
  /// **'No patients to show. Patients appear here when the clinic assigns them to you.'**
  String get myPatientsEmpty;

  /// Start date of an assignment.
  ///
  /// In en, this message translates to:
  /// **'Since {date}'**
  String myPatientsSince({required String date});

  /// Heading of a patient's overview for the therapist.
  ///
  /// In en, this message translates to:
  /// **'Patient overview'**
  String get patientOverviewTitle;

  /// Label: the services the therapist provides to this patient.
  ///
  /// In en, this message translates to:
  /// **'Your services'**
  String get patientOverviewMyServices;

  /// The signed-in therapist in a patient's care team.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String patientOverviewYou({required String name});

  /// Section: the patient's verified guardians.
  ///
  /// In en, this message translates to:
  /// **'Parents and guardians'**
  String get patientOverviewGuardians;

  /// Patient overview without verified guardians.
  ///
  /// In en, this message translates to:
  /// **'No verified guardians are linked yet.'**
  String get patientOverviewNoGuardians;

  /// A guardian whose link does not allow messaging: no contact details are shown.
  ///
  /// In en, this message translates to:
  /// **'Messaging is not enabled for this guardian; contact them through the clinic.'**
  String get patientOverviewNoContact;

  /// Section listing parts of the patient record that later milestones add.
  ///
  /// In en, this message translates to:
  /// **'Coming in later versions'**
  String get patientOverviewLater;

  /// Introduction of the section of later parts.
  ///
  /// In en, this message translates to:
  /// **'These parts of the record are not in this version of the app, so nothing is shown for them yet.'**
  String get patientOverviewLaterIntro;

  /// A later part of the patient record.
  ///
  /// In en, this message translates to:
  /// **'Therapy plans and goals'**
  String get patientOverviewPlans;

  /// A later part of the patient record.
  ///
  /// In en, this message translates to:
  /// **'Home activities'**
  String get patientOverviewActivities;

  /// A later part of the patient record.
  ///
  /// In en, this message translates to:
  /// **'Activity submissions'**
  String get patientOverviewSubmissions;

  /// A later part of the patient record.
  ///
  /// In en, this message translates to:
  /// **'Session notes'**
  String get patientOverviewNotes;

  /// A part of the patient record that a later version adds.
  ///
  /// In en, this message translates to:
  /// **'Not available yet'**
  String get patientOverviewNotYet;

  /// Introduction of the clinical access page.
  ///
  /// In en, this message translates to:
  /// **'Approve a therapist\'s clinical access after their credentials have been checked. Approval lets them see the patients the clinic assigns to them. Revoking it hides those patients at once; the assignments stay until the clinic ends or transfers them.'**
  String get clinicalAccessIntro;

  /// Search box of an employee list.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get employeesSearch;

  /// Filter: status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get filterStatus;

  /// Clinical access list without entries.
  ///
  /// In en, this message translates to:
  /// **'No therapists to show.'**
  String get clinicalAccessEmpty;

  /// Clinical access state: pending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval'**
  String get clinicalAccessPending;

  /// Clinical access state: approved; also shown after approving.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get clinicalAccessApproved;

  /// Clinical access state: revoked; also shown after revoking.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get clinicalAccessRevoked;

  /// Number of a therapist's active assignments.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No active assignments} =1{1 active assignment} other{{count} active assignments}}'**
  String clinicalAccessAssignments({required int count});

  /// A therapist without an account.
  ///
  /// In en, this message translates to:
  /// **'No sign-in account yet'**
  String get clinicalAccessNoAccount;

  /// When clinical access was approved.
  ///
  /// In en, this message translates to:
  /// **'Approved on {date}'**
  String clinicalAccessApprovedOn({required String date});

  /// The signed-in director's own entry: no actions.
  ///
  /// In en, this message translates to:
  /// **'Your own clinical access is changed by another clinical director.'**
  String get clinicalAccessSelf;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Approve clinical access?'**
  String get clinicalAccessApproveTitle;

  /// Confirmation of an approval.
  ///
  /// In en, this message translates to:
  /// **'{name} will see the patients the clinic assigns to them. Approve only after their credentials have been checked.'**
  String clinicalAccessApproveMessage({required String name});

  /// Approves clinical access.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get clinicalAccessApprove;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Revoke clinical access?'**
  String get clinicalAccessRevokeTitle;

  /// Confirmation of a revocation.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{{name} will no longer see any patient.} =1{{name} will no longer see any patient. Their active assignment stays until the clinic ends or transfers it.} other{{name} will no longer see any patient. Their {count} active assignments stay until the clinic ends or transfers them.}}'**
  String clinicalAccessRevokeMessage({
    required String name,
    required int count,
  });

  /// Revokes clinical access.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get clinicalAccessRevoke;

  /// Heading of the therapist's directory profile page.
  ///
  /// In en, this message translates to:
  /// **'Professional profile'**
  String get profileTitle;

  /// Settings entry of the professional profile.
  ///
  /// In en, this message translates to:
  /// **'Your profile in the clinic\'s directory'**
  String get profileTileSubtitle;

  /// The therapist's profile is in the directory.
  ///
  /// In en, this message translates to:
  /// **'Your profile is published in the clinic\'s directory. Changes you propose appear there after an admin approves them.'**
  String get profilePublished;

  /// The therapist's profile is not in the directory.
  ///
  /// In en, this message translates to:
  /// **'Your profile is not published in the clinic\'s directory. The clinic decides when to publish it; changes you propose also need an admin\'s approval.'**
  String get profileNotPublished;

  /// Section: the approved profile.
  ///
  /// In en, this message translates to:
  /// **'Current profile'**
  String get profileCurrent;

  /// Label: the therapist's name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get profileName;

  /// Label: the therapist's designation.
  ///
  /// In en, this message translates to:
  /// **'Designation'**
  String get profileDesignation;

  /// Label: the profile text.
  ///
  /// In en, this message translates to:
  /// **'About you'**
  String get profileBio;

  /// A profile field without a value.
  ///
  /// In en, this message translates to:
  /// **'Not given'**
  String get profileEmpty;

  /// Outcome of the last proposed change.
  ///
  /// In en, this message translates to:
  /// **'Your last proposed change was approved.'**
  String get profileLastApproved;

  /// Outcome of the last proposed change, with the reviewer's note.
  ///
  /// In en, this message translates to:
  /// **'Your last proposed change was not approved. Note from the clinic: {note}'**
  String profileLastRejected({required String note});

  /// Outcome of the last proposed change, without a note.
  ///
  /// In en, this message translates to:
  /// **'Your last proposed change was not approved.'**
  String get profileLastRejectedNoNote;

  /// Section: the proposed change under review.
  ///
  /// In en, this message translates to:
  /// **'Waiting for approval (sent {date})'**
  String profilePending({required String date});

  /// Withdraws the proposed change.
  ///
  /// In en, this message translates to:
  /// **'Withdraw the proposed change'**
  String get profileWithdraw;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Withdraw the proposed change?'**
  String get profileWithdrawTitle;

  /// Confirmation of a withdrawal.
  ///
  /// In en, this message translates to:
  /// **'The clinic will no longer review it. Your current profile stays as it is.'**
  String get profileWithdrawMessage;

  /// Shown after withdrawing.
  ///
  /// In en, this message translates to:
  /// **'Proposed change withdrawn.'**
  String get profileWithdrawn;

  /// Section: form for a profile change.
  ///
  /// In en, this message translates to:
  /// **'Propose a change'**
  String get profileProposeTitle;

  /// Introduction of the profile change form.
  ///
  /// In en, this message translates to:
  /// **'Families see your changes only after an admin has approved them. Do not include personal phone numbers or email addresses.'**
  String get profileProposeIntro;

  /// Label: an employee's profile text, as clinic staff see it (the therapist's own profile says "About you").
  ///
  /// In en, this message translates to:
  /// **'Biography'**
  String get employeeBio;

  /// Label: years of experience.
  ///
  /// In en, this message translates to:
  /// **'Years of experience'**
  String get profileExperienceYears;

  /// Label: specialisations.
  ///
  /// In en, this message translates to:
  /// **'Specialisations'**
  String get profileSpecializations;

  /// Help text of the specialisations field.
  ///
  /// In en, this message translates to:
  /// **'Separate them with commas: up to 12, each 2 to 60 characters.'**
  String get profileSpecializationsHelp;

  /// The profile change form has invalid values.
  ///
  /// In en, this message translates to:
  /// **'Check the form: up to 2000 characters about you, 0 to 70 years of experience, at least one language, and up to 12 specialisations of 2 to 60 characters each.'**
  String get profileFormInvalid;

  /// Sends the proposed change.
  ///
  /// In en, this message translates to:
  /// **'Send for approval'**
  String get profileSubmit;

  /// Shown after sending a proposed change.
  ///
  /// In en, this message translates to:
  /// **'Sent for approval.'**
  String get profileSubmitted;

  /// Role name: parent.
  ///
  /// In en, this message translates to:
  /// **'Parent or guardian'**
  String get roleParent;

  /// Role name: therapist.
  ///
  /// In en, this message translates to:
  /// **'Therapist'**
  String get roleTherapist;

  /// Role name: clinical supervisor.
  ///
  /// In en, this message translates to:
  /// **'Clinical supervisor'**
  String get roleClinicalSupervisor;

  /// Role name: clinical director.
  ///
  /// In en, this message translates to:
  /// **'Clinical director'**
  String get roleClinicalDirector;

  /// Role name: front desk.
  ///
  /// In en, this message translates to:
  /// **'Front desk'**
  String get roleFrontDesk;

  /// Role name: clinic administrator.
  ///
  /// In en, this message translates to:
  /// **'Clinic administrator'**
  String get roleClinicAdmin;

  /// Role name: billing officer.
  ///
  /// In en, this message translates to:
  /// **'Billing officer'**
  String get roleBillingOfficer;

  /// Role name: super administrator.
  ///
  /// In en, this message translates to:
  /// **'Super administrator'**
  String get roleSuperAdmin;

  /// Shown after a role was granted or removed.
  ///
  /// In en, this message translates to:
  /// **'Roles updated.'**
  String get rolesChanged;

  /// The clinical roles a therapist holds.
  ///
  /// In en, this message translates to:
  /// **'Clinical roles: {roles}'**
  String clinicalRolesHeld({required String roles});

  /// Grants a clinical role.
  ///
  /// In en, this message translates to:
  /// **'Grant the {role} role'**
  String clinicalRoleGrantAction({required String role});

  /// Removes a clinical role.
  ///
  /// In en, this message translates to:
  /// **'Remove the {role} role'**
  String clinicalRoleRemoveAction({required String role});

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Grant the {role} role?'**
  String clinicalRoleGrantTitle({required String role});

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Remove the {role} role?'**
  String clinicalRoleRevokeTitle({required String role});

  /// Confirmation of a clinical role grant.
  ///
  /// In en, this message translates to:
  /// **'{name} will hold the {role} role and its permissions from their next request.'**
  String clinicalRoleGrantMessage({required String name, required String role});

  /// Confirmation of a clinical role removal.
  ///
  /// In en, this message translates to:
  /// **'{name} will lose the {role} role and its permissions from their next request.'**
  String clinicalRoleRevokeMessage({
    required String name,
    required String role,
  });

  /// Confirms a role grant.
  ///
  /// In en, this message translates to:
  /// **'Grant'**
  String get clinicalRoleGrant;

  /// Confirms a role removal.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get clinicalRoleRevoke;

  /// Saves a form.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get actionSave;

  /// Shown after a change was saved.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get changeSaved;

  /// Admin patient list for a role without access to patient records.
  ///
  /// In en, this message translates to:
  /// **'Patient records are not part of your role.'**
  String get adminPatientsNotInRole;

  /// Opens the staff patient registration.
  ///
  /// In en, this message translates to:
  /// **'Register a patient'**
  String get adminPatientsRegister;

  /// Admin patient list without entries.
  ///
  /// In en, this message translates to:
  /// **'No patients to show.'**
  String get adminPatientsEmpty;

  /// A patient that was never activated.
  ///
  /// In en, this message translates to:
  /// **'No patient number yet'**
  String get adminPatientNoNumber;

  /// Guardian counts of a patient.
  ///
  /// In en, this message translates to:
  /// **'Guardians: {verified} verified, {pending} waiting'**
  String adminPatientGuardianCounts({
    required int verified,
    required int pending,
  });

  /// Introduction of the staff patient registration.
  ///
  /// In en, this message translates to:
  /// **'The patient is registered as prospective. Link a parent account and verify it next; the patient number is given on activation.'**
  String get adminPatientRegisterIntro;

  /// Shown after registering a patient.
  ///
  /// In en, this message translates to:
  /// **'Patient registered.'**
  String get adminPatientRegistered;

  /// Registration refused as a duplicate.
  ///
  /// In en, this message translates to:
  /// **'A patient with this name and date of birth is already registered. Search the patient list instead.'**
  String get adminPatientDuplicate;

  /// Heading of an admin patient record.
  ///
  /// In en, this message translates to:
  /// **'Patient'**
  String get adminPatientTitle;

  /// Label: the patient is under 18.
  ///
  /// In en, this message translates to:
  /// **'Minor'**
  String get adminPatientMinor;

  /// Label: who registered the patient and when.
  ///
  /// In en, this message translates to:
  /// **'Registered'**
  String get adminPatientRegisteredBy;

  /// Label: who activated the patient and when.
  ///
  /// In en, this message translates to:
  /// **'Activated'**
  String get adminPatientActivated;

  /// Who did something and when.
  ///
  /// In en, this message translates to:
  /// **'{name}, {date}'**
  String adminPatientByOn({required String name, required String date});

  /// Opens the patient details form.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get adminPatientEdit;

  /// A patient without guardian links.
  ///
  /// In en, this message translates to:
  /// **'No parent account is linked yet.'**
  String get adminPatientNoLinks;

  /// Section: the patient's active assignments.
  ///
  /// In en, this message translates to:
  /// **'Therapist assignments'**
  String get adminPatientAssignments;

  /// A patient without active assignments.
  ///
  /// In en, this message translates to:
  /// **'No therapist is assigned.'**
  String get adminPatientNoAssignments;

  /// Opens the allocation form.
  ///
  /// In en, this message translates to:
  /// **'Allocate a therapist'**
  String get allocationCreate;

  /// Patient lifecycle: prospective to active.
  ///
  /// In en, this message translates to:
  /// **'Activate'**
  String get patientActivate;

  /// Patient lifecycle: active to on hold.
  ///
  /// In en, this message translates to:
  /// **'Put on hold'**
  String get patientHold;

  /// Patient lifecycle: on hold to active.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get patientResume;

  /// Patient lifecycle: to discharged.
  ///
  /// In en, this message translates to:
  /// **'Discharge'**
  String get patientDischarge;

  /// Patient lifecycle: discharged to active.
  ///
  /// In en, this message translates to:
  /// **'Readmit'**
  String get patientReadmit;

  /// Patient lifecycle: to archived.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get patientArchive;

  /// Confirmation of an activation.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes an active patient and receives a patient number. A verified guardian is needed first.'**
  String patientActivateMessage({required String name});

  /// Confirmation of a hold.
  ///
  /// In en, this message translates to:
  /// **'{name} is put on hold. Assignments and guardian links stay as they are.'**
  String patientHoldMessage({required String name});

  /// Confirmation of a resumption.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes active again.'**
  String patientResumeMessage({required String name});

  /// Confirmation of a discharge.
  ///
  /// In en, this message translates to:
  /// **'{name} is discharged. End or transfer their therapist assignments first.'**
  String patientDischargeMessage({required String name});

  /// Confirmation of a readmission.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes active again. A verified guardian is needed.'**
  String patientReadmitMessage({required String name});

  /// Confirmation of archiving.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s record is archived and can no longer be changed. Records are never deleted. Decide guardian links that are waiting first.'**
  String patientArchiveMessage({required String name});

  /// Guardian link status: pending.
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification'**
  String get linkStatusPending;

  /// Guardian link status: verified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get linkStatusVerified;

  /// Guardian link status: rejected.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get linkStatusRejected;

  /// Guardian link status: revoked.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get linkStatusRevoked;

  /// Guardian permission, in a list.
  ///
  /// In en, this message translates to:
  /// **'book appointments'**
  String get guardianCanBook;

  /// Guardian permission, in a list.
  ///
  /// In en, this message translates to:
  /// **'view clinical reports'**
  String get guardianCanViewReports;

  /// Guardian permission, in a list.
  ///
  /// In en, this message translates to:
  /// **'message the care team'**
  String get guardianCanMessage;

  /// Guardian permission, in a list.
  ///
  /// In en, this message translates to:
  /// **'manage bills'**
  String get guardianCanManageBilling;

  /// A guardian link without permissions.
  ///
  /// In en, this message translates to:
  /// **'No permissions granted'**
  String get guardianNoPermissions;

  /// The permissions of a guardian link.
  ///
  /// In en, this message translates to:
  /// **'May {list}'**
  String guardianPermissionsList({required String list});

  /// Opens the form linking a parent account to a patient.
  ///
  /// In en, this message translates to:
  /// **'Link a parent account'**
  String get adminGuardianLinkAdd;

  /// Introduction of the guardian link form.
  ///
  /// In en, this message translates to:
  /// **'The parent must already have an account. The link to {name} waits for verification like any other.'**
  String adminGuardianLinkIntro({required String name});

  /// Label: email of the parent account.
  ///
  /// In en, this message translates to:
  /// **'Parent\'s account email'**
  String get adminGuardianLinkEmail;

  /// Guardian link form incomplete.
  ///
  /// In en, this message translates to:
  /// **'Enter the parent\'s account email and choose the relationship.'**
  String get adminGuardianLinkFormError;

  /// Guardian link refused as a duplicate.
  ///
  /// In en, this message translates to:
  /// **'This parent account is already linked to the patient.'**
  String get adminGuardianLinkExists;

  /// Guardian link refused: unknown email.
  ///
  /// In en, this message translates to:
  /// **'No parent account uses this email address. The parent needs to create an account first.'**
  String get adminGuardianLinkNoAccount;

  /// Shown after linking a parent account.
  ///
  /// In en, this message translates to:
  /// **'Parent account linked. Verify the link next.'**
  String get adminGuardianLinkAdded;

  /// Guardian verification method.
  ///
  /// In en, this message translates to:
  /// **'Documents checked in person'**
  String get verifyMethodDocuments;

  /// Guardian verification method.
  ///
  /// In en, this message translates to:
  /// **'Court order reviewed'**
  String get verifyMethodCourtOrder;

  /// Guardian verification method.
  ///
  /// In en, this message translates to:
  /// **'Existing clinic record'**
  String get verifyMethodClinicRecord;

  /// Guardian verification method.
  ///
  /// In en, this message translates to:
  /// **'Other (described in the note)'**
  String get verifyMethodOther;

  /// Guardian link history: registration by a parent.
  ///
  /// In en, this message translates to:
  /// **'Registered by the parent'**
  String get linkEventRegistered;

  /// Guardian link history: created by staff.
  ///
  /// In en, this message translates to:
  /// **'Added by the clinic'**
  String get linkEventCreated;

  /// Guardian link history: verification.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get linkEventVerified;

  /// Guardian link history: rejection.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get linkEventRejected;

  /// Guardian link history: revocation.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get linkEventRevoked;

  /// Guardian link history: change.
  ///
  /// In en, this message translates to:
  /// **'Permissions or details changed'**
  String get linkEventUpdated;

  /// A history entry with the person who acted.
  ///
  /// In en, this message translates to:
  /// **'{event} by {name}'**
  String guardianEventBy({required String event, required String name});

  /// Introduction of the guardian verification queue.
  ///
  /// In en, this message translates to:
  /// **'A parent sees a child only after the clinic has verified the relationship. Check the documents before verifying, and record what you checked.'**
  String get guardianQueueIntro;

  /// Search box of the guardian queue.
  ///
  /// In en, this message translates to:
  /// **'Search by parent or child name'**
  String get guardianQueueSearch;

  /// Empty verification queue.
  ///
  /// In en, this message translates to:
  /// **'No relationships are waiting for verification.'**
  String get guardianQueueEmpty;

  /// Guardian list without entries.
  ///
  /// In en, this message translates to:
  /// **'No guardian links to show.'**
  String get guardianListEmpty;

  /// A guardian link: the parent and the child.
  ///
  /// In en, this message translates to:
  /// **'{parent} → {patient}'**
  String guardianLinkTitle({required String parent, required String patient});

  /// A link a parent registered.
  ///
  /// In en, this message translates to:
  /// **'Registered by the parent on {date}'**
  String guardianRequestedByParent({required String date});

  /// A link staff created.
  ///
  /// In en, this message translates to:
  /// **'Added by the clinic on {date}'**
  String guardianAddedByClinic({required String date});

  /// Heading of a guardian link page.
  ///
  /// In en, this message translates to:
  /// **'Guardian relationship'**
  String get guardianLinkHeading;

  /// Section: the child of the link.
  ///
  /// In en, this message translates to:
  /// **'Child'**
  String get guardianLinkChild;

  /// Section: the parent of the link.
  ///
  /// In en, this message translates to:
  /// **'Parent or guardian'**
  String get guardianLinkParent;

  /// Section: the link itself.
  ///
  /// In en, this message translates to:
  /// **'Relationship'**
  String get guardianLinkDetails;

  /// Staff pages: how the parent or guardian is related to the child (the parent's own form says "Your relationship to the child").
  ///
  /// In en, this message translates to:
  /// **'Relationship to the child'**
  String get guardianRelationship;

  /// Guardian link page: the parent's own words about the relationship, shown when given.
  ///
  /// In en, this message translates to:
  /// **'About the relationship'**
  String get guardianRelationshipNote;

  /// Opens the admin patient record.
  ///
  /// In en, this message translates to:
  /// **'Open patient'**
  String get guardianOpenPatient;

  /// Opens the parent account.
  ///
  /// In en, this message translates to:
  /// **'Open account'**
  String get guardianOpenParent;

  /// Label and section: the guardian's permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get guardianPermissions;

  /// Introduction of the permissions form.
  ///
  /// In en, this message translates to:
  /// **'Each permission is checked on its own. Changes apply to the parent\'s next request.'**
  String get guardianPermissionsIntro;

  /// Label: validity of the link.
  ///
  /// In en, this message translates to:
  /// **'Valid'**
  String get guardianValidity;

  /// Validity without an end.
  ///
  /// In en, this message translates to:
  /// **'From {date}, no end date'**
  String guardianValidFrom({required String date});

  /// Validity with an end.
  ///
  /// In en, this message translates to:
  /// **'From {from} until {until}'**
  String guardianValidBetween({required String from, required String until});

  /// Label: end date of the link.
  ///
  /// In en, this message translates to:
  /// **'Valid until (optional)'**
  String get guardianValidUntil;

  /// Clears the end date of the link.
  ///
  /// In en, this message translates to:
  /// **'Remove the end date'**
  String get guardianNoEndDate;

  /// Label: how and by whom the link was verified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get guardianVerification;

  /// How, by whom and when a link was verified.
  ///
  /// In en, this message translates to:
  /// **'{method}, by {name} on {date}'**
  String guardianVerifiedBy({
    required String method,
    required String name,
    required String date,
  });

  /// Label: the rejection reason, never shown to the parent.
  ///
  /// In en, this message translates to:
  /// **'Reason not verified (staff only)'**
  String get guardianRejectedReason;

  /// Label: who revoked the link and when.
  ///
  /// In en, this message translates to:
  /// **'Revoked'**
  String get guardianRevocation;

  /// Section: the link's recorded events.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get guardianHistory;

  /// Section: verify or reject a pending link.
  ///
  /// In en, this message translates to:
  /// **'Decide'**
  String get guardianDecide;

  /// Introduction of the verification form.
  ///
  /// In en, this message translates to:
  /// **'Verify only after checking the relationship. The parent then sees the child\'s details with the permissions below.'**
  String get guardianDecideIntro;

  /// Label: verification method.
  ///
  /// In en, this message translates to:
  /// **'How was it checked?'**
  String get guardianVerifyMethod;

  /// Verification method missing.
  ///
  /// In en, this message translates to:
  /// **'Choose how the relationship was checked.'**
  String get guardianVerifyMethodError;

  /// Label: verification note.
  ///
  /// In en, this message translates to:
  /// **'What was checked'**
  String get guardianVerifyNote;

  /// Help text of the verification note.
  ///
  /// In en, this message translates to:
  /// **'Required, 5 to 500 characters. Describe the document, not its number.'**
  String get guardianVerifyNoteHelp;

  /// Guardian permission switch.
  ///
  /// In en, this message translates to:
  /// **'May book appointments'**
  String get guardianFlagBook;

  /// Guardian permission switch.
  ///
  /// In en, this message translates to:
  /// **'May view clinical reports'**
  String get guardianFlagReports;

  /// Guardian permission switch.
  ///
  /// In en, this message translates to:
  /// **'May message the care team'**
  String get guardianFlagMessage;

  /// Guardian permission switch.
  ///
  /// In en, this message translates to:
  /// **'May manage bills'**
  String get guardianFlagBilling;

  /// Verifies a guardian link.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get guardianVerify;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Verify this relationship?'**
  String get guardianVerifyTitle;

  /// Confirmation of a verification.
  ///
  /// In en, this message translates to:
  /// **'{parent} will see {patient}\'s details with the permissions chosen.'**
  String guardianVerifyMessage({
    required String parent,
    required String patient,
  });

  /// Shown after verifying.
  ///
  /// In en, this message translates to:
  /// **'Relationship verified.'**
  String get guardianVerified;

  /// Rejects a guardian link.
  ///
  /// In en, this message translates to:
  /// **'Do not verify'**
  String get guardianReject;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Do not verify this relationship?'**
  String get guardianRejectTitle;

  /// Confirmation of a rejection.
  ///
  /// In en, this message translates to:
  /// **'The parent is told only that the clinic could not verify the registration; the reason stays with the clinic.'**
  String get guardianRejectMessage;

  /// Shown after rejecting.
  ///
  /// In en, this message translates to:
  /// **'Marked as not verified.'**
  String get guardianRejected;

  /// Revokes a verified guardian link.
  ///
  /// In en, this message translates to:
  /// **'Revoke'**
  String get guardianRevoke;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Revoke this relationship?'**
  String get guardianRevokeTitle;

  /// Confirmation of a revocation.
  ///
  /// In en, this message translates to:
  /// **'{parent} loses access to {patient} from their next request. The record of the relationship is kept.'**
  String guardianRevokeMessage({
    required String parent,
    required String patient,
  });

  /// Shown after revoking.
  ///
  /// In en, this message translates to:
  /// **'Relationship revoked.'**
  String get guardianRevoked;

  /// Search box of the parent list.
  ///
  /// In en, this message translates to:
  /// **'Search by name or email'**
  String get parentsSearch;

  /// Parent list without entries.
  ///
  /// In en, this message translates to:
  /// **'No parent accounts to show.'**
  String get parentsEmpty;

  /// Guardian link counts of a parent.
  ///
  /// In en, this message translates to:
  /// **'Children: {verified} verified, {pending} waiting'**
  String parentLinkCounts({required int verified, required int pending});

  /// Heading of a parent account page.
  ///
  /// In en, this message translates to:
  /// **'Parent account'**
  String get parentAccountTitle;

  /// Label: account email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get parentEmail;

  /// Label: whether the email was confirmed.
  ///
  /// In en, this message translates to:
  /// **'Email confirmed'**
  String get parentEmailVerified;

  /// Label: account phone number.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get parentPhone;

  /// Label: account status.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get parentAccount;

  /// Label: creation date.
  ///
  /// In en, this message translates to:
  /// **'Account created'**
  String get parentCreated;

  /// Label: deactivation date.
  ///
  /// In en, this message translates to:
  /// **'Deactivated'**
  String get parentDeactivated;

  /// Section: the parent's guardian links.
  ///
  /// In en, this message translates to:
  /// **'Children'**
  String get parentChildren;

  /// A parent without links.
  ///
  /// In en, this message translates to:
  /// **'No child is linked to this account.'**
  String get parentNoChildren;

  /// Suspends an account.
  ///
  /// In en, this message translates to:
  /// **'Suspend'**
  String get accountSuspend;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Suspend this account?'**
  String get accountSuspendTitle;

  /// Reactivates a suspended account.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get accountReactivate;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Reactivate this account?'**
  String get accountReactivateTitle;

  /// Deactivates an account for good.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get accountDeactivate;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Deactivate this account?'**
  String get accountDeactivateTitle;

  /// Confirmation of a suspension.
  ///
  /// In en, this message translates to:
  /// **'{name} is signed out and cannot sign in until the account is reactivated.'**
  String parentSuspendMessage({required String name});

  /// Confirmation of a reactivation.
  ///
  /// In en, this message translates to:
  /// **'{name} can sign in again.'**
  String parentReactivateMessage({required String name});

  /// Confirmation of a deactivation.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s account is closed for good and cannot be reactivated. Records stay. This needs a recent sign-in.'**
  String parentDeactivateMessage({required String name});

  /// Closes a dialog after a completed step.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get actionDone;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Clinical psychologist'**
  String get categoryClinicalPsychologist;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Speech and language pathologist'**
  String get categorySpeech;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Occupational therapist'**
  String get categoryOccupational;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Behavioural therapist'**
  String get categoryBehavioural;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Special educator'**
  String get categorySpecialEducator;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Rehabilitation psychologist'**
  String get categoryRehabilitation;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Child counsellor'**
  String get categoryCounsellor;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Training professional'**
  String get categoryTraining;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Founding leadership'**
  String get categoryLeadership;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Administration'**
  String get categoryAdministration;

  /// Directory category.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// Employment status: active.
  ///
  /// In en, this message translates to:
  /// **'Employed'**
  String get employmentActive;

  /// Employment status: on leave.
  ///
  /// In en, this message translates to:
  /// **'On leave'**
  String get employmentOnLeave;

  /// Employment status: inactive.
  ///
  /// In en, this message translates to:
  /// **'Left the clinic'**
  String get employmentInactive;

  /// Credential type.
  ///
  /// In en, this message translates to:
  /// **'Degree'**
  String get credentialDegree;

  /// Credential type.
  ///
  /// In en, this message translates to:
  /// **'Registration'**
  String get credentialRegistration;

  /// Credential type.
  ///
  /// In en, this message translates to:
  /// **'Certification'**
  String get credentialCertification;

  /// Credential type.
  ///
  /// In en, this message translates to:
  /// **'Licence'**
  String get credentialLicense;

  /// Credential type.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get credentialOther;

  /// Credential status: unverified.
  ///
  /// In en, this message translates to:
  /// **'Not checked yet'**
  String get credentialUnverified;

  /// Credential status: verified.
  ///
  /// In en, this message translates to:
  /// **'Checked'**
  String get credentialVerified;

  /// Credential or change status: rejected.
  ///
  /// In en, this message translates to:
  /// **'Not accepted'**
  String get credentialRejected;

  /// Credential status: expired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get credentialExpired;

  /// Opens the employee form.
  ///
  /// In en, this message translates to:
  /// **'Add an employee'**
  String get employeesAdd;

  /// Employee list without entries.
  ///
  /// In en, this message translates to:
  /// **'No employees to show.'**
  String get employeesEmpty;

  /// Label and filter: directory category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get employeeCategory;

  /// Label and filter: employment status.
  ///
  /// In en, this message translates to:
  /// **'Employment'**
  String get employeeEmployment;

  /// An employee without an account or invitation.
  ///
  /// In en, this message translates to:
  /// **'No account'**
  String get employeeNoAccount;

  /// The state of an employee's invitation.
  ///
  /// In en, this message translates to:
  /// **'Invitation: {status}'**
  String employeeInvitation({required String status});

  /// Directory state: published.
  ///
  /// In en, this message translates to:
  /// **'In the directory'**
  String get employeePublished;

  /// Directory state: not published.
  ///
  /// In en, this message translates to:
  /// **'Not in the directory'**
  String get employeeNotPublished;

  /// An employee with a proposed profile change.
  ///
  /// In en, this message translates to:
  /// **'Profile change waiting'**
  String get employeeChangeWaiting;

  /// Introduction of the employee form.
  ///
  /// In en, this message translates to:
  /// **'Creating the profile grants nothing yet: no account, no clinical access and no directory entry. Those are separate steps.'**
  String get employeeCreateIntro;

  /// Employee form incomplete.
  ///
  /// In en, this message translates to:
  /// **'Enter the name, a designation (at least 2 characters), the category and at least one language. Experience must be a whole number.'**
  String get employeeFormIncomplete;

  /// Shown after adding an employee.
  ///
  /// In en, this message translates to:
  /// **'Employee added.'**
  String get employeeCreated;

  /// Label: the employee provides clinical services.
  ///
  /// In en, this message translates to:
  /// **'Clinical staff'**
  String get employeeIsClinical;

  /// Help text of the clinical switch.
  ///
  /// In en, this message translates to:
  /// **'Clinical staff can get a therapist account; clinical access still needs the clinical director\'s approval.'**
  String get employeeIsClinicalHelp;

  /// Label: the clinic's employee code.
  ///
  /// In en, this message translates to:
  /// **'Employee code (optional)'**
  String get employeeCode;

  /// Label: the employee's work email; never shown to parents.
  ///
  /// In en, this message translates to:
  /// **'Work email'**
  String get employeeWorkEmail;

  /// Label: the employee's work phone; never shown to parents.
  ///
  /// In en, this message translates to:
  /// **'Work phone (optional)'**
  String get employeeWorkPhone;

  /// Employee page: the code, read-only (the form field says "(optional)").
  ///
  /// In en, this message translates to:
  /// **'Employee code'**
  String get employeeCodeShown;

  /// Employee page: the work phone, read-only (the form field says "(optional)"); never shown to parents.
  ///
  /// In en, this message translates to:
  /// **'Work phone'**
  String get employeeWorkPhoneShown;

  /// Help text of the work phone field.
  ///
  /// In en, this message translates to:
  /// **'International format, for example +91 followed by the number. Never shown to families.'**
  String get employeeWorkPhoneHelp;

  /// Label: start of employment.
  ///
  /// In en, this message translates to:
  /// **'Joined on'**
  String get employeeJoinedOn;

  /// Label: end of employment.
  ///
  /// In en, this message translates to:
  /// **'Last day'**
  String get employeeLeftOn;

  /// Help text when an employee leaves.
  ///
  /// In en, this message translates to:
  /// **'Leaving ends nothing else by itself: end or transfer the employee\'s assignments, and suspend the account if needed.'**
  String get employeeInactiveHelp;

  /// Heading of an employee page.
  ///
  /// In en, this message translates to:
  /// **'Employee'**
  String get employeeTitle;

  /// Label: in person, online.
  ///
  /// In en, this message translates to:
  /// **'Consultation modes'**
  String get employeeConsultationModes;

  /// Opens the employment form.
  ///
  /// In en, this message translates to:
  /// **'Change employment'**
  String get employeeChangeEmployment;

  /// Clinical access note on the employee page.
  ///
  /// In en, this message translates to:
  /// **'Only the clinical director approves or revokes clinical access. Changes here never grant it.'**
  String get employeeClinicalAccessNote;

  /// Section: services the employee offers.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get employeeServices;

  /// Opens the services choice.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get employeeChangeServices;

  /// An employee without services.
  ///
  /// In en, this message translates to:
  /// **'No services assigned.'**
  String get employeeNoServices;

  /// Services choice for non-clinical staff.
  ///
  /// In en, this message translates to:
  /// **'Clinical services can only be offered by clinical staff.'**
  String get employeeServicesNonClinical;

  /// Section: degrees, registrations, certificates.
  ///
  /// In en, this message translates to:
  /// **'Credentials'**
  String get employeeCredentials;

  /// An employee without credentials.
  ///
  /// In en, this message translates to:
  /// **'No credentials recorded.'**
  String get employeeNoCredentials;

  /// Opens the credential form.
  ///
  /// In en, this message translates to:
  /// **'Add a credential'**
  String get credentialAdd;

  /// Introduction of the credential form.
  ///
  /// In en, this message translates to:
  /// **'Record the credential\'s details; check the original document before marking it as checked. Do not upload documents here.'**
  String get credentialAddIntro;

  /// Label: credential type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get credentialType;

  /// Label: credential title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get credentialTitle;

  /// Credential title missing.
  ///
  /// In en, this message translates to:
  /// **'Enter a title of 2 to 200 characters.'**
  String get credentialTitleError;

  /// Label: issuing body.
  ///
  /// In en, this message translates to:
  /// **'Issued by (optional)'**
  String get credentialIssuer;

  /// Label: credential number; never shown in the directory.
  ///
  /// In en, this message translates to:
  /// **'Number (optional, staff only)'**
  String get credentialNumber;

  /// Label: expiry date.
  ///
  /// In en, this message translates to:
  /// **'Valid until (optional)'**
  String get credentialValidUntilLabel;

  /// Expiry of a credential, in a list.
  ///
  /// In en, this message translates to:
  /// **'valid until {date}'**
  String credentialValidUntil({required String date});

  /// A checked credential shown to families.
  ///
  /// In en, this message translates to:
  /// **'Title and issuer shown in the directory'**
  String get credentialInDirectory;

  /// A checked credential kept internal.
  ///
  /// In en, this message translates to:
  /// **'Not shown in the directory'**
  String get credentialNotInDirectory;

  /// Verifies a credential.
  ///
  /// In en, this message translates to:
  /// **'Mark as checked'**
  String get credentialVerify;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Mark this credential as checked?'**
  String get credentialVerifyTitle;

  /// Confirmation of a credential verification.
  ///
  /// In en, this message translates to:
  /// **'Confirm that you have seen the original of \"{title}\".'**
  String credentialVerifyMessage({required String title});

  /// Switch: show the credential to families.
  ///
  /// In en, this message translates to:
  /// **'Show its title and issuer in the directory'**
  String get credentialShowInDirectory;

  /// Rejects a credential.
  ///
  /// In en, this message translates to:
  /// **'Not accepted'**
  String get credentialReject;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Mark this credential as not accepted?'**
  String get credentialRejectTitle;

  /// Confirmation of a credential rejection.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" stays on record as not accepted.'**
  String credentialRejectMessage({required String title});

  /// Directory note on the employee page.
  ///
  /// In en, this message translates to:
  /// **'Families see only approved profile details: never personal phone numbers, emails, addresses, credential numbers or internal notes.'**
  String get employeeDirectoryNote;

  /// Label: when the directory profile was approved.
  ///
  /// In en, this message translates to:
  /// **'Approved for the directory'**
  String get employeeDirectoryApproved;

  /// Opens the profile changes.
  ///
  /// In en, this message translates to:
  /// **'Review the proposed change'**
  String get employeeReviewChange;

  /// Publishes a directory profile.
  ///
  /// In en, this message translates to:
  /// **'Publish in the directory'**
  String get employeePublish;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Publish this profile?'**
  String get employeePublishTitle;

  /// Confirmation of publishing.
  ///
  /// In en, this message translates to:
  /// **'Families will see {name}\'s approved profile in the directory. This grants no clinical access.'**
  String employeePublishMessage({required String name});

  /// Unpublishes a directory profile.
  ///
  /// In en, this message translates to:
  /// **'Remove from the directory'**
  String get employeeUnpublish;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Remove this profile from the directory?'**
  String get employeeUnpublishTitle;

  /// Confirmation of unpublishing.
  ///
  /// In en, this message translates to:
  /// **'Families will no longer find {name} in the directory. Assignments stay as they are.'**
  String employeeUnpublishMessage({required String name});

  /// Section: the employee's sign-in account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get employeeAccount;

  /// An employee without an account.
  ///
  /// In en, this message translates to:
  /// **'The employee creates their account from an invitation link.'**
  String get employeeNoAccountHelp;

  /// Label: the account's roles.
  ///
  /// In en, this message translates to:
  /// **'Roles'**
  String get employeeRoles;

  /// Heading of the role grant buttons.
  ///
  /// In en, this message translates to:
  /// **'Roles (security administration)'**
  String get employeeRolesManage;

  /// Note on clinical role grants.
  ///
  /// In en, this message translates to:
  /// **'Clinical supervisor and clinical director roles are granted by the clinical director, in Clinical access.'**
  String get employeeClinicalRolesNote;

  /// Note on account actions.
  ///
  /// In en, this message translates to:
  /// **'Suspending, reactivating and deactivating need a recent sign-in.'**
  String get employeeStepUpNote;

  /// Confirmation of an employee account deactivation.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s account is closed for good and cannot be reactivated. The employee record stays.'**
  String employeeDeactivateMessage({required String name});

  /// Invitation status: open.
  ///
  /// In en, this message translates to:
  /// **'sent, not used yet'**
  String get invitationOpen;

  /// Invitation status: accepted.
  ///
  /// In en, this message translates to:
  /// **'accepted'**
  String get invitationAccepted;

  /// Invitation status: revoked.
  ///
  /// In en, this message translates to:
  /// **'revoked'**
  String get invitationRevoked;

  /// Invitation status: expired.
  ///
  /// In en, this message translates to:
  /// **'expired'**
  String get invitationExpired;

  /// Role and expiry of an invitation.
  ///
  /// In en, this message translates to:
  /// **'{role}, valid until {date}'**
  String invitationDetails({required String role, required String date});

  /// Creates a staff invitation.
  ///
  /// In en, this message translates to:
  /// **'Create an invitation'**
  String get invitationSend;

  /// Introduction of the invitation form.
  ///
  /// In en, this message translates to:
  /// **'{name} receives a single-use link to create their account with the role chosen. It needs a recent sign-in.'**
  String invitationIntro({required String name});

  /// Label: the role of the invitation.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get invitationRole;

  /// Invitation email missing.
  ///
  /// In en, this message translates to:
  /// **'Enter the employee\'s email address.'**
  String get invitationEmailError;

  /// Heading of the invitation link dialog.
  ///
  /// In en, this message translates to:
  /// **'Invitation created'**
  String get invitationCreatedTitle;

  /// Explanation of the invitation link.
  ///
  /// In en, this message translates to:
  /// **'This link is shown only now. Give it to the employee yourself; anyone with it can create the account. Invitation emails come in a later version.'**
  String get invitationCreatedMessage;

  /// Copies the invitation link.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get invitationCopy;

  /// Shown after copying the invitation link.
  ///
  /// In en, this message translates to:
  /// **'Link copied.'**
  String get invitationCopied;

  /// Revokes an open invitation.
  ///
  /// In en, this message translates to:
  /// **'Revoke the invitation'**
  String get invitationRevokeAction;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Revoke this invitation?'**
  String get invitationRevokeTitle;

  /// Confirmation of an invitation revocation.
  ///
  /// In en, this message translates to:
  /// **'The link stops working at once. You can create a new invitation later.'**
  String get invitationRevokeMessage;

  /// Heading of the profile change queue.
  ///
  /// In en, this message translates to:
  /// **'Profile changes'**
  String get profileChangesTitle;

  /// Introduction of the profile change queue.
  ///
  /// In en, this message translates to:
  /// **'Therapists propose changes to their directory profile; families see them only after approval.'**
  String get profileChangesIntro;

  /// Profile change queue without entries.
  ///
  /// In en, this message translates to:
  /// **'No profile changes to show.'**
  String get profileChangesEmpty;

  /// When a change was proposed.
  ///
  /// In en, this message translates to:
  /// **'Sent on {date}'**
  String profileChangeSubmitted({required String date});

  /// Label: current value.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get profileChangeBefore;

  /// Label: proposed value.
  ///
  /// In en, this message translates to:
  /// **'Proposed'**
  String get profileChangeAfter;

  /// A proposal without differences.
  ///
  /// In en, this message translates to:
  /// **'The proposal matches the current profile.'**
  String get profileChangeNoDifference;

  /// Label: the reviewer's note.
  ///
  /// In en, this message translates to:
  /// **'Note to the therapist'**
  String get profileChangeNote;

  /// Profile change status: withdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get profileChangeWithdrawn;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Approve this change?'**
  String get profileChangeApproveTitle;

  /// Confirmation of a profile change approval.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s directory profile will show the proposed details.'**
  String profileChangeApproveMessage({required String name});

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Do not approve this change?'**
  String get profileChangeRejectTitle;

  /// Confirmation of a profile change rejection.
  ///
  /// In en, this message translates to:
  /// **'The therapist sees your note. Their current profile stays as it is.'**
  String get profileChangeRejectMessage;

  /// Problem: clinical access not approved.
  ///
  /// In en, this message translates to:
  /// **'This therapist\'s clinical access is not approved, so no patient can be assigned to them.'**
  String get problemClinicalAccessNotApproved;

  /// Problem: inactive employee.
  ///
  /// In en, this message translates to:
  /// **'This employee no longer works at the clinic.'**
  String get problemEmployeeInactive;

  /// Problem: deactivated account.
  ///
  /// In en, this message translates to:
  /// **'This account is deactivated.'**
  String get problemAccountDeactivated;

  /// Problem: invalid status change.
  ///
  /// In en, this message translates to:
  /// **'This change is not possible in the record\'s current status. Reload the page to see it.'**
  String get problemInvalidStatusChange;

  /// Assignment status: active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get assignmentActive;

  /// Assignment status: ended.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get assignmentEnded;

  /// Ends an assignment.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get assignmentEnd;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'End this assignment?'**
  String get assignmentEndTitle;

  /// Confirmation of ending an assignment.
  ///
  /// In en, this message translates to:
  /// **'{therapist} stops seeing {patient}\'s record from their next request. The assignment stays in the history.'**
  String assignmentEndMessage({
    required String therapist,
    required String patient,
  });

  /// Shown after ending an assignment.
  ///
  /// In en, this message translates to:
  /// **'Assignment ended.'**
  String get assignmentEndedDone;

  /// Transfers an assignment to another therapist.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get assignmentTransfer;

  /// Introduction of the transfer form.
  ///
  /// In en, this message translates to:
  /// **'Choose who takes over {patient} from {therapist}. The current assignment ends today with your reason, and the new one starts today.'**
  String assignmentTransferIntro({
    required String patient,
    required String therapist,
  });

  /// Transfer form incomplete.
  ///
  /// In en, this message translates to:
  /// **'Choose a therapist and give a reason of 5 to 500 characters.'**
  String get assignmentTransferError;

  /// Shown after a transfer.
  ///
  /// In en, this message translates to:
  /// **'Assignment transferred.'**
  String get assignmentTransferred;

  /// Label: assignment role.
  ///
  /// In en, this message translates to:
  /// **'Role in the care team'**
  String get assignmentRole;

  /// Period of an ended assignment.
  ///
  /// In en, this message translates to:
  /// **'{from} to {until}'**
  String assignmentPeriod({required String from, required String until});

  /// Who created an assignment and when.
  ///
  /// In en, this message translates to:
  /// **'Assigned by {name} on {date}'**
  String assignmentBy({required String name, required String date});

  /// Introduction of the allocation page.
  ///
  /// In en, this message translates to:
  /// **'Assign therapists to patients for a clinical service. A therapist sees a patient only with an active assignment and approved clinical access.'**
  String get allocationIntro;

  /// Allocation list without entries.
  ///
  /// In en, this message translates to:
  /// **'No assignments to show.'**
  String get allocationEmpty;

  /// Therapist choice without candidates.
  ///
  /// In en, this message translates to:
  /// **'No therapist with approved clinical access offers this service.'**
  String get allocationNoTherapists;

  /// The chosen therapist.
  ///
  /// In en, this message translates to:
  /// **'{name} (chosen)'**
  String allocationSelected({required String name});

  /// A therapist not accepting new patients.
  ///
  /// In en, this message translates to:
  /// **'not taking new patients'**
  String get allocationNotAccepting;

  /// Introduction of the allocation form.
  ///
  /// In en, this message translates to:
  /// **'Choose the patient, the clinical service and the therapist. The clinic decides who is assigned; nothing is assigned automatically.'**
  String get allocationCreateIntro;

  /// Introduction of the allocation form opened from a patient's page, where the patient is already chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose the clinical service and the therapist. The clinic decides who is assigned; nothing is assigned automatically.'**
  String get allocationCreateIntroForPatient;

  /// Allocation form incomplete.
  ///
  /// In en, this message translates to:
  /// **'Choose the patient, the service and the therapist.'**
  String get allocationIncomplete;

  /// Allocation form opened from a patient's page (the patient is already chosen) incomplete.
  ///
  /// In en, this message translates to:
  /// **'Choose the service and the therapist.'**
  String get allocationIncompleteForPatient;

  /// Shown after creating an assignment.
  ///
  /// In en, this message translates to:
  /// **'Therapist assigned.'**
  String get allocationCreated;

  /// Allocation form step.
  ///
  /// In en, this message translates to:
  /// **'Patient'**
  String get allocationStepPatient;

  /// Allocation form step.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get allocationStepService;

  /// Allocation form step.
  ///
  /// In en, this message translates to:
  /// **'Therapist'**
  String get allocationStepTherapist;

  /// Allocation form step.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get allocationStepDetails;

  /// Help text of the therapist choice.
  ///
  /// In en, this message translates to:
  /// **'Only therapists with approved clinical access who offer this service are listed.'**
  String get allocationTherapistHelp;

  /// Chooses another patient.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get allocationChangePatient;

  /// Label: start date of the assignment.
  ///
  /// In en, this message translates to:
  /// **'Starts on'**
  String get allocationStartsOn;

  /// Placeholder for the chosen patient in the summary.
  ///
  /// In en, this message translates to:
  /// **'the chosen patient'**
  String get allocationPatientChosen;

  /// Summary before creating an assignment.
  ///
  /// In en, this message translates to:
  /// **'{therapist} will be assigned to {patient}.'**
  String allocationSummary({
    required String patient,
    required String therapist,
  });

  /// Notice on the service catalogue.
  ///
  /// In en, this message translates to:
  /// **'Fees, durations and booking settings come from CIMHANS (decision D5). Leave a value empty until the clinic has confirmed it; an empty fee is shown to families as not published.'**
  String get servicesD5Notice;

  /// Search box of the service catalogue.
  ///
  /// In en, this message translates to:
  /// **'Search by name or code'**
  String get servicesSearch;

  /// Service catalogue without entries.
  ///
  /// In en, this message translates to:
  /// **'No services to show.'**
  String get servicesEmpty;

  /// Opens the service form.
  ///
  /// In en, this message translates to:
  /// **'Add a service'**
  String get serviceAdd;

  /// Heading of the service form for an existing service.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get serviceEdit;

  /// Label and filter: clinic division.
  ///
  /// In en, this message translates to:
  /// **'Division'**
  String get serviceDivision;

  /// A service without a default duration.
  ///
  /// In en, this message translates to:
  /// **'No duration set'**
  String get serviceNoDuration;

  /// Default duration of a service.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String serviceMinutes({required int minutes});

  /// How a service is used: the active employees offering it and its active therapist assignments.
  ///
  /// In en, this message translates to:
  /// **'{offeredBy, plural, =0{Offered by no employee} =1{Offered by 1 employee} other{Offered by {offeredBy} employees}}; {assignments, plural, =0{no active assignments} =1{1 active assignment} other{{assignments} active assignments}}'**
  String serviceUse({required int offeredBy, required int assignments});

  /// Label: how a service is used.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get serviceUseLabel;

  /// Service or branch state: active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get serviceActive;

  /// Service or branch state: inactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get serviceInactive;

  /// A service parents can book.
  ///
  /// In en, this message translates to:
  /// **'Parents can book'**
  String get serviceBookable;

  /// A service parents cannot book.
  ///
  /// In en, this message translates to:
  /// **'Not bookable by parents'**
  String get serviceNotBookable;

  /// Label: whether the service meets the booking conditions.
  ///
  /// In en, this message translates to:
  /// **'Ready for parent booking'**
  String get serviceReady;

  /// A service not ready for booking.
  ///
  /// In en, this message translates to:
  /// **'No: it needs to be clinical and active, with a duration'**
  String get serviceNotReady;

  /// Label: service code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get serviceCode;

  /// Help text of the service code.
  ///
  /// In en, this message translates to:
  /// **'Lower-case letters, digits and underscores, for example speech_therapy. It cannot be changed later.'**
  String get serviceCodeHelp;

  /// Invalid service code.
  ///
  /// In en, this message translates to:
  /// **'Enter a code of 2 to 60 lower-case letters, digits or underscores.'**
  String get serviceCodeError;

  /// Label: service name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get serviceName;

  /// Invalid service name.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of 2 to 120 characters.'**
  String get serviceNameError;

  /// Label: service description.
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get serviceDescription;

  /// Label and switch: the service is clinical.
  ///
  /// In en, this message translates to:
  /// **'Clinical service'**
  String get serviceClinical;

  /// Help text of the clinical switch.
  ///
  /// In en, this message translates to:
  /// **'Clinical services are offered by clinical staff and can be booked once ready. It cannot be changed later.'**
  String get serviceClinicalHelp;

  /// Label: default duration.
  ///
  /// In en, this message translates to:
  /// **'Default duration in minutes (optional)'**
  String get serviceDuration;

  /// Help text of the duration field.
  ///
  /// In en, this message translates to:
  /// **'5 to 480 minutes, as confirmed by the clinic.'**
  String get serviceDurationHelp;

  /// Invalid duration.
  ///
  /// In en, this message translates to:
  /// **'The duration must be 5 to 480 minutes.'**
  String get serviceDurationError;

  /// Label: fee.
  ///
  /// In en, this message translates to:
  /// **'Fee in rupees (optional)'**
  String get serviceFee;

  /// Help text of the fee field.
  ///
  /// In en, this message translates to:
  /// **'As confirmed by the clinic, for example 1500 or 1500.50. Leave empty while not confirmed.'**
  String get serviceFeeHelp;

  /// Invalid fee.
  ///
  /// In en, this message translates to:
  /// **'Enter the fee as a number of rupees with up to two decimals.'**
  String get serviceFeeError;

  /// Label: sort order.
  ///
  /// In en, this message translates to:
  /// **'Position in lists'**
  String get serviceSortOrder;

  /// Invalid sort order.
  ///
  /// In en, this message translates to:
  /// **'The position must be a whole number from 0 to 10000.'**
  String get serviceSortError;

  /// No consultation mode chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose at least one consultation mode.'**
  String get serviceModesError;

  /// Switch: the service is offered.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get serviceActiveSwitch;

  /// Switch: parents can request appointments for the service.
  ///
  /// In en, this message translates to:
  /// **'Parents can book it'**
  String get serviceBookableSwitch;

  /// Help text of the booking switch.
  ///
  /// In en, this message translates to:
  /// **'Only an active clinical service with a duration can be bookable; the API refuses anything else.'**
  String get serviceBookableHelp;

  /// Switch: prospective patients can book.
  ///
  /// In en, this message translates to:
  /// **'Families not yet registered can book it'**
  String get serviceProspectiveSwitch;

  /// Duplicate service.
  ///
  /// In en, this message translates to:
  /// **'A service with this code or name exists already.'**
  String get serviceExists;

  /// Heading of the clinic settings.
  ///
  /// In en, this message translates to:
  /// **'Clinic'**
  String get clinicSettingsTitle;

  /// Clinic settings without permission.
  ///
  /// In en, this message translates to:
  /// **'Clinic settings are not part of your role.'**
  String get clinicSettingsNotInRole;

  /// Heading of the unconfirmed details notice.
  ///
  /// In en, this message translates to:
  /// **'Not confirmed by CIMHANS'**
  String get clinicNotConfirmedTitle;

  /// Unconfirmed clinic details.
  ///
  /// In en, this message translates to:
  /// **'Some clinic details are development placeholders that CIMHANS has not confirmed. Changing them here does not make them approved clinic policy.'**
  String get clinicNotConfirmed;

  /// Section: name, website, modes, languages.
  ///
  /// In en, this message translates to:
  /// **'Clinic details'**
  String get clinicDetails;

  /// Clinic details form invalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a name, a website starting with https:// (or none), at least one mode and one language.'**
  String get clinicDetailsError;

  /// Label: clinic website.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get clinicWebsite;

  /// Help text of the website field.
  ///
  /// In en, this message translates to:
  /// **'Starts with https://'**
  String get clinicWebsiteHelp;

  /// Label: branch address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get clinicAddress;

  /// Label.
  ///
  /// In en, this message translates to:
  /// **'Address line 1'**
  String get clinicAddressLine1;

  /// Label.
  ///
  /// In en, this message translates to:
  /// **'Address line 2'**
  String get clinicAddressLine2;

  /// Label.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get clinicCity;

  /// Label.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get clinicState;

  /// Label: Indian postal code.
  ///
  /// In en, this message translates to:
  /// **'PIN code'**
  String get clinicPostalCode;

  /// Label: the branch's public phone number.
  ///
  /// In en, this message translates to:
  /// **'Clinic phone'**
  String get clinicBranchPhone;

  /// Label: the branch's public email.
  ///
  /// In en, this message translates to:
  /// **'Clinic email'**
  String get clinicBranchEmail;

  /// Switch: the branch is open for business.
  ///
  /// In en, this message translates to:
  /// **'Branch active'**
  String get clinicBranchActive;

  /// Introduction of the branch form.
  ///
  /// In en, this message translates to:
  /// **'These are the clinic\'s public contact details, as published by CIMHANS.'**
  String get clinicBranchIntro;

  /// Branch form invalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a name of at least 2 characters and a phone number in international format (+91…), or none.'**
  String get clinicBranchError;

  /// Opens the branch form.
  ///
  /// In en, this message translates to:
  /// **'Edit branch'**
  String get clinicEditBranch;

  /// Opens the hours form.
  ///
  /// In en, this message translates to:
  /// **'Edit opening hours'**
  String get clinicEditHours;

  /// Label: opening hours.
  ///
  /// In en, this message translates to:
  /// **'Opening hours'**
  String get clinicHours;

  /// No opening hours.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get clinicHoursNotSet;

  /// One day's opening hours.
  ///
  /// In en, this message translates to:
  /// **'{day} {opens}–{closes}'**
  String clinicHoursEntry({
    required String day,
    required String opens,
    required String closes,
  });

  /// Introduction of the hours form.
  ///
  /// In en, this message translates to:
  /// **'Enter the hours CIMHANS has confirmed, as HH:MM in 24-hour time.'**
  String get clinicHoursIntro;

  /// Hours form invalid.
  ///
  /// In en, this message translates to:
  /// **'Each open day needs times as HH:MM, opening before closing.'**
  String get clinicHoursError;

  /// A day the branch is open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get clinicOpen;

  /// A day the branch is closed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get clinicClosed;

  /// Label: opening time.
  ///
  /// In en, this message translates to:
  /// **'Opens'**
  String get clinicOpensAt;

  /// Label: closing time.
  ///
  /// In en, this message translates to:
  /// **'Closes'**
  String get clinicClosesAt;

  /// Section: holidays.
  ///
  /// In en, this message translates to:
  /// **'Holidays'**
  String get clinicHolidays;

  /// Introduction of the holidays.
  ///
  /// In en, this message translates to:
  /// **'Days the clinic is closed, from today on. Past holidays are kept as a record.'**
  String get clinicHolidaysIntro;

  /// No upcoming holidays.
  ///
  /// In en, this message translates to:
  /// **'No holidays from today on.'**
  String get clinicNoHolidays;

  /// Opens the holiday form.
  ///
  /// In en, this message translates to:
  /// **'Add a holiday'**
  String get clinicHolidayAdd;

  /// Label: holiday date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get clinicHolidayDate;

  /// Label: holiday name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get clinicHolidayName;

  /// Help text of the holiday branch.
  ///
  /// In en, this message translates to:
  /// **'Leave the branch empty for a holiday of the whole clinic.'**
  String get clinicHolidayBranchHelp;

  /// Holiday form invalid.
  ///
  /// In en, this message translates to:
  /// **'Choose a date and enter a name of 2 to 120 characters.'**
  String get clinicHolidayError;

  /// A holiday for every branch.
  ///
  /// In en, this message translates to:
  /// **'Whole clinic'**
  String get clinicAllBranches;

  /// Removes an upcoming holiday.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get clinicHolidayRemove;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Remove this holiday?'**
  String get clinicHolidayRemoveTitle;

  /// Confirmation of removing a holiday.
  ///
  /// In en, this message translates to:
  /// **'{name} on {date} is removed.'**
  String clinicHolidayRemoveMessage({
    required String name,
    required String date,
  });

  /// Heading of the roles page.
  ///
  /// In en, this message translates to:
  /// **'Roles and access'**
  String get rolesTitle;

  /// Roles page without permission.
  ///
  /// In en, this message translates to:
  /// **'Role management is not part of your role.'**
  String get rolesNotInRole;

  /// Introduction of the roles page.
  ///
  /// In en, this message translates to:
  /// **'Roles give permissions; access to a patient also needs a relationship that the API checks on every request. Roles are granted from an employee\'s page and take effect on the next request.'**
  String get rolesIntro;

  /// Number of a role's holders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No holders} =1{1 holder} other{{count} holders}}'**
  String rolesHolders({required int count});

  /// A clinical role.
  ///
  /// In en, this message translates to:
  /// **'Granted only by the clinical director.'**
  String get rolesClinicalDirectorOnly;

  /// A role's permission keys.
  ///
  /// In en, this message translates to:
  /// **'Permissions: {list}'**
  String rolesPermissions({required String list});

  /// When and by whom a role was granted.
  ///
  /// In en, this message translates to:
  /// **'Since {date}, granted by {by}'**
  String rolesGranted({required String date, required String by});

  /// Audit category.
  ///
  /// In en, this message translates to:
  /// **'Staff'**
  String get auditCategoryStaff;

  /// Audit category.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get auditCategoryAccounts;

  /// Audit category.
  ///
  /// In en, this message translates to:
  /// **'Roles and clinical access'**
  String get auditCategoryAccess;

  /// Audit category.
  ///
  /// In en, this message translates to:
  /// **'Patients and families'**
  String get auditCategoryPatients;

  /// Audit category.
  ///
  /// In en, this message translates to:
  /// **'Allocation'**
  String get auditCategoryAllocation;

  /// Audit category.
  ///
  /// In en, this message translates to:
  /// **'Clinic settings'**
  String get auditCategoryClinic;

  /// Audit category.
  ///
  /// In en, this message translates to:
  /// **'Audit log use'**
  String get auditCategoryAudit;

  /// Audit outcome: success.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get auditOutcomeSuccess;

  /// Audit outcome: denied.
  ///
  /// In en, this message translates to:
  /// **'Refused'**
  String get auditOutcomeDenied;

  /// Audit outcome: error.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get auditOutcomeError;

  /// Audit actor account type: admin.
  ///
  /// In en, this message translates to:
  /// **'Administrative staff'**
  String get auditActorAdmin;

  /// Introduction of the audit log.
  ///
  /// In en, this message translates to:
  /// **'Search the record of who did what. Each search and each export is itself recorded. Entries never contain clinical notes, messages, tokens or passwords.'**
  String get auditIntro;

  /// Section: audit filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get auditFilters;

  /// Label: audit category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get auditCategory;

  /// Label: audit outcome.
  ///
  /// In en, this message translates to:
  /// **'Outcome'**
  String get auditOutcome;

  /// Label: audit action filter.
  ///
  /// In en, this message translates to:
  /// **'Action (optional)'**
  String get auditAction;

  /// Help text of the action filter.
  ///
  /// In en, this message translates to:
  /// **'Exact action, for example guardian_link.verify'**
  String get auditActionHelp;

  /// Label: audit actor.
  ///
  /// In en, this message translates to:
  /// **'Person who acted'**
  String get auditActor;

  /// Label: patient of an audit entry.
  ///
  /// In en, this message translates to:
  /// **'Patient'**
  String get auditPatient;

  /// Help text of the filter by the person who acted: an account (user) id, not an employee record id.
  ///
  /// In en, this message translates to:
  /// **'Optional: the complete account id of the person who acted'**
  String get auditActorHelp;

  /// Help text of the filter by patient: the patient's record id, not the patient number.
  ///
  /// In en, this message translates to:
  /// **'Optional: the complete record id of the patient'**
  String get auditPatientHelp;

  /// Label: start date of the search.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get auditFrom;

  /// Label: end date of the search, inclusive.
  ///
  /// In en, this message translates to:
  /// **'Until'**
  String get auditTo;

  /// Audit filters invalid.
  ///
  /// In en, this message translates to:
  /// **'Check the filters: ids must be complete record ids, the action looks like domain.verb, and the start is not after the end.'**
  String get auditFilterError;

  /// Runs an audit search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get auditSearch;

  /// Audit log before the first search.
  ///
  /// In en, this message translates to:
  /// **'Choose filters and press Search.'**
  String get auditNotSearched;

  /// Audit search without results.
  ///
  /// In en, this message translates to:
  /// **'No entries match the filters.'**
  String get auditEmpty;

  /// Exports the audit search.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get auditExport;

  /// Confirmation heading.
  ///
  /// In en, this message translates to:
  /// **'Export these entries?'**
  String get auditExportTitle;

  /// Confirmation of an export.
  ///
  /// In en, this message translates to:
  /// **'The file contains staff names and record ids, no clinical content. Store it securely and delete it when it is no longer needed. The export is recorded and needs a recent sign-in; at most 5000 entries.'**
  String get auditExportMessage;

  /// Shown after the export downloaded.
  ///
  /// In en, this message translates to:
  /// **'Export downloaded.'**
  String get auditExported;

  /// The export on platforms without downloads.
  ///
  /// In en, this message translates to:
  /// **'Exports are available in the web app.'**
  String get auditExportWebOnly;

  /// Label: time of an audit entry.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get auditWhen;

  /// An audit entry without a person.
  ///
  /// In en, this message translates to:
  /// **'The system'**
  String get auditSystem;

  /// The person of an audit entry.
  ///
  /// In en, this message translates to:
  /// **'{name} ({type})'**
  String auditActorValue({required String name, required String type});

  /// Label: the record of an audit entry.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get auditEntity;

  /// Label: request id of an audit entry.
  ///
  /// In en, this message translates to:
  /// **'Request id'**
  String get auditRequest;

  /// Label: IP address of an audit entry.
  ///
  /// In en, this message translates to:
  /// **'IP address'**
  String get auditIp;

  /// Label: details of an audit entry.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get auditDetails;

  /// Number of items in a queue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing waiting} =1{1 waiting} other{{count} waiting}}'**
  String queueWaiting({required int count});

  /// A queue whose screen comes later.
  ///
  /// In en, this message translates to:
  /// **'Its screen comes with appointments (M05).'**
  String get queueLaterAppointments;

  /// A queue whose screen comes later.
  ///
  /// In en, this message translates to:
  /// **'Its screen comes with messaging (M07).'**
  String get queueLaterMessages;

  /// A queue whose screen comes later.
  ///
  /// In en, this message translates to:
  /// **'Its screen comes in a later version.'**
  String get queueLaterPrivacy;

  /// Queue counts failed to load.
  ///
  /// In en, this message translates to:
  /// **'The counts could not be loaded; the queues still open.'**
  String get queueCountsUnavailable;

  /// Queues page without queues.
  ///
  /// In en, this message translates to:
  /// **'No queues for your role.'**
  String get queuesNone;

  /// Settings entry of the clinic settings.
  ///
  /// In en, this message translates to:
  /// **'Clinic details, branches, opening hours and holidays'**
  String get settingsClinicSubtitle;

  /// Settings entry of the roles page.
  ///
  /// In en, this message translates to:
  /// **'Roles, their permissions and who holds them'**
  String get settingsRolesSubtitle;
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
