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
