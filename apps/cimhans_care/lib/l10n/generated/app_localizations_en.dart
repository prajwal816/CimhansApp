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
  String get privacyRequestCopyReference => 'Copy reference';

  @override
  String get privacyRequestReferenceCopied => 'Reference copied';

  @override
  String get privacyRequestReferenceNotCopied =>
      'The reference could not be copied. It is shown on the request.';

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

  @override
  String get actionRefresh => 'Refresh';

  @override
  String dashboardGreeting({required String name}) {
    return 'Hello, $name';
  }

  @override
  String get dashboardGreetingNoName => 'Hello';

  @override
  String dashboardTimeRange({required String start, required String end}) {
    return '$start – $end';
  }

  @override
  String dashboardDayTimeRange({
    required String day,
    required String start,
    required String end,
  }) {
    return '$day, $start – $end';
  }

  @override
  String dashboardDateRange({required String start, required String end}) {
    return '$start – $end';
  }

  @override
  String get dashboardNotConfirmed => 'Not yet confirmed by CIMHANS';

  @override
  String get appointmentStatusPending => 'Waiting for the clinic to confirm';

  @override
  String get appointmentStatusConfirmed => 'Confirmed';

  @override
  String get appointmentStatusCheckedIn => 'Checked in';

  @override
  String get appointmentStatusInProgress => 'In progress';

  @override
  String get appointmentStatusCompleted => 'Completed';

  @override
  String get appointmentStatusRescheduled => 'Rescheduled';

  @override
  String get appointmentStatusCancelled => 'Cancelled';

  @override
  String get appointmentStatusNoShow => 'Did not attend';

  @override
  String get consultationModeInPerson => 'In person';

  @override
  String get consultationModeOnline => 'Online';

  @override
  String get announcementsHeading => 'Clinic announcements';

  @override
  String get announcementsNone => 'Announcements from the clinic appear here.';

  @override
  String announcementPublished({required String date}) {
    return 'Published $date';
  }

  @override
  String get announcementsUnavailable => 'Announcements could not be loaded.';

  @override
  String get parentChildChoice => 'Showing';

  @override
  String parentChildPending({required String name}) {
    return '$name: the clinic has not verified your relationship yet. Their details appear here once it has.';
  }

  @override
  String get parentNoVerifiedChild =>
      'Your child\'s details appear here once the clinic has linked them to your account and verified your relationship.';

  @override
  String get parentNextAppointmentHeading => 'Next appointment';

  @override
  String get parentNextAppointmentNone => 'No appointment is booked.';

  @override
  String parentAppointmentWith({
    required String service,
    required String therapist,
  }) {
    return '$service with $therapist';
  }

  @override
  String get parentDueTodayHeading => 'Due today';

  @override
  String get parentDueTodayNone => 'Nothing is due today.';

  @override
  String parentDueAt({required String time}) {
    return 'Due $time';
  }

  @override
  String get parentActivitiesHeading => 'Activities this week';

  @override
  String parentActivitiesToDo({required int count}) {
    return '$count to do';
  }

  @override
  String parentActivitiesWaiting({required int count}) {
    return '$count waiting for feedback';
  }

  @override
  String parentActivitiesDone({required int count}) {
    return '$count done';
  }

  @override
  String get parentFeedbackHeading => 'Recent feedback';

  @override
  String get parentFeedbackNone =>
      'Feedback from the care team on your activities appears here.';

  @override
  String parentFeedbackByline({
    required String kind,
    required String author,
    required String date,
  }) {
    return '$kind · $author · $date';
  }

  @override
  String get feedbackKindAcknowledgement => 'Acknowledged';

  @override
  String get feedbackKindRevisionRequest => 'Asked for changes';

  @override
  String get feedbackKindClarificationRequest => 'Asked a question';

  @override
  String get feedbackKindComment => 'Comment';

  @override
  String get parentCareTeamHeading => 'Care team';

  @override
  String get parentCareTeamNone =>
      'The clinic assigns your child\'s care team.';

  @override
  String parentCareTeamRole({
    required String designation,
    required String service,
  }) {
    return '$designation, $service';
  }

  @override
  String get parentUrgentHelp => 'Need urgent help?';

  @override
  String get therapistAccessPending =>
      'Your clinical access is waiting for approval. Patient information appears here once it is approved.';

  @override
  String get therapistAccessRevoked =>
      'Your clinical access is not active, so patient information is not shown. Please speak to the clinic administration.';

  @override
  String get therapistAssignedPatients => 'Assigned patients';

  @override
  String get therapistActiveTasks => 'Active home activities';

  @override
  String get therapistAwaitingReview => 'Waiting for your review';

  @override
  String get therapistScheduleHeading => 'Today\'s appointments';

  @override
  String get therapistScheduleNone => 'No appointments today.';

  @override
  String get therapistUpcomingHeading => 'Next seven days';

  @override
  String get therapistUpcomingNone => 'No appointments in the next seven days.';

  @override
  String get therapistReviewNone =>
      'No submissions are waiting for your review.';

  @override
  String get therapistRecentHeading => 'Recent submissions';

  @override
  String get therapistRecentNone => 'Submissions from families appear here.';

  @override
  String therapistSubmittedBy({required String patient, required String date}) {
    return '$patient · sent $date';
  }

  @override
  String get therapistPatientsNone => 'No patients are assigned to you yet.';

  @override
  String therapistPatientNumber({required String number}) {
    return 'Patient number $number';
  }

  @override
  String therapistPatientsShown({required int shown, required int total}) {
    return '$shown of $total shown';
  }

  @override
  String get adminOverviewTitle => 'Clinic overview';

  @override
  String get adminNothingToShow =>
      'Nothing on this overview applies to your role.';

  @override
  String get adminPatientsHeading => 'Patients';

  @override
  String get adminPatientsRegistered => 'Registered';

  @override
  String get adminPatientsActive => 'Active';

  @override
  String get adminPatientsProspective => 'Prospective';

  @override
  String get adminEmployeesHeading => 'Employees';

  @override
  String get adminEmployeesActive => 'Active';

  @override
  String get adminEmployeesOnLeave => 'On leave';

  @override
  String get adminTherapistsWithAccess => 'Therapists with clinical access';

  @override
  String get adminAppointmentsHeading => 'Appointments';

  @override
  String get adminAppointmentsToday => 'Today';

  @override
  String get adminAppointmentsWeek => 'This week';

  @override
  String adminTodayBreakdown({
    required int completed,
    required int noShow,
    required int cancelled,
  }) {
    return 'Today: $completed completed · $noShow did not attend · $cancelled cancelled';
  }

  @override
  String get adminTherapyHeading => 'Home activities';

  @override
  String get adminTherapyActive => 'Active';

  @override
  String get adminTherapyAwaitingReview => 'Waiting for review';

  @override
  String get adminTherapyOverdue => 'Past due';

  @override
  String get adminQueuesHeading => 'Needs attention';

  @override
  String get queueBookingRequests => 'Booking requests';

  @override
  String get queueGuardianVerifications => 'Guardian verifications';

  @override
  String get queueEscalations => 'Escalations';

  @override
  String get queuePrivacyRequests => 'Privacy requests';

  @override
  String get queueInvitations => 'Open staff invitations';

  @override
  String get chartWeekTitle => 'This week, Monday to Sunday';

  @override
  String get chartConfirmed => 'Confirmed';

  @override
  String get chartCancelled => 'Cancelled';

  @override
  String get chartDay => 'Day';

  @override
  String get chartShowTable => 'Show as table';

  @override
  String get chartShowChart => 'Show as chart';

  @override
  String chartDaySummary({
    required String day,
    required int confirmed,
    required int cancelled,
  }) {
    return '$day: $confirmed confirmed, $cancelled cancelled';
  }

  @override
  String get chartNoAppointments => 'No appointments this week yet.';

  @override
  String get supportUrgentHeading => 'Urgent help';

  @override
  String get supportUrgentNone =>
      'Urgent-help numbers have not been set up yet.';

  @override
  String get supportClinicHeading => 'Clinic';

  @override
  String get supportAddress => 'Address';

  @override
  String get supportPhone => 'Phone';

  @override
  String get supportEmail => 'Email';

  @override
  String get supportWebsite => 'Website';

  @override
  String get supportHours => 'Opening hours';

  @override
  String get supportClosed => 'Closed';

  @override
  String get supportTimezone => 'Times are India Standard Time.';

  @override
  String get supportConsultations => 'Appointments';

  @override
  String get supportLanguages => 'Languages';

  @override
  String get supportNoBranch =>
      'The clinic\'s contact details are not available yet.';

  @override
  String get supportUnavailable =>
      'This app is not monitored for emergencies. The clinic\'s contact details and urgent-help numbers could not be loaded.';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTelugu => 'Telugu';

  @override
  String get languageHindi => 'Hindi';

  @override
  String signInIdleEnded({required int minutes}) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other:
          'You were signed out after $minutes minutes without activity. Please sign in again.',
      one: 'You were signed out after 1 minute without activity. Please sign in again.',
    );
    return '$_temp0';
  }

  @override
  String get problemReauthenticate =>
      'For your security, sign in again to continue.';

  @override
  String get problemStale =>
      'Someone changed this record meanwhile. Reload it and make the change again.';

  @override
  String get problemAlreadyExists =>
      'A record with these details already exists.';

  @override
  String get problemVerifiedGuardianRequired =>
      'A patient under 18 needs a verified guardian first.';

  @override
  String get problemActiveAssignments =>
      'End the patient\'s therapist assignments first.';

  @override
  String get problemExportTooLarge =>
      'Too many entries to export at once (at most 5,000). Narrow the filters.';

  @override
  String get problemForbidden => 'Your account cannot do this.';

  @override
  String get problemNotFound => 'This record was not found.';

  @override
  String get problemApprovalRequired => 'This needs another authorised person.';

  @override
  String problemWithReasons({
    required String message,
    required String reasons,
  }) {
    return '$message ($reasons)';
  }

  @override
  String get listShowMore => 'Show more';

  @override
  String get filterAny => 'Any';

  @override
  String get stepUpTitle => 'Sign in again to continue';

  @override
  String get stepUpMessage =>
      'This change needs a sign-in within the last 5 minutes. Sign in again, then make the change again.';

  @override
  String get stepUpSignIn => 'Sign in again';

  @override
  String get reasonLabel => 'Reason';

  @override
  String reasonLength({required int min, required int max}) {
    return 'Write between $min and $max characters.';
  }

  @override
  String get dateNotChosen => 'Not chosen';

  @override
  String get relationshipMother => 'Mother';

  @override
  String get relationshipFather => 'Father';

  @override
  String get relationshipLegalGuardian => 'Legal guardian';

  @override
  String get relationshipGrandparent => 'Grandparent';

  @override
  String get relationshipSibling => 'Sibling';

  @override
  String get relationshipOtherFamily => 'Other family member';

  @override
  String get relationshipCaregiver => 'Caregiver';

  @override
  String get relationshipOther => 'Other';

  @override
  String get patientStatusProspective => 'Prospective';

  @override
  String get patientStatusActive => 'Active';

  @override
  String get patientStatusOnHold => 'On hold';

  @override
  String get patientStatusDischarged => 'Discharged';

  @override
  String get patientStatusArchived => 'Archived';

  @override
  String get assignmentRolePrimary => 'Primary therapist';

  @override
  String get assignmentRoleSecondary => 'Secondary therapist';

  @override
  String get assignmentRoleAssessor => 'Assessor';

  @override
  String get divisionChildDevelopment => 'Child Development Centre';

  @override
  String get divisionPsychologyMemory => 'Psychology and Memory Clinic';

  @override
  String get divisionTraining => 'Training and Professional Development';

  @override
  String get divisionResearch => 'Research and CSR';

  @override
  String get accountStatusPending => 'Pending';

  @override
  String get accountStatusActive => 'Active';

  @override
  String get accountStatusSuspended => 'Suspended';

  @override
  String get accountStatusDeactivated => 'Deactivated';

  @override
  String get feeNotPublished => 'Fee not published';

  @override
  String feeRupees({required String amount}) {
    return '₹$amount';
  }

  @override
  String get childrenTitle => 'Your children';

  @override
  String get childrenRegister => 'Register a child';

  @override
  String get childrenEmpty =>
      'No children are linked to your account yet. Register your child to start.';

  @override
  String childPatientNumber({required String number}) {
    return 'Patient number $number';
  }

  @override
  String get childPendingGuidance =>
      'Waiting for the clinic to verify your relationship. The child\'s details appear once it is verified.';

  @override
  String get childLinkPending => 'Waiting for verification';

  @override
  String get childRejectedGuidance =>
      'The clinic could not verify this registration. Please contact the clinic, or register again with corrected details.';

  @override
  String get childLinkRejected => 'Not verified';

  @override
  String get registerChildFirstNameError =>
      'Enter the child\'s first name (up to 80 characters).';

  @override
  String fieldTooLong({required int max}) {
    return 'Up to $max characters.';
  }

  @override
  String get registerChildDateOfBirthError => 'Choose the date of birth.';

  @override
  String get registerChildRelationshipError =>
      'Choose your relationship to the child.';

  @override
  String get registerChildDuplicate =>
      'This child may already be registered. Please contact the clinic.';

  @override
  String get registerChildDoneTitle => 'Registration sent';

  @override
  String registerChildDoneMessage({required String name}) {
    return '$name is registered. The clinic will verify your relationship before the child\'s details appear in the app.';
  }

  @override
  String get registerChildBackToList => 'Back to your children';

  @override
  String get registerChildTitle => 'Register a child';

  @override
  String get registerChildIntro =>
      'Tell us about your child. The clinic verifies your relationship before you can see the child\'s records.';

  @override
  String get registerChildFirstName => 'First name';

  @override
  String get registerChildLastName => 'Last name (optional)';

  @override
  String get registerChildPreferredName => 'Preferred name (optional)';

  @override
  String get registerChildDateOfBirth => 'Date of birth';

  @override
  String get registerChildLanguage => 'Preferred language';

  @override
  String get registerChildRelationship => 'Your relationship to the child';

  @override
  String get registerChildRelationshipNote =>
      'About the relationship (optional)';

  @override
  String get registerChildConfirmTitle => 'Check the details';

  @override
  String get registerChildConfirmMessage =>
      'Please check the details above. After you confirm, the clinic will verify your relationship.';

  @override
  String get registerChildConfirm => 'Confirm registration';

  @override
  String get registerChildEdit => 'Change details';

  @override
  String get registerChildReview => 'Continue';

  @override
  String get childProfileTitle => 'Child profile';

  @override
  String get valueYes => 'Yes';

  @override
  String get valueNo => 'No';

  @override
  String get childDateOfBirth => 'Date of birth';

  @override
  String get childPatientNumberLabel => 'Patient number';

  @override
  String get childBranch => 'Branch';

  @override
  String get childYourLink => 'Your link to this child';

  @override
  String get childPrimaryGuardian => 'Primary guardian';

  @override
  String get permissionCanBook => 'Can book appointments';

  @override
  String get permissionCanViewReports => 'Can view clinical reports';

  @override
  String get permissionCanMessage => 'Can message the care team';

  @override
  String get permissionCanManageBilling => 'Can manage billing';

  @override
  String get childServices => 'Services';

  @override
  String get childServicesNone => 'No services yet.';

  @override
  String get careTeamNone => 'No therapist is assigned yet.';

  @override
  String get childOtherGuardians => 'Other guardians';

  @override
  String get childOtherGuardiansNone => 'No other verified guardians.';

  @override
  String get careTeamNoChildren =>
      'Your child\'s care team appears here once the clinic has verified your child.';

  @override
  String get careTeamChild => 'Child';

  @override
  String get careTeamLaterFeatures =>
      'Booking appointments and messaging the care team come in later updates of the app.';

  @override
  String get careTeamBookLater => 'Book an appointment (coming later)';

  @override
  String get careTeamMessageLater => 'Message (coming later)';

  @override
  String get directorySearch => 'Search by name';

  @override
  String get directorySpecialization => 'Specialisation';

  @override
  String get directoryService => 'Service';

  @override
  String get directoryLanguage => 'Language';

  @override
  String get directoryEmpty => 'No profiles match these filters.';

  @override
  String get directoryProfileTitle => 'Profile';

  @override
  String get directoryExperience => 'Experience';

  @override
  String directoryYears({required int years}) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years',
      one: '1 year',
    );
    return '$_temp0';
  }

  @override
  String get directoryCredentials => 'Verified credentials';

  @override
  String get directoryBookLater => 'Book an appointment';

  @override
  String get directoryBookLaterNote =>
      'Booking opens in a later update of the app.';

  @override
  String get navClinicalAccess => 'Clinical access';

  @override
  String get myPatientsNoAccessTitle => 'Clinical access not approved';

  @override
  String get myPatientsNoAccess =>
      'Patients appear here once the clinical director has approved your clinical access and the clinic has assigned patients to you.';

  @override
  String get patientsSearch => 'Search by name or patient number';

  @override
  String get myPatientsEmpty =>
      'No patients to show. Patients appear here when the clinic assigns them to you.';

  @override
  String myPatientsSince({required String date}) {
    return 'Since $date';
  }

  @override
  String get patientOverviewTitle => 'Patient overview';

  @override
  String get patientOverviewMyServices => 'Your services';

  @override
  String patientOverviewYou({required String name}) {
    return '$name (you)';
  }

  @override
  String get patientOverviewGuardians => 'Parents and guardians';

  @override
  String get patientOverviewNoGuardians =>
      'No verified guardians are linked yet.';

  @override
  String get patientOverviewNoContact =>
      'Messaging is not enabled for this guardian; contact them through the clinic.';

  @override
  String get patientOverviewLater => 'Coming in later versions';

  @override
  String get patientOverviewLaterIntro =>
      'These parts of the record are not in this version of the app, so nothing is shown for them yet.';

  @override
  String get patientOverviewPlans => 'Therapy plans and goals';

  @override
  String get patientOverviewActivities => 'Home activities';

  @override
  String get patientOverviewSubmissions => 'Activity submissions';

  @override
  String get patientOverviewNotes => 'Session notes';

  @override
  String get patientOverviewNotYet => 'Not available yet';

  @override
  String get clinicalAccessIntro =>
      'Approve a therapist\'s clinical access after their credentials have been checked. Approval lets them see the patients the clinic assigns to them. Revoking it hides those patients at once; the assignments stay until the clinic ends or transfers them.';

  @override
  String get employeesSearch => 'Search by name';

  @override
  String get filterStatus => 'Status';

  @override
  String get clinicalAccessEmpty => 'No therapists to show.';

  @override
  String get clinicalAccessPending => 'Waiting for approval';

  @override
  String get clinicalAccessApproved => 'Approved';

  @override
  String get clinicalAccessRevoked => 'Revoked';

  @override
  String clinicalAccessAssignments({required int count}) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active assignments',
      one: '1 active assignment',
      zero: 'No active assignments',
    );
    return '$_temp0';
  }

  @override
  String get clinicalAccessNoAccount => 'No sign-in account yet';

  @override
  String clinicalAccessApprovedOn({required String date}) {
    return 'Approved on $date';
  }

  @override
  String get clinicalAccessSelf =>
      'Your own clinical access is changed by another clinical director.';

  @override
  String get clinicalAccessApproveTitle => 'Approve clinical access?';

  @override
  String clinicalAccessApproveMessage({required String name}) {
    return '$name will see the patients the clinic assigns to them. Approve only after their credentials have been checked.';
  }

  @override
  String get clinicalAccessApprove => 'Approve';

  @override
  String get clinicalAccessRevokeTitle => 'Revoke clinical access?';

  @override
  String clinicalAccessRevokeMessage({
    required String name,
    required int count,
  }) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$name will no longer see any patient. Their $count active assignments stay until the clinic ends or transfers them.',
      one:
          '$name will no longer see any patient. Their active assignment stays until the clinic ends or transfers it.',
      zero: '$name will no longer see any patient.',
    );
    return '$_temp0';
  }

  @override
  String get clinicalAccessRevoke => 'Revoke';

  @override
  String get profileTitle => 'Professional profile';

  @override
  String get profileTileSubtitle => 'Your profile in the clinic\'s directory';

  @override
  String get profilePublished =>
      'Your profile is published in the clinic\'s directory. Changes you propose appear there after an admin approves them.';

  @override
  String get profileNotPublished =>
      'Your profile is not published in the clinic\'s directory. The clinic decides when to publish it; changes you propose also need an admin\'s approval.';

  @override
  String get profileCurrent => 'Current profile';

  @override
  String get profileName => 'Name';

  @override
  String get profileDesignation => 'Designation';

  @override
  String get profileBio => 'About you';

  @override
  String get profileEmpty => 'Not given';

  @override
  String get profileLastApproved => 'Your last proposed change was approved.';

  @override
  String profileLastRejected({required String note}) {
    return 'Your last proposed change was not approved. Note from the clinic: $note';
  }

  @override
  String get profileLastRejectedNoNote =>
      'Your last proposed change was not approved.';

  @override
  String profilePending({required String date}) {
    return 'Waiting for approval (sent $date)';
  }

  @override
  String get profileWithdraw => 'Withdraw the proposed change';

  @override
  String get profileWithdrawTitle => 'Withdraw the proposed change?';

  @override
  String get profileWithdrawMessage =>
      'The clinic will no longer review it. Your current profile stays as it is.';

  @override
  String get profileWithdrawn => 'Proposed change withdrawn.';

  @override
  String get profileProposeTitle => 'Propose a change';

  @override
  String get profileProposeIntro =>
      'Families see your changes only after an admin has approved them. Do not include personal phone numbers or email addresses.';

  @override
  String get employeeBio => 'Biography';

  @override
  String get profileExperienceYears => 'Years of experience';

  @override
  String get profileSpecializations => 'Specialisations';

  @override
  String get profileSpecializationsHelp =>
      'Separate them with commas: up to 12, each 2 to 60 characters.';

  @override
  String get profileFormInvalid =>
      'Check the form: up to 2000 characters about you, 0 to 70 years of experience, at least one language, and up to 12 specialisations of 2 to 60 characters each.';

  @override
  String get profileSubmit => 'Send for approval';

  @override
  String get profileSubmitted => 'Sent for approval.';

  @override
  String get roleParent => 'Parent or guardian';

  @override
  String get roleTherapist => 'Therapist';

  @override
  String get roleClinicalSupervisor => 'Clinical supervisor';

  @override
  String get roleClinicalDirector => 'Clinical director';

  @override
  String get roleFrontDesk => 'Front desk';

  @override
  String get roleClinicAdmin => 'Clinic administrator';

  @override
  String get roleBillingOfficer => 'Billing officer';

  @override
  String get roleSuperAdmin => 'Super administrator';

  @override
  String get rolesChanged => 'Roles updated.';

  @override
  String clinicalRolesHeld({required String roles}) {
    return 'Clinical roles: $roles';
  }

  @override
  String clinicalRoleGrantAction({required String role}) {
    return 'Grant the $role role';
  }

  @override
  String clinicalRoleRemoveAction({required String role}) {
    return 'Remove the $role role';
  }

  @override
  String clinicalRoleGrantTitle({required String role}) {
    return 'Grant the $role role?';
  }

  @override
  String clinicalRoleRevokeTitle({required String role}) {
    return 'Remove the $role role?';
  }

  @override
  String clinicalRoleGrantMessage({
    required String name,
    required String role,
  }) {
    return '$name will hold the $role role and its permissions from their next request.';
  }

  @override
  String clinicalRoleRevokeMessage({
    required String name,
    required String role,
  }) {
    return '$name will lose the $role role and its permissions from their next request.';
  }

  @override
  String get clinicalRoleGrant => 'Grant';

  @override
  String get clinicalRoleRevoke => 'Remove';

  @override
  String get actionSave => 'Save';

  @override
  String get changeSaved => 'Saved.';

  @override
  String get adminPatientsNotInRole =>
      'Patient records are not part of your role.';

  @override
  String get adminPatientsRegister => 'Register a patient';

  @override
  String get adminPatientsEmpty => 'No patients to show.';

  @override
  String get adminPatientNoNumber => 'No patient number yet';

  @override
  String adminPatientGuardianCounts({
    required int verified,
    required int pending,
  }) {
    return 'Guardians: $verified verified, $pending waiting';
  }

  @override
  String get adminPatientRegisterIntro =>
      'The patient is registered as prospective. Link a parent account and verify it next; the patient number is given on activation.';

  @override
  String get adminPatientRegistered => 'Patient registered.';

  @override
  String get adminPatientDuplicate =>
      'A patient with this name and date of birth is already registered. Search the patient list instead.';

  @override
  String get adminPatientTitle => 'Patient';

  @override
  String get adminPatientMinor => 'Minor';

  @override
  String get adminPatientRegisteredBy => 'Registered';

  @override
  String get adminPatientActivated => 'Activated';

  @override
  String adminPatientByOn({required String name, required String date}) {
    return '$name, $date';
  }

  @override
  String get adminPatientEdit => 'Edit details';

  @override
  String get adminPatientNoLinks => 'No parent account is linked yet.';

  @override
  String get adminPatientAssignments => 'Therapist assignments';

  @override
  String get adminPatientNoAssignments => 'No therapist is assigned.';

  @override
  String get allocationCreate => 'Allocate a therapist';

  @override
  String get patientActivate => 'Activate';

  @override
  String get patientHold => 'Put on hold';

  @override
  String get patientResume => 'Resume';

  @override
  String get patientDischarge => 'Discharge';

  @override
  String get patientReadmit => 'Readmit';

  @override
  String get patientArchive => 'Archive';

  @override
  String patientActivateMessage({required String name}) {
    return '$name becomes an active patient and receives a patient number. A verified guardian is needed first.';
  }

  @override
  String patientHoldMessage({required String name}) {
    return '$name is put on hold. Assignments and guardian links stay as they are.';
  }

  @override
  String patientResumeMessage({required String name}) {
    return '$name becomes active again.';
  }

  @override
  String patientDischargeMessage({required String name}) {
    return '$name is discharged. End or transfer their therapist assignments first.';
  }

  @override
  String patientReadmitMessage({required String name}) {
    return '$name becomes active again. A verified guardian is needed.';
  }

  @override
  String patientArchiveMessage({required String name}) {
    return '$name\'s record is archived and can no longer be changed. Records are never deleted. Decide guardian links that are waiting first.';
  }

  @override
  String get linkStatusPending => 'Waiting for verification';

  @override
  String get linkStatusVerified => 'Verified';

  @override
  String get linkStatusRejected => 'Not verified';

  @override
  String get linkStatusRevoked => 'Revoked';

  @override
  String get guardianCanBook => 'book appointments';

  @override
  String get guardianCanViewReports => 'view clinical reports';

  @override
  String get guardianCanMessage => 'message the care team';

  @override
  String get guardianCanManageBilling => 'manage bills';

  @override
  String get guardianNoPermissions => 'No permissions granted';

  @override
  String guardianPermissionsList({required String list}) {
    return 'May $list';
  }

  @override
  String get adminGuardianLinkAdd => 'Link a parent account';

  @override
  String adminGuardianLinkIntro({required String name}) {
    return 'The parent must already have an account. The link to $name waits for verification like any other.';
  }

  @override
  String get adminGuardianLinkEmail => 'Parent\'s account email';

  @override
  String get adminGuardianLinkFormError =>
      'Enter the parent\'s account email and choose the relationship.';

  @override
  String get adminGuardianLinkExists =>
      'This parent account is already linked to the patient.';

  @override
  String get adminGuardianLinkNoAccount =>
      'No parent account uses this email address. The parent needs to create an account first.';

  @override
  String get adminGuardianLinkAdded =>
      'Parent account linked. Verify the link next.';

  @override
  String get verifyMethodDocuments => 'Documents checked in person';

  @override
  String get verifyMethodCourtOrder => 'Court order reviewed';

  @override
  String get verifyMethodClinicRecord => 'Existing clinic record';

  @override
  String get verifyMethodOther => 'Other (described in the note)';

  @override
  String get linkEventRegistered => 'Registered by the parent';

  @override
  String get linkEventCreated => 'Added by the clinic';

  @override
  String get linkEventVerified => 'Verified';

  @override
  String get linkEventRejected => 'Not verified';

  @override
  String get linkEventRevoked => 'Revoked';

  @override
  String get linkEventUpdated => 'Permissions or details changed';

  @override
  String guardianEventBy({required String event, required String name}) {
    return '$event by $name';
  }

  @override
  String get guardianQueueIntro =>
      'A parent sees a child only after the clinic has verified the relationship. Check the documents before verifying, and record what you checked.';

  @override
  String get guardianQueueSearch => 'Search by parent or child name';

  @override
  String get guardianQueueEmpty =>
      'No relationships are waiting for verification.';

  @override
  String get guardianListEmpty => 'No guardian links to show.';

  @override
  String guardianLinkTitle({required String parent, required String patient}) {
    return '$parent → $patient';
  }

  @override
  String guardianRequestedByParent({required String date}) {
    return 'Registered by the parent on $date';
  }

  @override
  String guardianAddedByClinic({required String date}) {
    return 'Added by the clinic on $date';
  }

  @override
  String get guardianLinkHeading => 'Guardian relationship';

  @override
  String get guardianLinkChild => 'Child';

  @override
  String get guardianLinkParent => 'Parent or guardian';

  @override
  String get guardianLinkDetails => 'Relationship';

  @override
  String get guardianRelationship => 'Relationship to the child';

  @override
  String get guardianRelationshipNote => 'About the relationship';

  @override
  String get guardianOpenPatient => 'Open patient';

  @override
  String get guardianOpenParent => 'Open account';

  @override
  String get guardianPermissions => 'Permissions';

  @override
  String get guardianPermissionsIntro =>
      'Each permission is checked on its own. Changes apply to the parent\'s next request.';

  @override
  String get guardianValidity => 'Valid';

  @override
  String guardianValidFrom({required String date}) {
    return 'From $date, no end date';
  }

  @override
  String guardianValidBetween({required String from, required String until}) {
    return 'From $from until $until';
  }

  @override
  String get guardianValidUntil => 'Valid until (optional)';

  @override
  String get guardianNoEndDate => 'Remove the end date';

  @override
  String get guardianVerification => 'Verified';

  @override
  String guardianVerifiedBy({
    required String method,
    required String name,
    required String date,
  }) {
    return '$method, by $name on $date';
  }

  @override
  String get guardianRejectedReason => 'Reason not verified (staff only)';

  @override
  String get guardianRevocation => 'Revoked';

  @override
  String get guardianHistory => 'History';

  @override
  String get guardianDecide => 'Decide';

  @override
  String get guardianDecideIntro =>
      'Verify only after checking the relationship. The parent then sees the child\'s details with the permissions below.';

  @override
  String get guardianVerifyMethod => 'How was it checked?';

  @override
  String get guardianVerifyMethodError =>
      'Choose how the relationship was checked.';

  @override
  String get guardianVerifyNote => 'What was checked';

  @override
  String get guardianVerifyNoteHelp =>
      'Required, 5 to 500 characters. Describe the document, not its number.';

  @override
  String get guardianFlagBook => 'May book appointments';

  @override
  String get guardianFlagReports => 'May view clinical reports';

  @override
  String get guardianFlagMessage => 'May message the care team';

  @override
  String get guardianFlagBilling => 'May manage bills';

  @override
  String get guardianVerify => 'Verify';

  @override
  String get guardianVerifyTitle => 'Verify this relationship?';

  @override
  String guardianVerifyMessage({
    required String parent,
    required String patient,
  }) {
    return '$parent will see $patient\'s details with the permissions chosen.';
  }

  @override
  String get guardianVerified => 'Relationship verified.';

  @override
  String get guardianReject => 'Do not verify';

  @override
  String get guardianRejectTitle => 'Do not verify this relationship?';

  @override
  String get guardianRejectMessage =>
      'The parent is told only that the clinic could not verify the registration; the reason stays with the clinic.';

  @override
  String get guardianRejected => 'Marked as not verified.';

  @override
  String get guardianRevoke => 'Revoke';

  @override
  String get guardianRevokeTitle => 'Revoke this relationship?';

  @override
  String guardianRevokeMessage({
    required String parent,
    required String patient,
  }) {
    return '$parent loses access to $patient from their next request. The record of the relationship is kept.';
  }

  @override
  String get guardianRevoked => 'Relationship revoked.';

  @override
  String get parentsSearch => 'Search by name or email';

  @override
  String get parentsEmpty => 'No parent accounts to show.';

  @override
  String parentLinkCounts({required int verified, required int pending}) {
    return 'Children: $verified verified, $pending waiting';
  }

  @override
  String get parentAccountTitle => 'Parent account';

  @override
  String get parentEmail => 'Email';

  @override
  String get parentEmailVerified => 'Email confirmed';

  @override
  String get parentPhone => 'Phone';

  @override
  String get parentAccount => 'Account';

  @override
  String get parentCreated => 'Account created';

  @override
  String get parentDeactivated => 'Deactivated';

  @override
  String get parentChildren => 'Children';

  @override
  String get parentNoChildren => 'No child is linked to this account.';

  @override
  String get accountSuspend => 'Suspend';

  @override
  String get accountSuspendTitle => 'Suspend this account?';

  @override
  String get accountReactivate => 'Reactivate';

  @override
  String get accountReactivateTitle => 'Reactivate this account?';

  @override
  String get accountDeactivate => 'Deactivate';

  @override
  String get accountDeactivateTitle => 'Deactivate this account?';

  @override
  String parentSuspendMessage({required String name}) {
    return '$name is signed out and cannot sign in until the account is reactivated.';
  }

  @override
  String parentReactivateMessage({required String name}) {
    return '$name can sign in again.';
  }

  @override
  String parentDeactivateMessage({required String name}) {
    return '$name\'s account is closed for good and cannot be reactivated. Records stay. This needs a recent sign-in.';
  }

  @override
  String get actionDone => 'Done';

  @override
  String get categoryClinicalPsychologist => 'Clinical psychologist';

  @override
  String get categorySpeech => 'Speech and language pathologist';

  @override
  String get categoryOccupational => 'Occupational therapist';

  @override
  String get categoryBehavioural => 'Behavioural therapist';

  @override
  String get categorySpecialEducator => 'Special educator';

  @override
  String get categoryRehabilitation => 'Rehabilitation psychologist';

  @override
  String get categoryCounsellor => 'Child counsellor';

  @override
  String get categoryTraining => 'Training professional';

  @override
  String get categoryLeadership => 'Founding leadership';

  @override
  String get categoryAdministration => 'Administration';

  @override
  String get categoryOther => 'Other';

  @override
  String get employmentActive => 'Employed';

  @override
  String get employmentOnLeave => 'On leave';

  @override
  String get employmentInactive => 'Left the clinic';

  @override
  String get credentialDegree => 'Degree';

  @override
  String get credentialRegistration => 'Registration';

  @override
  String get credentialCertification => 'Certification';

  @override
  String get credentialLicense => 'Licence';

  @override
  String get credentialOther => 'Other';

  @override
  String get credentialUnverified => 'Not checked yet';

  @override
  String get credentialVerified => 'Checked';

  @override
  String get credentialRejected => 'Not accepted';

  @override
  String get credentialExpired => 'Expired';

  @override
  String get employeesAdd => 'Add an employee';

  @override
  String get employeesEmpty => 'No employees to show.';

  @override
  String get employeeCategory => 'Category';

  @override
  String get employeeEmployment => 'Employment';

  @override
  String get employeeNoAccount => 'No account';

  @override
  String employeeInvitation({required String status}) {
    return 'Invitation: $status';
  }

  @override
  String get employeePublished => 'In the directory';

  @override
  String get employeeNotPublished => 'Not in the directory';

  @override
  String get employeeChangeWaiting => 'Profile change waiting';

  @override
  String get employeeCreateIntro =>
      'Creating the profile grants nothing yet: no account, no clinical access and no directory entry. Those are separate steps.';

  @override
  String get employeeFormIncomplete =>
      'Enter the name, a designation (at least 2 characters), the category and at least one language. Experience must be a whole number.';

  @override
  String get employeeCreated => 'Employee added.';

  @override
  String get employeeIsClinical => 'Clinical staff';

  @override
  String get employeeIsClinicalHelp =>
      'Clinical staff can get a therapist account; clinical access still needs the clinical director\'s approval.';

  @override
  String get employeeCode => 'Employee code (optional)';

  @override
  String get employeeWorkEmail => 'Work email';

  @override
  String get employeeWorkPhone => 'Work phone (optional)';

  @override
  String get employeeCodeShown => 'Employee code';

  @override
  String get employeeWorkPhoneShown => 'Work phone';

  @override
  String get employeeWorkPhoneHelp =>
      'International format, for example +91 followed by the number. Never shown to families.';

  @override
  String get employeeJoinedOn => 'Joined on';

  @override
  String get employeeLeftOn => 'Last day';

  @override
  String get employeeInactiveHelp =>
      'Leaving ends nothing else by itself: end or transfer the employee\'s assignments, and suspend the account if needed.';

  @override
  String get employeeTitle => 'Employee';

  @override
  String get employeeConsultationModes => 'Consultation modes';

  @override
  String get employeeChangeEmployment => 'Change employment';

  @override
  String get employeeClinicalAccessNote =>
      'Only the clinical director approves or revokes clinical access. Changes here never grant it.';

  @override
  String get employeeServices => 'Services';

  @override
  String get employeeChangeServices => 'Change';

  @override
  String get employeeNoServices => 'No services assigned.';

  @override
  String get employeeServicesNonClinical =>
      'Clinical services can only be offered by clinical staff.';

  @override
  String get employeeCredentials => 'Credentials';

  @override
  String get employeeNoCredentials => 'No credentials recorded.';

  @override
  String get credentialAdd => 'Add a credential';

  @override
  String get credentialAddIntro =>
      'Record the credential\'s details; check the original document before marking it as checked. Do not upload documents here.';

  @override
  String get credentialType => 'Type';

  @override
  String get credentialTitle => 'Title';

  @override
  String get credentialTitleError => 'Enter a title of 2 to 200 characters.';

  @override
  String get credentialIssuer => 'Issued by (optional)';

  @override
  String get credentialNumber => 'Number (optional, staff only)';

  @override
  String get credentialValidUntilLabel => 'Valid until (optional)';

  @override
  String credentialValidUntil({required String date}) {
    return 'valid until $date';
  }

  @override
  String get credentialInDirectory => 'Title and issuer shown in the directory';

  @override
  String get credentialNotInDirectory => 'Not shown in the directory';

  @override
  String get credentialVerify => 'Mark as checked';

  @override
  String get credentialVerifyTitle => 'Mark this credential as checked?';

  @override
  String credentialVerifyMessage({required String title}) {
    return 'Confirm that you have seen the original of \"$title\".';
  }

  @override
  String get credentialShowInDirectory =>
      'Show its title and issuer in the directory';

  @override
  String get credentialReject => 'Not accepted';

  @override
  String get credentialRejectTitle => 'Mark this credential as not accepted?';

  @override
  String credentialRejectMessage({required String title}) {
    return '\"$title\" stays on record as not accepted.';
  }

  @override
  String get employeeDirectoryNote =>
      'Families see only approved profile details: never personal phone numbers, emails, addresses, credential numbers or internal notes.';

  @override
  String get employeeDirectoryApproved => 'Approved for the directory';

  @override
  String get employeeReviewChange => 'Review the proposed change';

  @override
  String get employeePublish => 'Publish in the directory';

  @override
  String get employeePublishTitle => 'Publish this profile?';

  @override
  String employeePublishMessage({required String name}) {
    return 'Families will see $name\'s approved profile in the directory. This grants no clinical access.';
  }

  @override
  String get employeeUnpublish => 'Remove from the directory';

  @override
  String get employeeUnpublishTitle =>
      'Remove this profile from the directory?';

  @override
  String employeeUnpublishMessage({required String name}) {
    return 'Families will no longer find $name in the directory. Assignments stay as they are.';
  }

  @override
  String get employeeAccount => 'Account';

  @override
  String get employeeNoAccountHelp =>
      'The employee creates their account from an invitation link.';

  @override
  String get employeeRoles => 'Roles';

  @override
  String get employeeRolesManage => 'Roles (security administration)';

  @override
  String get employeeClinicalRolesNote =>
      'Clinical supervisor and clinical director roles are granted by the clinical director, in Clinical access.';

  @override
  String get employeeStepUpNote =>
      'Suspending, reactivating and deactivating need a recent sign-in.';

  @override
  String employeeDeactivateMessage({required String name}) {
    return '$name\'s account is closed for good and cannot be reactivated. The employee record stays.';
  }

  @override
  String get invitationOpen => 'sent, not used yet';

  @override
  String get invitationAccepted => 'accepted';

  @override
  String get invitationRevoked => 'revoked';

  @override
  String get invitationExpired => 'expired';

  @override
  String invitationDetails({required String role, required String date}) {
    return '$role, valid until $date';
  }

  @override
  String get invitationSend => 'Create an invitation';

  @override
  String invitationIntro({required String name}) {
    return '$name receives a single-use link to create their account with the role chosen. It needs a recent sign-in.';
  }

  @override
  String get invitationRole => 'Role';

  @override
  String get invitationEmailError => 'Enter the employee\'s email address.';

  @override
  String get invitationCreatedTitle => 'Invitation created';

  @override
  String get invitationCreatedMessage =>
      'This link is shown only now. Give it to the employee yourself; anyone with it can create the account. Invitation emails come in a later version.';

  @override
  String get invitationCopy => 'Copy link';

  @override
  String get invitationCopied => 'Link copied.';

  @override
  String get invitationRevokeAction => 'Revoke the invitation';

  @override
  String get invitationRevokeTitle => 'Revoke this invitation?';

  @override
  String get invitationRevokeMessage =>
      'The link stops working at once. You can create a new invitation later.';

  @override
  String get profileChangesTitle => 'Profile changes';

  @override
  String get profileChangesIntro =>
      'Therapists propose changes to their directory profile; families see them only after approval.';

  @override
  String get profileChangesEmpty => 'No profile changes to show.';

  @override
  String profileChangeSubmitted({required String date}) {
    return 'Sent on $date';
  }

  @override
  String get profileChangeBefore => 'Now';

  @override
  String get profileChangeAfter => 'Proposed';

  @override
  String get profileChangeNoDifference =>
      'The proposal matches the current profile.';

  @override
  String get profileChangeNote => 'Note to the therapist';

  @override
  String get profileChangeWithdrawn => 'Withdrawn';

  @override
  String get profileChangeApproveTitle => 'Approve this change?';

  @override
  String profileChangeApproveMessage({required String name}) {
    return '$name\'s directory profile will show the proposed details.';
  }

  @override
  String get profileChangeRejectTitle => 'Do not approve this change?';

  @override
  String get profileChangeRejectMessage =>
      'The therapist sees your note. Their current profile stays as it is.';

  @override
  String get problemClinicalAccessNotApproved =>
      'This therapist\'s clinical access is not approved, so no patient can be assigned to them.';

  @override
  String get problemEmployeeInactive =>
      'This employee no longer works at the clinic.';

  @override
  String get problemAccountDeactivated => 'This account is deactivated.';

  @override
  String get problemInvalidStatusChange =>
      'This change is not possible in the record\'s current status. Reload the page to see it.';

  @override
  String get assignmentActive => 'Active';

  @override
  String get assignmentEnded => 'Ended';

  @override
  String get assignmentEnd => 'End';

  @override
  String get assignmentEndTitle => 'End this assignment?';

  @override
  String assignmentEndMessage({
    required String therapist,
    required String patient,
  }) {
    return '$therapist stops seeing $patient\'s record from their next request. The assignment stays in the history.';
  }

  @override
  String get assignmentEndedDone => 'Assignment ended.';

  @override
  String get assignmentTransfer => 'Transfer';

  @override
  String assignmentTransferIntro({
    required String patient,
    required String therapist,
  }) {
    return 'Choose who takes over $patient from $therapist. The current assignment ends today with your reason, and the new one starts today.';
  }

  @override
  String get assignmentTransferError =>
      'Choose a therapist and give a reason of 5 to 500 characters.';

  @override
  String get assignmentTransferred => 'Assignment transferred.';

  @override
  String get assignmentRole => 'Role in the care team';

  @override
  String assignmentPeriod({required String from, required String until}) {
    return '$from to $until';
  }

  @override
  String assignmentBy({required String name, required String date}) {
    return 'Assigned by $name on $date';
  }

  @override
  String get allocationIntro =>
      'Assign therapists to patients for a clinical service. A therapist sees a patient only with an active assignment and approved clinical access.';

  @override
  String get allocationEmpty => 'No assignments to show.';

  @override
  String get allocationNoTherapists =>
      'No therapist with approved clinical access offers this service.';

  @override
  String allocationSelected({required String name}) {
    return '$name (chosen)';
  }

  @override
  String get allocationNotAccepting => 'not taking new patients';

  @override
  String get allocationCreateIntro =>
      'Choose the patient, the clinical service and the therapist. The clinic decides who is assigned; nothing is assigned automatically.';

  @override
  String get allocationCreateIntroForPatient =>
      'Choose the clinical service and the therapist. The clinic decides who is assigned; nothing is assigned automatically.';

  @override
  String get allocationIncomplete =>
      'Choose the patient, the service and the therapist.';

  @override
  String get allocationIncompleteForPatient =>
      'Choose the service and the therapist.';

  @override
  String get allocationCreated => 'Therapist assigned.';

  @override
  String get allocationStepPatient => 'Patient';

  @override
  String get allocationStepService => 'Service';

  @override
  String get allocationStepTherapist => 'Therapist';

  @override
  String get allocationStepDetails => 'Details';

  @override
  String get allocationTherapistHelp =>
      'Only therapists with approved clinical access who offer this service are listed.';

  @override
  String get allocationChangePatient => 'Change';

  @override
  String get allocationStartsOn => 'Starts on';

  @override
  String get allocationPatientChosen => 'the chosen patient';

  @override
  String allocationSummary({
    required String patient,
    required String therapist,
  }) {
    return '$therapist will be assigned to $patient.';
  }

  @override
  String get servicesD5Notice =>
      'Fees, durations and booking settings come from CIMHANS (decision D5). Leave a value empty until the clinic has confirmed it; an empty fee is shown to families as not published.';

  @override
  String get servicesSearch => 'Search by name or code';

  @override
  String get servicesEmpty => 'No services to show.';

  @override
  String get serviceAdd => 'Add a service';

  @override
  String get serviceEdit => 'Service';

  @override
  String get serviceDivision => 'Division';

  @override
  String get serviceNoDuration => 'No duration set';

  @override
  String serviceMinutes({required int minutes}) {
    return '$minutes minutes';
  }

  @override
  String serviceUse({required int offeredBy, required int assignments}) {
    String _temp0 = intl.Intl.pluralLogic(
      offeredBy,
      locale: localeName,
      other: 'Offered by $offeredBy employees',
      one: 'Offered by 1 employee',
      zero: 'Offered by no employee',
    );
    String _temp1 = intl.Intl.pluralLogic(
      assignments,
      locale: localeName,
      other: '$assignments active assignments',
      one: '1 active assignment',
      zero: 'no active assignments',
    );
    return '$_temp0; $_temp1';
  }

  @override
  String get serviceUseLabel => 'In use';

  @override
  String get serviceActive => 'Active';

  @override
  String get serviceInactive => 'Inactive';

  @override
  String get serviceBookable => 'Parents can book';

  @override
  String get serviceNotBookable => 'Not bookable by parents';

  @override
  String get serviceReady => 'Ready for parent booking';

  @override
  String get serviceNotReady =>
      'No: it needs to be clinical and active, with a duration';

  @override
  String get serviceCode => 'Code';

  @override
  String get serviceCodeHelp =>
      'Lower-case letters, digits and underscores, for example speech_therapy. It cannot be changed later.';

  @override
  String get serviceCodeError =>
      'Enter a code of 2 to 60 lower-case letters, digits or underscores.';

  @override
  String get serviceName => 'Name';

  @override
  String get serviceNameError => 'Enter a name of 2 to 120 characters.';

  @override
  String get serviceDescription => 'Description (optional)';

  @override
  String get serviceClinical => 'Clinical service';

  @override
  String get serviceClinicalHelp =>
      'Clinical services are offered by clinical staff and can be booked once ready. It cannot be changed later.';

  @override
  String get serviceDuration => 'Default duration in minutes (optional)';

  @override
  String get serviceDurationHelp =>
      '5 to 480 minutes, as confirmed by the clinic.';

  @override
  String get serviceDurationError => 'The duration must be 5 to 480 minutes.';

  @override
  String get serviceFee => 'Fee in rupees (optional)';

  @override
  String get serviceFeeHelp =>
      'As confirmed by the clinic, for example 1500 or 1500.50. Leave empty while not confirmed.';

  @override
  String get serviceFeeError =>
      'Enter the fee as a number of rupees with up to two decimals.';

  @override
  String get serviceSortOrder => 'Position in lists';

  @override
  String get serviceSortError =>
      'The position must be a whole number from 0 to 10000.';

  @override
  String get serviceModesError => 'Choose at least one consultation mode.';

  @override
  String get serviceActiveSwitch => 'Active';

  @override
  String get serviceBookableSwitch => 'Parents can book it';

  @override
  String get serviceBookableHelp =>
      'Only an active clinical service with a duration can be bookable; the API refuses anything else.';

  @override
  String get serviceProspectiveSwitch =>
      'Families not yet registered can book it';

  @override
  String get serviceExists =>
      'A service with this code or name exists already.';

  @override
  String get clinicSettingsTitle => 'Clinic';

  @override
  String get clinicSettingsNotInRole =>
      'Clinic settings are not part of your role.';

  @override
  String get clinicNotConfirmedTitle => 'Not confirmed by CIMHANS';

  @override
  String get clinicNotConfirmed =>
      'Some clinic details are development placeholders that CIMHANS has not confirmed. Changing them here does not make them approved clinic policy.';

  @override
  String get clinicDetails => 'Clinic details';

  @override
  String get clinicDetailsError =>
      'Enter a name, a website starting with https:// (or none), at least one mode and one language.';

  @override
  String get clinicWebsite => 'Website';

  @override
  String get clinicWebsiteHelp => 'Starts with https://';

  @override
  String get clinicAddress => 'Address';

  @override
  String get clinicAddressLine1 => 'Address line 1';

  @override
  String get clinicAddressLine2 => 'Address line 2';

  @override
  String get clinicCity => 'City';

  @override
  String get clinicState => 'State';

  @override
  String get clinicPostalCode => 'PIN code';

  @override
  String get clinicBranchPhone => 'Clinic phone';

  @override
  String get clinicBranchEmail => 'Clinic email';

  @override
  String get clinicBranchActive => 'Branch active';

  @override
  String get clinicBranchIntro =>
      'These are the clinic\'s public contact details, as published by CIMHANS.';

  @override
  String get clinicBranchError =>
      'Enter a name of at least 2 characters and a phone number in international format (+91…), or none.';

  @override
  String get clinicEditBranch => 'Edit branch';

  @override
  String get clinicEditHours => 'Edit opening hours';

  @override
  String get clinicHours => 'Opening hours';

  @override
  String get clinicHoursNotSet => 'Not set';

  @override
  String clinicHoursEntry({
    required String day,
    required String opens,
    required String closes,
  }) {
    return '$day $opens–$closes';
  }

  @override
  String get clinicHoursIntro =>
      'Enter the hours CIMHANS has confirmed, as HH:MM in 24-hour time.';

  @override
  String get clinicHoursError =>
      'Each open day needs times as HH:MM, opening before closing.';

  @override
  String get clinicOpen => 'Open';

  @override
  String get clinicClosed => 'Closed';

  @override
  String get clinicOpensAt => 'Opens';

  @override
  String get clinicClosesAt => 'Closes';

  @override
  String get clinicHolidays => 'Holidays';

  @override
  String get clinicHolidaysIntro =>
      'Days the clinic is closed, from today on. Past holidays are kept as a record.';

  @override
  String get clinicNoHolidays => 'No holidays from today on.';

  @override
  String get clinicHolidayAdd => 'Add a holiday';

  @override
  String get clinicHolidayDate => 'Date';

  @override
  String get clinicHolidayName => 'Name';

  @override
  String get clinicHolidayBranchHelp =>
      'Leave the branch empty for a holiday of the whole clinic.';

  @override
  String get clinicHolidayError =>
      'Choose a date and enter a name of 2 to 120 characters.';

  @override
  String get clinicAllBranches => 'Whole clinic';

  @override
  String get clinicHolidayRemove => 'Remove';

  @override
  String get clinicHolidayRemoveTitle => 'Remove this holiday?';

  @override
  String clinicHolidayRemoveMessage({
    required String name,
    required String date,
  }) {
    return '$name on $date is removed.';
  }

  @override
  String get rolesTitle => 'Roles and access';

  @override
  String get rolesNotInRole => 'Role management is not part of your role.';

  @override
  String get rolesIntro =>
      'Roles give permissions; access to a patient also needs a relationship that the API checks on every request. Roles are granted from an employee\'s page and take effect on the next request.';

  @override
  String rolesHolders({required int count}) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count holders',
      one: '1 holder',
      zero: 'No holders',
    );
    return '$_temp0';
  }

  @override
  String get rolesClinicalDirectorOnly =>
      'Granted only by the clinical director.';

  @override
  String rolesPermissions({required String list}) {
    return 'Permissions: $list';
  }

  @override
  String rolesGranted({required String date, required String by}) {
    return 'Since $date, granted by $by';
  }

  @override
  String get auditCategoryStaff => 'Staff';

  @override
  String get auditCategoryAccounts => 'Accounts';

  @override
  String get auditCategoryAccess => 'Roles and clinical access';

  @override
  String get auditCategoryPatients => 'Patients and families';

  @override
  String get auditCategoryAllocation => 'Allocation';

  @override
  String get auditCategoryClinic => 'Clinic settings';

  @override
  String get auditCategoryAudit => 'Audit log use';

  @override
  String get auditOutcomeSuccess => 'Done';

  @override
  String get auditOutcomeDenied => 'Refused';

  @override
  String get auditOutcomeError => 'Failed';

  @override
  String get auditActorAdmin => 'Administrative staff';

  @override
  String get auditIntro =>
      'Search the record of who did what. Each search and each export is itself recorded. Entries never contain clinical notes, messages, tokens or passwords.';

  @override
  String get auditFilters => 'Filters';

  @override
  String get auditCategory => 'Category';

  @override
  String get auditOutcome => 'Outcome';

  @override
  String get auditAction => 'Action (optional)';

  @override
  String get auditActionHelp =>
      'Exact action, for example guardian_link.verify';

  @override
  String get auditActor => 'Person who acted';

  @override
  String get auditPatient => 'Patient';

  @override
  String get auditActorHelp =>
      'Optional: the complete account id of the person who acted';

  @override
  String get auditPatientHelp =>
      'Optional: the complete record id of the patient';

  @override
  String get auditFrom => 'From';

  @override
  String get auditTo => 'Until';

  @override
  String get auditFilterError =>
      'Check the filters: ids must be complete record ids, the action looks like domain.verb, and the start is not after the end.';

  @override
  String get auditSearch => 'Search';

  @override
  String get auditNotSearched => 'Choose filters and press Search.';

  @override
  String get auditEmpty => 'No entries match the filters.';

  @override
  String get auditExport => 'Export CSV';

  @override
  String get auditExportTitle => 'Export these entries?';

  @override
  String get auditExportMessage =>
      'The file contains staff names and record ids, no clinical content. Store it securely and delete it when it is no longer needed. The export is recorded and needs a recent sign-in; at most 5000 entries.';

  @override
  String get auditExported => 'Export downloaded.';

  @override
  String get auditExportWebOnly => 'Exports are available in the web app.';

  @override
  String get auditWhen => 'When';

  @override
  String get auditSystem => 'The system';

  @override
  String auditActorValue({required String name, required String type}) {
    return '$name ($type)';
  }

  @override
  String get auditEntity => 'Record';

  @override
  String get auditRequest => 'Request id';

  @override
  String get auditIp => 'IP address';

  @override
  String get auditDetails => 'Details';

  @override
  String queueWaiting({required int count}) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count waiting',
      one: '1 waiting',
      zero: 'Nothing waiting',
    );
    return '$_temp0';
  }

  @override
  String get queueLaterAppointments =>
      'Its screen comes with appointments (M05).';

  @override
  String get queueLaterMessages => 'Its screen comes with messaging (M07).';

  @override
  String get queueLaterPrivacy => 'Its screen comes in a later version.';

  @override
  String get queueCountsUnavailable =>
      'The counts could not be loaded; the queues still open.';

  @override
  String get queuesNone => 'No queues for your role.';

  @override
  String get settingsClinicSubtitle =>
      'Clinic details, branches, opening hours and holidays';

  @override
  String get settingsRolesSubtitle =>
      'Roles, their permissions and who holds them';
}
