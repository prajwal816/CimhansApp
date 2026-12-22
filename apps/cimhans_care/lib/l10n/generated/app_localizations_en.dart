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
  String get galleryNotices => 'Notices';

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
  String get gallerySampleNoticeInfo =>
      'We sent the email again. It can take a few minutes to arrive.';

  @override
  String get gallerySampleNoticeSuccess => 'Your changes were saved.';

  @override
  String get gallerySampleNoticeWarningTitle => 'Sample title';

  @override
  String get gallerySampleNoticeWarning =>
      'Something here needs your attention before you continue.';

  @override
  String get gallerySampleNoticeError =>
      'The code is not correct. Check it and try again.';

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

  @override
  String get actionBack => 'Back';

  @override
  String get actionContinue => 'Continue';

  @override
  String get actionSignOut => 'Sign out';

  @override
  String get busyLabel => 'Please wait';

  @override
  String get welcomeSignInBody =>
      'Parents, therapists and clinic staff sign in here.';

  @override
  String get welcomeSignIn => 'Sign in';

  @override
  String get welcomeCreateAccount => 'Create a parent account';

  @override
  String get welcomeStaffNote =>
      'Clinic staff join through the invitation link the clinic sends them.';

  @override
  String get emailLabel => 'Email address';

  @override
  String get passwordLabel => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get mobileNumberLabel => 'Mobile number';

  @override
  String get mobileNumberHelper =>
      'With the country code: for India, +91 and the 10-digit number.';

  @override
  String get codeLabel => '6-digit code';

  @override
  String get validationEmail =>
      'Enter an email address, for example name@example.com.';

  @override
  String get validationPasswordRequired => 'Enter your password.';

  @override
  String get validationPasswordLength => 'Use at least 8 characters.';

  @override
  String get validationCode => 'Enter the 6-digit code.';

  @override
  String get validationFullName => 'Enter your full name.';

  @override
  String get validationMobileNumber =>
      'Enter the number with the country code, for example +91 and then 10 digits.';

  @override
  String get validationAcceptDocuments =>
      'Please read and accept the documents to continue.';

  @override
  String get authFailureInvalidCredentials =>
      'The email address or password is not correct.';

  @override
  String get authFailureEmailInUse =>
      'This email address already has a sign-in. Sign in instead.';

  @override
  String get authFailureWeakPassword =>
      'Choose a longer password that is harder to guess.';

  @override
  String get authFailureInvalidEmail => 'This email address is not valid.';

  @override
  String get authFailureInvalidCode =>
      'The code is not correct or has expired. Try again, or ask for a new code.';

  @override
  String get authFailureInvalidPhoneNumber =>
      'This mobile number is not valid. Include the country code, for example +91.';

  @override
  String get authFailureTooManyRequests =>
      'Too many attempts. Please wait a few minutes and try again.';

  @override
  String get authFailureNetwork =>
      'No connection. Check your internet connection and try again.';

  @override
  String get authFailureAccountDisabled =>
      'This sign-in has been disabled. Please contact the clinic.';

  @override
  String get authFailureSignInAgain =>
      'For your security, please sign in again.';

  @override
  String get authFailureUnavailable =>
      'Sign-in is not available right now. Please try again later.';

  @override
  String get problemNetwork =>
      'We couldn\'t reach CIMHANS Care. Check your internet connection and try again.';

  @override
  String get problemUnavailable =>
      'CIMHANS Care is not available right now. Please try again later.';

  @override
  String get problemRateLimited =>
      'Too many attempts. Please wait a minute and try again.';

  @override
  String get problemGeneric => 'Something went wrong. Please try again.';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get signInSubmit => 'Sign in';

  @override
  String get signInForgotPassword => 'Forgot your password?';

  @override
  String get signInCreateAccount => 'New here? Create a parent account';

  @override
  String get signInEnded => 'You were signed out. Please sign in again.';

  @override
  String get signInCodeTitle => 'Enter your code';

  @override
  String signInCodeSentTo({required String phone}) {
    return 'We sent a 6-digit code by text message to $phone.';
  }

  @override
  String get signInCodeSent =>
      'We sent a 6-digit code by text message to your phone.';

  @override
  String get signInCodeSubmit => 'Confirm';

  @override
  String get signInCodeResend => 'Send a new code';

  @override
  String get signUpTitle => 'Create a parent account';

  @override
  String get signUpBody =>
      'First create your sign-in. We will send a link to your email address to confirm it.';

  @override
  String get signUpInvitedBody =>
      'Create your sign-in with the email address your invitation was sent to. We will send a link to that address to confirm it.';

  @override
  String get signUpInvitedTitle => 'Create your sign-in';

  @override
  String get signUpPasswordHelper => 'At least 8 characters.';

  @override
  String get signUpSubmit => 'Create sign-in';

  @override
  String get signUpHaveSignIn => 'Already have a sign-in? Sign in';

  @override
  String get verifyEmailTitle => 'Confirm your email address';

  @override
  String verifyEmailSentTo({required String email}) {
    return 'We sent a link to $email. Open it, then come back here and continue.';
  }

  @override
  String get verifyEmailSent =>
      'We sent a link to your email address. Open it, then come back here and continue.';

  @override
  String get verifyEmailContinue => 'I\'ve opened the link';

  @override
  String get verifyEmailResend => 'Send the email again';

  @override
  String get verifyEmailResent =>
      'We sent the email again. It can take a few minutes to arrive.';

  @override
  String get verifyEmailNotYet =>
      'Your email address is not confirmed yet. Open the link in the email first.';

  @override
  String get resetPasswordTitle => 'Reset your password';

  @override
  String get resetPasswordBody =>
      'Enter the email address you sign in with. If it has a sign-in, we will send it a link to choose a new password.';

  @override
  String get resetPasswordSubmit => 'Send the link';

  @override
  String get resetPasswordSent =>
      'If this address has a sign-in, we have sent a link to it. Check your email.';

  @override
  String get resetPasswordBackToSignIn => 'Back to sign in';

  @override
  String get documentsHeading => 'Documents to accept';

  @override
  String documentsVersion({required String version}) {
    return 'Version $version';
  }

  @override
  String get documentsPlaceholderTitle => 'NOT LEGAL TEXT';

  @override
  String get documentsPlaceholderBody =>
      'This is a placeholder for development and testing. The clinic\'s real document will replace it.';

  @override
  String get documentsAccept => 'I have read and accept these documents.';

  @override
  String get documentsChanged =>
      'The documents have just been updated. Please read them again.';

  @override
  String get registerTitle => 'Your details';

  @override
  String get registerBody =>
      'The clinic uses these details to contact you about your child\'s care.';

  @override
  String get registerFullNameLabel => 'Full name';

  @override
  String get registerPhoneHelper =>
      'With the country code: for India, +91 and the 10-digit number. You will confirm it with a code before your first booking.';

  @override
  String get registerSubmit => 'Create account';

  @override
  String get registerStaffNote =>
      'Invited as clinic staff? Open the link in your invitation instead.';

  @override
  String get registerUnavailable =>
      'Registration is not open yet: the clinic has not published its documents.';

  @override
  String get registerEmailInUse =>
      'This email address already belongs to an account. Sign out, then sign in with that account.';

  @override
  String get invitationTitle => 'Join CIMHANS Care';

  @override
  String get invitationBody =>
      'You have been invited to join CIMHANS Care as clinic staff. Create your sign-in with the email address the invitation was sent to, or sign in if you already have one.';

  @override
  String get invitationCreateSignIn => 'Create sign-in';

  @override
  String get invitationSignIn => 'I already have a sign-in';

  @override
  String get invitationAcceptBody =>
      'Accept the documents below to finish setting up your staff account.';

  @override
  String get invitationAccept => 'Accept invitation';

  @override
  String get invitationInvalid =>
      'This invitation link is no longer valid. It may have expired or already been used. Ask the clinic for a new invitation.';

  @override
  String get invitationEmailMismatch =>
      'This invitation was sent to a different email address. Sign out, then sign in with that address.';

  @override
  String get invitationMissingToken =>
      'This link is incomplete. Open the link in your invitation email again.';

  @override
  String get secondFactorTitle => 'Add a second step to signing in';

  @override
  String get secondFactorBody =>
      'Staff accounts need a code sent by text message each time they sign in. Enter the mobile number that should receive it.';

  @override
  String get secondFactorSendCode => 'Send code';

  @override
  String secondFactorCodeSentTo({required String phone}) {
    return 'Enter the 6-digit code we sent to $phone.';
  }

  @override
  String get secondFactorConfirm => 'Confirm';

  @override
  String get secondFactorOtherNumber => 'Use another number';

  @override
  String get secondFactorOptionalBody =>
      'Each time you sign in, a code will also be sent by text message to this number, so that your password alone does not open your account. Enter the mobile number that should receive it.';

  @override
  String get consentsTitle => 'Updated documents';

  @override
  String get consentsBody =>
      'The clinic has published new versions of these documents. Read and accept them to continue.';

  @override
  String get consentsSubmit => 'Accept and continue';

  @override
  String get loadingSignIn => 'Signing you in…';

  @override
  String get sessionErrorTitle => 'We couldn\'t open your account';

  @override
  String get sessionErrorInactive =>
      'This account is not active. Please contact the clinic.';

  @override
  String settingsSignedInAs({required String name}) {
    return 'Signed in as $name';
  }

  @override
  String get settingsSignOutEverywhere => 'Sign out of all devices';

  @override
  String get settingsSignOutEverywhereHelp =>
      'Ends your sign-in on every phone and computer, including this one.';

  @override
  String get settingsSignOutEverywhereTitle => 'Sign out of all devices?';

  @override
  String get settingsSignOutEverywhereMessage =>
      'You will need to sign in again on every device, including this one.';

  @override
  String get settingsSignOutEverywhereConfirm => 'Sign out everywhere';

  @override
  String get settingsLater =>
      'Other settings will be added in a later version of the app.';

  @override
  String get settingsSecondFactorHeading => 'Second step at sign-in';

  @override
  String settingsSecondFactorOn({required String ending}) {
    return 'Each sign-in also needs a code sent by text message to the number ending in $ending.';
  }

  @override
  String get settingsSecondFactorOff =>
      'You sign in with your password only. You can add a code sent by text message to each sign-in.';

  @override
  String get settingsSecondFactorStaff =>
      'Staff accounts always need this second step.';

  @override
  String get settingsSecondFactorAdd => 'Add a second step';

  @override
  String get settingsSecondFactorRemove => 'Remove the second step';

  @override
  String get settingsSecondFactorRemoveTitle => 'Remove the second step?';

  @override
  String get settingsSecondFactorRemoveMessage =>
      'Your password alone will then open your account. You may have to sign in again.';

  @override
  String get settingsSecondFactorRemoveConfirm => 'Remove';

  @override
  String get settingsPrivacyHeading => 'Privacy and data';

  @override
  String get settingsPrivacyBody =>
      'Ask the clinic for a copy of your information or a correction, to delete your account or to withdraw a consent, or make a complaint.';

  @override
  String get settingsPrivacyRequests => 'Privacy requests';

  @override
  String get privacyRequestsBackToSettings => 'Back to Settings';

  @override
  String get privacyRequestsTitle => 'Privacy requests';

  @override
  String get privacyRequestsIntro =>
      'Requests to the clinic about the personal information CIMHANS Care holds about you. Each one is recorded with a reference, and its status is shown here.';

  @override
  String get privacyRequestsHandlingPlaceholder =>
      'NOT LEGAL TEXT. The clinic has not yet confirmed how it handles these requests or how long they take. Until it has, the app promises no response time.';

  @override
  String get privacyRequestsNew => 'New request';

  @override
  String get privacyRequestsHistoryHeading => 'Your requests';

  @override
  String get privacyRequestsEmpty => 'You have not sent any privacy requests.';

  @override
  String get privacyRequestsLoadMore => 'Show earlier requests';

  @override
  String privacyRequestSentAt({required String date}) {
    return 'Sent $date';
  }

  @override
  String privacyRequestClosedAt({required String date}) {
    return 'Closed $date';
  }

  @override
  String privacyRequestReference({required String reference}) {
    return 'Reference: $reference';
  }

  @override
  String get privacyKindAccess => 'A copy of my information';

  @override
  String get privacyKindCorrection => 'Correct my information';

  @override
  String get privacyKindErasure => 'Erase my information';

  @override
  String get privacyKindAccountDeletion => 'Delete my account';

  @override
  String get privacyKindConsentWithdrawal => 'Withdraw a consent';

  @override
  String get privacyKindGrievance => 'A complaint';

  @override
  String get privacyKindNomination => 'Nominate someone';

  @override
  String get privacyKindAccessHelp =>
      'Ask for the personal information the app holds about you.';

  @override
  String get privacyKindCorrectionHelp =>
      'Say what is wrong and what it should be.';

  @override
  String get privacyKindAccountDeletionHelp =>
      'Ask the clinic to close your account. It stays open until the clinic has handled the request.';

  @override
  String get privacyKindConsentWithdrawalHelp =>
      'Say which consent you withdraw.';

  @override
  String get privacyKindGrievanceHelp =>
      'About how your personal information is handled.';

  @override
  String get privacyStatusSubmitted => 'Submitted';

  @override
  String get privacyStatusInReview => 'In review';

  @override
  String get privacyStatusCompleted => 'Completed';

  @override
  String get privacyStatusRejected => 'Declined';

  @override
  String get privacyStatusWithdrawn => 'Withdrawn';

  @override
  String get privacyRequestNewTitle => 'New privacy request';

  @override
  String get privacyRequestKindLabel => 'What would you like to ask for?';

  @override
  String get privacyRequestDetailsLabel => 'Details (optional)';

  @override
  String privacyRequestDetailsHelp({required int max}) {
    return 'Up to $max characters. Please leave out health and therapy details: clinic administrators read these requests.';
  }

  @override
  String get privacyRequestSubmit => 'Send request';

  @override
  String get validationPrivacyRequestKind =>
      'Choose what you would like to ask for.';

  @override
  String validationPrivacyRequestDetailsTooLong({required int max}) {
    return 'Use at most $max characters.';
  }

  @override
  String get privacyRequestDeleteTitle => 'Ask to delete your account?';

  @override
  String get privacyRequestDeleteMessage =>
      'This sends a request to the clinic. Nothing is deleted now, and your account stays open until the clinic has handled the request.';

  @override
  String get privacyRequestSentTitle => 'Request sent';

  @override
  String get privacyRequestSentBody =>
      'Your request is recorded. Its status is shown under Privacy requests.';

  @override
  String get privacyRequestBackToList => 'Back to privacy requests';
}
