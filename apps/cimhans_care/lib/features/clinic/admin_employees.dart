import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/clinic/therapist_clinic.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Employees (M04-A): profiles, employment, services, credentials, directory approval, invitations,
// account status and roles. Each status stays separate: creating an employee grants nothing,
// publishing grants no clinical access, and only the clinical director approves clinical access.

abstract final class AdminEmployeesPaths {
  static const String list = '/admin/more/employees';
  static const String create = '/admin/more/employees/new';
  static const String profileChanges = '/admin/more/employees/profile-changes';
  static String employee(String id) => '/admin/more/employees/$id';
}

/// Non-clinical roles an admin with `roles.manage` grants, by account type (M02).
const Map<api.StaffAccountType, List<String>> _grantableRoles =
    <api.StaffAccountType, List<String>>{
      api.StaffAccountType.therapist: <String>['therapist'],
      api.StaffAccountType.admin: <String>[
        'front_desk',
        'clinic_admin',
        'billing_officer',
        'super_admin',
      ],
    };

String directoryCategoryLabel(
  AppLocalizations l10n,
  api.DirectoryCategory category,
) => switch (category) {
  api.DirectoryCategory.clinicalPsychologist =>
    l10n.categoryClinicalPsychologist,
  api.DirectoryCategory.speechLanguagePathologist => l10n.categorySpeech,
  api.DirectoryCategory.occupationalTherapist => l10n.categoryOccupational,
  api.DirectoryCategory.behavioralTherapist => l10n.categoryBehavioural,
  api.DirectoryCategory.specialEducator => l10n.categorySpecialEducator,
  api.DirectoryCategory.rehabilitationPsychologist =>
    l10n.categoryRehabilitation,
  api.DirectoryCategory.childCounsellor => l10n.categoryCounsellor,
  api.DirectoryCategory.trainingProfessional => l10n.categoryTraining,
  api.DirectoryCategory.foundingLeadership => l10n.categoryLeadership,
  api.DirectoryCategory.administration => l10n.categoryAdministration,
  api.DirectoryCategory.other => l10n.categoryOther,
};

String employmentStatusLabel(
  AppLocalizations l10n,
  api.EmploymentStatus status,
) => switch (status) {
  api.EmploymentStatus.active => l10n.employmentActive,
  api.EmploymentStatus.onLeave => l10n.employmentOnLeave,
  api.EmploymentStatus.inactive => l10n.employmentInactive,
};

StatusTone _employmentTone(api.EmploymentStatus status) => switch (status) {
  api.EmploymentStatus.active => StatusTone.success,
  api.EmploymentStatus.onLeave => StatusTone.warning,
  api.EmploymentStatus.inactive => StatusTone.neutral,
};

String _credentialTypeLabel(AppLocalizations l10n, api.CredentialType type) =>
    switch (type) {
      api.CredentialType.degree => l10n.credentialDegree,
      api.CredentialType.registration => l10n.credentialRegistration,
      api.CredentialType.certification => l10n.credentialCertification,
      api.CredentialType.license => l10n.credentialLicense,
      api.CredentialType.other => l10n.credentialOther,
    };

(String, StatusTone) _credentialStatus(
  AppLocalizations l10n,
  api.CredentialStatus status,
) => switch (status) {
  api.CredentialStatus.unverified => (
    l10n.credentialUnverified,
    StatusTone.warning,
  ),
  api.CredentialStatus.verified => (
    l10n.credentialVerified,
    StatusTone.success,
  ),
  api.CredentialStatus.rejected => (l10n.credentialRejected, StatusTone.error),
  api.CredentialStatus.expired => (l10n.credentialExpired, StatusTone.neutral),
};

String _invitationStatusLabel(
  AppLocalizations l10n,
  api.InvitationStatus status,
) => switch (status) {
  api.InvitationStatus.open => l10n.invitationOpen,
  api.InvitationStatus.accepted => l10n.invitationAccepted,
  api.InvitationStatus.revoked => l10n.invitationRevoked,
  api.InvitationStatus.expired => l10n.invitationExpired,
};

/// The employee list.
class EmployeesPage extends ConsumerStatefulWidget {
  const EmployeesPage({super.key});

  @override
  ConsumerState<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends ConsumerState<EmployeesPage> {
  String _q = '';
  api.DirectoryCategory? _category;
  api.EmploymentStatus? _status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navEmployees,
      actions: <Widget>[
        FilledButton.icon(
          onPressed: () => context.go(AdminEmployeesPaths.create),
          icon: const Icon(Icons.person_add_alt_outlined),
          label: Text(l10n.employeesAdd),
        ),
        OutlinedButton.icon(
          onPressed: () => context.go(AdminEmployeesPaths.profileChanges),
          icon: const Icon(Icons.rate_review_outlined),
          label: Text(l10n.profileChangesTitle),
        ),
      ],
      children: <Widget>[
        SearchField(
          label: l10n.employeesSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        FilterChoice<api.DirectoryCategory>(
          label: l10n.employeeCategory,
          value: _category,
          options: api.DirectoryCategory.values,
          optionLabel: (value) => directoryCategoryLabel(l10n, value),
          onChanged: (value) => setState(() => _category = value),
        ),
        formGap,
        FilterChoice<api.EmploymentStatus>(
          label: l10n.employeeEmployment,
          value: _status,
          options: api.EmploymentStatus.values,
          optionLabel: (value) => employmentStatusLabel(l10n, value),
          onChanged: (value) => setState(() => _status = value),
        ),
        formGap,
        PagedList<api.EmployeeSummaryDto>(
          key: ValueKey<String>('$_q|$_category|$_status'),
          emptyMessage: l10n.employeesEmpty,
          emptyIcon: Icons.badge_outlined,
          load: (client, cursor) async {
            final page = await client.admin.adminEmployeesList(
              cursor: cursor,
              q: _q.isEmpty ? null : _q,
              category: _category,
              employmentStatus: _status,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, employee) => ListRow(
            title: employee.fullName,
            lines: <String>[
              employee.designation,
              <String>[
                if (employee.account == null)
                  employee.invitation == null
                      ? l10n.employeeNoAccount
                      : l10n.employeeInvitation(
                          status: _invitationStatusLabel(
                            l10n,
                            employee.invitation!.status,
                          ),
                        )
                else
                  accountStatusLabel(l10n, employee.account!.status),
                // Null for non-clinical staff (no therapist profile).
                if (employee.clinicalAccess case final access?)
                  clinicalAccessStateLabel(l10n, access),
                employee.directoryPublished
                    ? l10n.employeePublished
                    : l10n.employeeNotPublished,
                if (employee.pendingProfileChange) l10n.employeeChangeWaiting,
              ].join(' · '),
            ],
            status: StatusChip(
              label: employmentStatusLabel(l10n, employee.employmentStatus),
              tone: _employmentTone(employee.employmentStatus),
            ),
            onTap: () => context.go(AdminEmployeesPaths.employee(employee.id)),
          ),
        ),
      ],
    );
  }
}

/// Languages as switchable chips (at least one).
class _LanguageChips extends StatelessWidget {
  const _LanguageChips({required this.selected, required this.onChanged});

  final Set<api.Language> selected;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.directoryLanguage,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        Wrap(
          spacing: CimhansSpacing.xs,
          children: <Widget>[
            for (final language in api.Language.values)
              FilterChip(
                label: Text(languageName(l10n, language)),
                selected: selected.contains(language),
                onSelected: (value) {
                  value ? selected.add(language) : selected.remove(language);
                  onChanged();
                },
              ),
          ],
        ),
      ],
    );
  }
}

String? _text(TextEditingController controller) {
  final value = controller.text.trim();
  return value.isEmpty ? null : value;
}

/// A new employee profile. It grants nothing: no account, no clinical access, not published.
class EmployeeCreatePage extends ConsumerStatefulWidget {
  const EmployeeCreatePage({super.key});

  @override
  ConsumerState<EmployeeCreatePage> createState() => _EmployeeCreatePageState();
}

class _EmployeeCreatePageState extends ConsumerState<EmployeeCreatePage> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _designation = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _bio = TextEditingController();
  final TextEditingController _experience = TextEditingController();
  api.DirectoryCategory? _category;
  bool _isClinical = false;
  String? _joinedOn;
  final Set<api.Language> _languages = <api.Language>{api.Language.en};
  String? _failure;
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _name,
      _designation,
      _code,
      _email,
      _phone,
      _bio,
      _experience,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final experienceText = _experience.text.trim();
    final experience = experienceText.isEmpty
        ? null
        : int.tryParse(experienceText);
    if (_name.text.trim().isEmpty ||
        _designation.text.trim().length < 2 ||
        _category == null ||
        _languages.isEmpty ||
        (experienceText.isNotEmpty && experience == null)) {
      setState(() => _failure = l10n.employeeFormIncomplete);
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final created = await sendChange(
        ref,
        (client) => client.admin.adminEmployeesCreate(
          body: api.CreateEmployeeDto(
            fullName: _name.text.trim(),
            designation: _designation.text.trim(),
            category: _category!,
            isClinical: _isClinical,
            employeeCode: _text(_code),
            workEmail: _text(_email),
            workPhoneE164: _text(_phone),
            joinedOn: _joinedOn,
            languages: _languages.toList(),
            bio: _text(_bio),
            experienceYears: experience,
          ),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(l10n.employeeCreated)));
        context.go(AdminEmployeesPaths.employee(created.id));
      }
    } on ApiProblem catch (problem) {
      await recheckSession(ref, problem);
      if (mounted) {
        setState(() {
          _busy = false;
          _failure = clinicProblemMessage(l10n, problem);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    return ClinicPage(
      title: l10n.employeesAdd,
      backLabel: l10n.navEmployees,
      backPath: AdminEmployeesPaths.list,
      maxWidth: 640,
      children: <Widget>[
        Text(l10n.employeeCreateIntro),
        formGap,
        if (_failure != null) ...<Widget>[
          NoticeBanner(
            message: _failure!,
            tone: StatusTone.error,
            liveRegion: true,
          ),
          formGap,
        ],
        LabeledTextField(label: l10n.profileName, controller: _name),
        formGap,
        LabeledTextField(
          label: l10n.profileDesignation,
          controller: _designation,
        ),
        formGap,
        FilterChoice<api.DirectoryCategory>(
          label: l10n.employeeCategory,
          value: _category,
          allowAny: false,
          options: api.DirectoryCategory.values,
          optionLabel: (value) => directoryCategoryLabel(l10n, value),
          onChanged: (value) => setState(() => _category = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.employeeIsClinical),
          subtitle: Text(l10n.employeeIsClinicalHelp),
          value: _isClinical,
          onChanged: (value) => setState(() => _isClinical = value),
        ),
        LabeledTextField(label: l10n.employeeCode, controller: _code),
        formGap,
        LabeledTextField(
          label: l10n.employeeWorkEmail,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
        ),
        formGap,
        LabeledTextField(
          label: l10n.employeeWorkPhone,
          helperText: l10n.employeeWorkPhoneHelp,
          controller: _phone,
          keyboardType: TextInputType.phone,
        ),
        formGap,
        DateField(
          label: l10n.employeeJoinedOn,
          value: _joinedOn,
          first: DateTime(1990),
          last: DateTime(today.year + 1, today.month, today.day),
          onChanged: (value) => setState(() => _joinedOn = value),
        ),
        formGap,
        _LanguageChips(selected: _languages, onChanged: () => setState(() {})),
        formGap,
        LabeledTextField(
          label: l10n.employeeBio,
          controller: _bio,
          maxLines: 4,
        ),
        formGap,
        LabeledTextField(
          label: l10n.profileExperienceYears,
          controller: _experience,
          keyboardType: TextInputType.number,
        ),
        formGap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(l10n.employeesAdd),
          ),
        ),
      ],
    );
  }
}

/// One employee and everything the clinic manages about them.
class EmployeeDetailPage extends ConsumerStatefulWidget {
  const EmployeeDetailPage({super.key, required this.employeeId});

  final String employeeId;

  @override
  ConsumerState<EmployeeDetailPage> createState() => _EmployeeDetailPageState();
}

class _EmployeeDetailPageState extends ConsumerState<EmployeeDetailPage> {
  int _generation = 0;

  void _reload() => setState(() => _generation++);

  Future<void> _run<T>(
    Future<T> Function(api.CimhansApi client) change, {
    String? done,
  }) async {
    final l10n = AppLocalizations.of(context);
    final result = await runChange(
      context,
      ref,
      change,
      done: done ?? l10n.changeSaved,
    );
    if (result != null && mounted) {
      _reload();
    }
  }

  Future<void> _confirmThen<T>(
    String title,
    String message,
    String confirmLabel,
    Future<T> Function(api.CimhansApi client) change, {
    bool destructive = false,
  }) async {
    final confirmed = await showConfirmationDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: destructive,
    );
    if (confirmed && mounted) {
      await _run(change);
    }
  }

  Future<void> _editDetails(api.EmployeeDto employee) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EmployeeEditDialog(employee: employee),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).changeSaved)),
      );
      _reload();
    }
  }

  Future<void> _employment(api.EmployeeDto employee) async {
    final l10n = AppLocalizations.of(context);
    var status = employee.employmentStatus;
    String? leftOn;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.employeeEmployment),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                RadioGroup<api.EmploymentStatus>(
                  groupValue: status,
                  onChanged: (value) =>
                      setDialogState(() => status = value ?? status),
                  child: Column(
                    children: <Widget>[
                      for (final option in api.EmploymentStatus.values)
                        RadioListTile<api.EmploymentStatus>(
                          contentPadding: EdgeInsets.zero,
                          value: option,
                          title: Text(employmentStatusLabel(l10n, option)),
                        ),
                    ],
                  ),
                ),
                if (status == api.EmploymentStatus.inactive) ...<Widget>[
                  Text(l10n.employeeInactiveHelp),
                  formGap,
                  DateField(
                    label: l10n.employeeLeftOn,
                    value: leftOn,
                    first: DateTime(1990),
                    last: clinicToday(context),
                    onChanged: (value) => setDialogState(() => leftOn = value),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.actionSave),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _run(
      (client) => client.admin.adminEmployeesSetEmployment(
        id: employee.id,
        body: api.SetEmploymentDto(
          status: status,
          leftOn: status == api.EmploymentStatus.inactive ? leftOn : null,
        ),
      ),
    );
  }

  Future<void> _services(api.EmployeeDto employee) async {
    final l10n = AppLocalizations.of(context);
    final codes = await showDialog<List<String>>(
      context: context,
      builder: (_) => _ServicesDialog(
        selected: employee.serviceList.map((service) => service.code).toSet(),
        isClinical: employee.isClinical,
      ),
    );
    if (codes == null || !mounted) {
      return;
    }
    await _run(
      (client) => client.admin.adminEmployeesSetServices(
        id: employee.id,
        body: api.SetEmployeeServicesDto(serviceCodes: codes),
      ),
      done: l10n.changeSaved,
    );
  }

  Future<void> _addCredential(api.EmployeeDto employee) async {
    final body = await showDialog<api.CreateCredentialDto>(
      context: context,
      builder: (_) => const _CredentialDialog(),
    );
    if (body != null && mounted) {
      await _run(
        (client) => client.admin.adminEmployeesAddCredential(
          id: employee.id,
          body: body,
        ),
      );
    }
  }

  Future<void> _verifyCredential(
    api.EmployeeDto employee,
    api.CredentialDto credential,
  ) async {
    final l10n = AppLocalizations.of(context);
    var show = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.credentialVerifyTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.credentialVerifyMessage(title: credential.title)),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.credentialShowInDirectory),
                value: show,
                onChanged: (value) => setDialogState(() => show = value),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.credentialVerify),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted) {
      await _run(
        (client) => client.admin.adminEmployeesVerifyCredential(
          id: employee.id,
          credentialId: credential.id,
          body: api.VerifyCredentialDto(showInDirectory: show),
        ),
      );
    }
  }

  Future<void> _deactivate(api.EmployeeDto employee) async {
    final l10n = AppLocalizations.of(context);
    final account = employee.account;
    if (account == null) {
      return;
    }
    final reason = await showReasonDialog(
      context,
      title: l10n.accountDeactivateTitle,
      message: l10n.employeeDeactivateMessage(name: employee.fullName),
      confirmLabel: l10n.accountDeactivate,
      destructive: true,
    );
    if (reason != null && mounted) {
      await _run(
        (client) => client.admin.adminUsersDeactivate(
          userId: account.userId,
          body: api.DeactivateAccountDto(reason: reason),
        ),
      );
    }
  }

  Future<void> _invite(api.EmployeeDto employee) async {
    final l10n = AppLocalizations.of(context);
    final body = await showDialog<api.CreateInvitationDto>(
      context: context,
      builder: (_) => _InviteDialog(employee: employee),
    );
    if (body == null || !mounted) {
      return;
    }
    final created = await runChange(
      context,
      ref,
      (client) => client.admin.adminInvitationsCreate(body: body),
    );
    if (created == null || !mounted) {
      return;
    }
    final link = kIsWeb
        ? Uri.base.resolve(AppPaths.invitationWith(created.token)).toString()
        : AppPaths.invitationWith(created.token);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.invitationCreatedTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l10n.invitationCreatedMessage),
            formGap,
            SelectableText(link),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: link));
              if (dialogContext.mounted) {
                ScaffoldMessenger.maybeOf(
                  dialogContext,
                )?.showSnackBar(SnackBar(content: Text(l10n.invitationCopied)));
              }
            },
            child: Text(l10n.invitationCopy),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.actionDone),
          ),
        ],
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.employeeTitle,
      backLabel: l10n.navEmployees,
      backPath: AdminEmployeesPaths.list,
      children: <Widget>[
        Loader<api.EmployeeDto>(
          key: ValueKey<String>('${widget.employeeId}|$_generation'),
          notFoundPath: AdminEmployeesPaths.list,
          load: (client) =>
              client.admin.adminEmployeesGet(id: widget.employeeId),
          builder: (context, employee, reload) =>
              _content(context, l10n, employee),
        ),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    AppLocalizations l10n,
    api.EmployeeDto employee,
  ) {
    final account = employee.account;
    final therapist = employee.therapist;
    final active = employee.employmentStatus != api.EmploymentStatus.inactive;
    final canInvite = holds(ref, Permissions.invitationsManage);
    final canManageRoles = holds(ref, Permissions.rolesManage);
    final canDeactivate = holds(ref, Permissions.usersManageSecurity);
    final openInvitation = employee.invitations
        .where((invitation) => invitation.status == api.InvitationStatus.open)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClinicSection(
          title: employee.fullName,
          trailing: StatusChip(
            label: employmentStatusLabel(l10n, employee.employmentStatus),
            tone: _employmentTone(employee.employmentStatus),
          ),
          children: <Widget>[
            LabelValue(l10n.profileDesignation, employee.designation),
            LabelValue(
              l10n.employeeCategory,
              directoryCategoryLabel(l10n, employee.category),
            ),
            LabelValue(
              l10n.employeeIsClinical,
              employee.isClinical ? l10n.valueYes : l10n.valueNo,
            ),
            if (employee.employeeCode != null)
              LabelValue(l10n.employeeCodeShown, employee.employeeCode!),
            if (employee.workEmail != null)
              LabelValue(l10n.employeeWorkEmail, employee.workEmail!),
            if (employee.workPhoneE164 != null)
              LabelValue(l10n.employeeWorkPhoneShown, employee.workPhoneE164!),
            if (employee.joinedOn != null)
              LabelValue(
                l10n.employeeJoinedOn,
                readableDate(employee.joinedOn!, l10n.localeName),
              ),
            if (employee.leftOn != null)
              LabelValue(
                l10n.employeeLeftOn,
                readableDate(employee.leftOn!, l10n.localeName),
              ),
            LabelValue(
              l10n.directoryLanguage,
              employee.languages
                  .map((value) => languageName(l10n, value))
                  .join(', '),
            ),
            LabelValue(
              l10n.directoryExperience,
              employee.experienceYears == null
                  ? l10n.profileEmpty
                  : l10n.directoryYears(years: employee.experienceYears!),
            ),
            LabelValue(l10n.employeeBio, employee.bio ?? l10n.profileEmpty),
            if (therapist != null) ...<Widget>[
              LabelValue(
                l10n.directorySpecialization,
                therapist.specializations.isEmpty
                    ? l10n.profileEmpty
                    : therapist.specializations.join(', '),
              ),
              LabelValue(
                l10n.employeeConsultationModes,
                therapist.consultationModes
                    .map((mode) => consultationModeLabel(l10n, mode))
                    .join(', '),
              ),
            ],
            buttonGap,
            Wrap(
              spacing: CimhansSpacing.xs,
              runSpacing: CimhansSpacing.xs,
              children: <Widget>[
                if (active)
                  OutlinedButton(
                    onPressed: () => _editDetails(employee),
                    child: Text(l10n.adminPatientEdit),
                  ),
                OutlinedButton(
                  onPressed: () => _employment(employee),
                  child: Text(l10n.employeeChangeEmployment),
                ),
              ],
            ),
          ],
        ),
        if (employee.clinicalAccess case final access?)
          ClinicSection(
            title: l10n.navClinicalAccess,
            trailing: StatusChip(
              label: clinicalAccessStateLabel(l10n, access),
              tone: clinicalAccessTone(access),
            ),
            children: <Widget>[Text(l10n.employeeClinicalAccessNote)],
          ),
        ClinicSection(
          title: l10n.employeeServices,
          trailing: active
              ? TextButton(
                  onPressed: () => _services(employee),
                  child: Text(l10n.employeeChangeServices),
                )
              : null,
          children: <Widget>[
            if (employee.serviceList.isEmpty) Text(l10n.employeeNoServices),
            for (final service in employee.serviceList) Text(service.name),
          ],
        ),
        ClinicSection(
          title: l10n.employeeCredentials,
          trailing: active
              ? TextButton.icon(
                  onPressed: () => _addCredential(employee),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.credentialAdd),
                )
              : null,
          children: <Widget>[
            if (employee.credentialList.isEmpty)
              Text(l10n.employeeNoCredentials),
            for (final credential in employee.credentialList)
              _CredentialRow(
                credential: credential,
                onVerify: credential.status == api.CredentialStatus.unverified
                    ? () => _verifyCredential(employee, credential)
                    : null,
                onReject: credential.status == api.CredentialStatus.unverified
                    ? () => _confirmThen(
                        l10n.credentialRejectTitle,
                        l10n.credentialRejectMessage(title: credential.title),
                        l10n.credentialReject,
                        (client) => client.admin.adminEmployeesRejectCredential(
                          id: employee.id,
                          credentialId: credential.id,
                        ),
                        destructive: true,
                      )
                    : null,
              ),
          ],
        ),
        ClinicSection(
          title: l10n.navDirectory,
          trailing: StatusChip(
            label: employee.directoryPublished
                ? l10n.employeePublished
                : l10n.employeeNotPublished,
            tone: employee.directoryPublished
                ? StatusTone.success
                : StatusTone.neutral,
          ),
          children: <Widget>[
            Text(l10n.employeeDirectoryNote),
            if (employee.directoryApprovedAt != null)
              LabelValue(
                l10n.employeeDirectoryApproved,
                ClinicTime.date(employee.directoryApprovedAt!, l10n.localeName),
              ),
            if (employee.pendingProfileChange)
              Padding(
                padding: const EdgeInsets.only(top: CimhansSpacing.xs),
                child: TextButton(
                  onPressed: () =>
                      context.go(AdminEmployeesPaths.profileChanges),
                  child: Text(l10n.employeeReviewChange),
                ),
              ),
            buttonGap,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: employee.directoryPublished
                  ? OutlinedButton(
                      onPressed: () => _confirmThen(
                        l10n.employeeUnpublishTitle,
                        l10n.employeeUnpublishMessage(name: employee.fullName),
                        l10n.employeeUnpublish,
                        (client) => client.admin.adminEmployeesUnpublish(
                          id: employee.id,
                        ),
                        destructive: true,
                      ),
                      child: Text(l10n.employeeUnpublish),
                    )
                  : OutlinedButton(
                      onPressed: active
                          ? () => _confirmThen(
                              l10n.employeePublishTitle,
                              l10n.employeePublishMessage(
                                name: employee.fullName,
                              ),
                              l10n.employeePublish,
                              (client) => client.admin.adminEmployeesPublish(
                                id: employee.id,
                              ),
                            )
                          : null,
                      child: Text(l10n.employeePublish),
                    ),
            ),
          ],
        ),
        ClinicSection(
          title: l10n.employeeAccount,
          trailing: account == null
              ? null
              : StatusChip(
                  label: accountStatusLabel(l10n, account.status),
                  tone: accountStatusTone(account.status),
                ),
          children: <Widget>[
            if (account == null) ...<Widget>[
              Text(l10n.employeeNoAccountHelp),
              for (final invitation in employee.invitations)
                LabelValue(
                  l10n.employeeInvitation(
                    status: _invitationStatusLabel(l10n, invitation.status),
                  ),
                  l10n.invitationDetails(
                    role: roleLabel(l10n, invitation.roleKey),
                    date: ClinicTime.date(
                      invitation.expiresAt,
                      l10n.localeName,
                    ),
                  ),
                ),
              if (canInvite && active) ...<Widget>[
                buttonGap,
                Wrap(
                  spacing: CimhansSpacing.xs,
                  runSpacing: CimhansSpacing.xs,
                  children: <Widget>[
                    if (openInvitation == null)
                      FilledButton(
                        onPressed: () => _invite(employee),
                        child: Text(l10n.invitationSend),
                      )
                    else
                      OutlinedButton(
                        onPressed: () => _confirmThen(
                          l10n.invitationRevokeTitle,
                          l10n.invitationRevokeMessage,
                          l10n.invitationRevokeAction,
                          (client) => client.admin.adminInvitationsRevoke(
                            invitationId: openInvitation.id,
                          ),
                          destructive: true,
                        ),
                        child: Text(l10n.invitationRevokeAction),
                      ),
                  ],
                ),
              ],
            ] else ...<Widget>[
              LabelValue(
                l10n.employeeRoles,
                account.roles.map((key) => roleLabel(l10n, key)).join(', '),
              ),
              if (account.status != api.UserStatus.deactivated) ...<Widget>[
                buttonGap,
                Wrap(
                  spacing: CimhansSpacing.xs,
                  runSpacing: CimhansSpacing.xs,
                  children: <Widget>[
                    if (account.status == api.UserStatus.suspended)
                      OutlinedButton(
                        onPressed: () => _confirmThen(
                          l10n.accountReactivateTitle,
                          l10n.parentReactivateMessage(name: employee.fullName),
                          l10n.accountReactivate,
                          (client) => client.admin.adminEmployeesReactivate(
                            id: employee.id,
                          ),
                        ),
                        child: Text(l10n.accountReactivate),
                      )
                    else
                      OutlinedButton(
                        onPressed: () => _confirmThen(
                          l10n.accountSuspendTitle,
                          l10n.parentSuspendMessage(name: employee.fullName),
                          l10n.accountSuspend,
                          (client) => client.admin.adminEmployeesSuspend(
                            id: employee.id,
                          ),
                          destructive: true,
                        ),
                        child: Text(l10n.accountSuspend),
                      ),
                    if (canDeactivate)
                      OutlinedButton(
                        onPressed: () => _deactivate(employee),
                        child: Text(l10n.accountDeactivate),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: CimhansSpacing.xs),
                  child: Text(l10n.employeeStepUpNote),
                ),
              ],
              if (canManageRoles &&
                  account.status != api.UserStatus.deactivated) ...<Widget>[
                formGap,
                Text(
                  l10n.employeeRolesManage,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Wrap(
                  spacing: CimhansSpacing.xs,
                  runSpacing: CimhansSpacing.xs,
                  children: <Widget>[
                    for (final roleKey in _grantableRoles[account.accountType]!)
                      account.roles.contains(roleKey)
                          ? TextButton(
                              onPressed: () => _confirmThen(
                                l10n.clinicalRoleRevokeTitle(
                                  role: roleLabel(l10n, roleKey),
                                ),
                                l10n.clinicalRoleRevokeMessage(
                                  name: employee.fullName,
                                  role: roleLabel(l10n, roleKey),
                                ),
                                l10n.clinicalRoleRevoke,
                                (client) => client.admin.adminRolesRevoke(
                                  userId: account.userId,
                                  roleKey: roleKey,
                                ),
                                destructive: true,
                              ),
                              child: Text(
                                l10n.clinicalRoleRemoveAction(
                                  role: roleLabel(l10n, roleKey),
                                ),
                              ),
                            )
                          : TextButton(
                              onPressed: () => _confirmThen(
                                l10n.clinicalRoleGrantTitle(
                                  role: roleLabel(l10n, roleKey),
                                ),
                                l10n.clinicalRoleGrantMessage(
                                  name: employee.fullName,
                                  role: roleLabel(l10n, roleKey),
                                ),
                                l10n.clinicalRoleGrant,
                                (client) => client.admin.adminRolesGrant(
                                  userId: account.userId,
                                  body: api.GrantRoleDto(roleKey: roleKey),
                                ),
                              ),
                              child: Text(
                                l10n.clinicalRoleGrantAction(
                                  role: roleLabel(l10n, roleKey),
                                ),
                              ),
                            ),
                  ],
                ),
                if (account.accountType == api.StaffAccountType.therapist)
                  Text(l10n.employeeClinicalRolesNote),
              ],
            ],
          ],
        ),
      ],
    );
  }
}

class _CredentialRow extends StatelessWidget {
  const _CredentialRow({
    required this.credential,
    required this.onVerify,
    required this.onReject,
  });

  final api.CredentialDto credential;
  final VoidCallback? onVerify;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (label, tone) = _credentialStatus(l10n, credential.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: CimhansSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(credential.title, style: Theme.of(context).textTheme.titleSmall),
          Text(
            <String>[
              _credentialTypeLabel(l10n, credential.type),
              if (credential.issuingBody != null) credential.issuingBody!,
              if (credential.credentialNumber != null)
                credential.credentialNumber!,
              if (credential.validUntil != null)
                l10n.credentialValidUntil(
                  date: readableDate(credential.validUntil!, l10n.localeName),
                ),
            ].join(' · '),
          ),
          if (credential.verifiedAt != null)
            Text(
              l10n.adminPatientByOn(
                name: credential.verifiedByName ?? l10n.profileEmpty,
                date: ClinicTime.date(credential.verifiedAt!, l10n.localeName),
              ),
            ),
          if (credential.status == api.CredentialStatus.verified)
            Text(
              credential.showInDirectory
                  ? l10n.credentialInDirectory
                  : l10n.credentialNotInDirectory,
            ),
          const SizedBox(height: CimhansSpacing.xxs),
          StatusChip(label: label, tone: tone),
          if (onVerify != null || onReject != null)
            Wrap(
              spacing: CimhansSpacing.xs,
              children: <Widget>[
                if (onVerify != null)
                  TextButton(
                    onPressed: onVerify,
                    child: Text(l10n.credentialVerify),
                  ),
                if (onReject != null)
                  TextButton(
                    onPressed: onReject,
                    child: Text(l10n.credentialReject),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CredentialDialog extends StatefulWidget {
  const _CredentialDialog();

  @override
  State<_CredentialDialog> createState() => _CredentialDialogState();
}

class _CredentialDialogState extends State<_CredentialDialog> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _issuer = TextEditingController();
  final TextEditingController _number = TextEditingController();
  api.CredentialType _type = api.CredentialType.degree;
  String? _validUntil;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _issuer.dispose();
    _number.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final title = _title.text.trim();
    if (title.length < 2 || title.length > 200) {
      setState(() => _error = l10n.credentialTitleError);
      return;
    }
    Navigator.of(context).pop(
      api.CreateCredentialDto(
        type: _type,
        title: title,
        issuingBody: _text(_issuer),
        credentialNumber: _text(_number),
        validUntil: _validUntil,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    return AlertDialog(
      title: Text(l10n.credentialAdd),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.credentialAddIntro),
              formGap,
              FilterChoice<api.CredentialType>(
                label: l10n.credentialType,
                value: _type,
                allowAny: false,
                options: api.CredentialType.values,
                optionLabel: (value) => _credentialTypeLabel(l10n, value),
                onChanged: (value) => setState(() => _type = value ?? _type),
              ),
              formGap,
              LabeledTextField(
                label: l10n.credentialTitle,
                controller: _title,
                errorText: _error,
              ),
              formGap,
              LabeledTextField(
                label: l10n.credentialIssuer,
                controller: _issuer,
              ),
              formGap,
              LabeledTextField(
                label: l10n.credentialNumber,
                controller: _number,
              ),
              formGap,
              DateField(
                label: l10n.credentialValidUntilLabel,
                value: _validUntil,
                first: DateTime(1990),
                last: DateTime(today.year + 50),
                onChanged: (value) => setState(() => _validUntil = value),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.credentialAdd)),
      ],
    );
  }
}

/// Choice of the services an employee offers, from the catalogue's active services.
class _ServicesDialog extends ConsumerStatefulWidget {
  const _ServicesDialog({required this.selected, required this.isClinical});

  final Set<String> selected;
  final bool isClinical;

  @override
  ConsumerState<_ServicesDialog> createState() => _ServicesDialogState();
}

class _ServicesDialogState extends ConsumerState<_ServicesDialog> {
  late final Set<String> _selected = <String>{...widget.selected};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.employeeServices),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Loader<api.AdminServiceListDto>(
            load: (client) => client.admin.adminServicesList(isActive: true),
            builder: (context, services, reload) => Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (!widget.isClinical) Text(l10n.employeeServicesNonClinical),
                for (final service in services.items)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(service.name),
                    subtitle: Text(divisionLabel(l10n, service.division)),
                    value: _selected.contains(service.code),
                    onChanged: service.isClinical && !widget.isClinical
                        ? null
                        : (value) => setState(
                            () => value == true
                                ? _selected.add(service.code)
                                : _selected.remove(service.code),
                          ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(_selected.toList()..sort()),
          child: Text(l10n.actionSave),
        ),
      ],
    );
  }
}

/// Changes to an employee's details (If-Match: the version the admin saw).
class _EmployeeEditDialog extends ConsumerStatefulWidget {
  const _EmployeeEditDialog({required this.employee});

  final api.EmployeeDto employee;

  @override
  ConsumerState<_EmployeeEditDialog> createState() =>
      _EmployeeEditDialogState();
}

class _EmployeeEditDialogState extends ConsumerState<_EmployeeEditDialog> {
  late final api.EmployeeDto _e = widget.employee;
  late final TextEditingController _name = TextEditingController(
    text: _e.fullName,
  );
  late final TextEditingController _designation = TextEditingController(
    text: _e.designation,
  );
  late final TextEditingController _code = TextEditingController(
    text: _e.employeeCode ?? '',
  );
  late final TextEditingController _email = TextEditingController(
    text: _e.workEmail ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: _e.workPhoneE164 ?? '',
  );
  late final TextEditingController _bio = TextEditingController(
    text: _e.bio ?? '',
  );
  late final TextEditingController _experience = TextEditingController(
    text: _e.experienceYears?.toString() ?? '',
  );
  late final TextEditingController _specializations = TextEditingController(
    text: _e.therapist?.specializations.join(', ') ?? '',
  );
  late api.DirectoryCategory _category = _e.category;
  late final Set<api.Language> _languages = _e.languages.toSet();
  late final Set<api.ConsultationMode> _modes =
      _e.therapist?.consultationModes.toSet() ?? <api.ConsultationMode>{};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _name,
      _designation,
      _code,
      _email,
      _phone,
      _bio,
      _experience,
      _specializations,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final experienceText = _experience.text.trim();
    final experience = experienceText.isEmpty
        ? null
        : int.tryParse(experienceText);
    if (_name.text.trim().isEmpty ||
        _designation.text.trim().length < 2 ||
        _languages.isEmpty ||
        (experienceText.isNotEmpty && experience == null)) {
      setState(() => _error = l10n.employeeFormIncomplete);
      return;
    }
    final therapist = _e.therapist != null;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sendChange(
        ref,
        (client) => client.admin.adminEmployeesUpdate(
          id: _e.id,
          ifMatch: '"${_e.version}"',
          body: api.UpdateEmployeeDto(
            fullName: _name.text.trim(),
            designation: _designation.text.trim(),
            category: _category,
            employeeCode: (value: _text(_code)),
            workEmail: (value: _text(_email)),
            workPhoneE164: (value: _text(_phone)),
            languages: _languages.toList(),
            bio: (value: _text(_bio)),
            experienceYears: (value: experience),
            specializations: therapist
                ? <String>{
                    for (final item in _specializations.text.split(','))
                      if (item.trim().isNotEmpty) item.trim(),
                  }.toList()
                : null,
            consultationModes: therapist ? _modes.toList() : null,
          ),
        ),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on ApiProblem catch (problem) {
      await recheckSession(ref, problem);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = clinicProblemMessage(l10n, problem);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminPatientEdit),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_error != null) ...<Widget>[
                NoticeBanner(
                  message: _error!,
                  tone: StatusTone.error,
                  liveRegion: true,
                ),
                formGap,
              ],
              LabeledTextField(label: l10n.profileName, controller: _name),
              formGap,
              LabeledTextField(
                label: l10n.profileDesignation,
                controller: _designation,
              ),
              formGap,
              FilterChoice<api.DirectoryCategory>(
                label: l10n.employeeCategory,
                value: _category,
                allowAny: false,
                options: api.DirectoryCategory.values,
                optionLabel: (value) => directoryCategoryLabel(l10n, value),
                onChanged: (value) =>
                    setState(() => _category = value ?? _category),
              ),
              formGap,
              LabeledTextField(label: l10n.employeeCode, controller: _code),
              formGap,
              LabeledTextField(
                label: l10n.employeeWorkEmail,
                controller: _email,
              ),
              formGap,
              LabeledTextField(
                label: l10n.employeeWorkPhone,
                helperText: l10n.employeeWorkPhoneHelp,
                controller: _phone,
              ),
              formGap,
              _LanguageChips(
                selected: _languages,
                onChanged: () => setState(() {}),
              ),
              formGap,
              LabeledTextField(
                label: l10n.employeeBio,
                controller: _bio,
                maxLines: 4,
              ),
              formGap,
              LabeledTextField(
                label: l10n.profileExperienceYears,
                controller: _experience,
                keyboardType: TextInputType.number,
              ),
              if (_e.therapist != null) ...<Widget>[
                formGap,
                LabeledTextField(
                  label: l10n.profileSpecializations,
                  helperText: l10n.profileSpecializationsHelp,
                  controller: _specializations,
                ),
                formGap,
                Text(
                  l10n.employeeConsultationModes,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Wrap(
                  spacing: CimhansSpacing.xs,
                  children: <Widget>[
                    for (final mode in api.ConsultationMode.values)
                      FilterChip(
                        label: Text(consultationModeLabel(l10n, mode)),
                        selected: _modes.contains(mode),
                        onSelected: (value) => setState(
                          () => value ? _modes.add(mode) : _modes.remove(mode),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(l10n.actionSave),
        ),
      ],
    );
  }
}

/// A staff invitation (M02 endpoint): the role must suit the employee's account type.
class _InviteDialog extends StatefulWidget {
  const _InviteDialog({required this.employee});

  final api.EmployeeDto employee;

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  late final TextEditingController _email = TextEditingController(
    text: widget.employee.workEmail ?? '',
  );
  late final List<String> _roles = widget.employee.isClinical
      ? _grantableRoles[api.StaffAccountType.therapist]!
      : _grantableRoles[api.StaffAccountType.admin]!;
  late String _role = _roles.first;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _send() {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    if (!email.contains('@') || email.length > 254) {
      setState(() => _error = l10n.invitationEmailError);
      return;
    }
    Navigator.of(context).pop(
      api.CreateInvitationDto(
        employeeProfileId: widget.employee.id,
        email: email,
        roleKey: _role,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.invitationSend),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l10n.invitationIntro(name: widget.employee.fullName)),
            formGap,
            if (_error != null) ...<Widget>[
              NoticeBanner(
                message: _error!,
                tone: StatusTone.error,
                liveRegion: true,
              ),
              formGap,
            ],
            LabeledTextField(
              label: l10n.employeeWorkEmail,
              controller: _email,
              keyboardType: TextInputType.emailAddress,
            ),
            formGap,
            FilterChoice<String>(
              label: l10n.invitationRole,
              value: _role,
              allowAny: false,
              options: _roles,
              optionLabel: (key) => roleLabel(l10n, key),
              onChanged: (value) => setState(() => _role = value ?? _role),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(onPressed: _send, child: Text(l10n.invitationSend)),
      ],
    );
  }
}

/// Profile changes proposed by therapists, approved or rejected by an admin before the
/// directory shows them.
class ProfileChangesPage extends ConsumerStatefulWidget {
  const ProfileChangesPage({super.key});

  @override
  ConsumerState<ProfileChangesPage> createState() => _ProfileChangesPageState();
}

class _ProfileChangesPageState extends ConsumerState<ProfileChangesPage> {
  api.ProfileChangeStatus? _status = api.ProfileChangeStatus.pending;
  int _generation = 0;

  Future<void> _approve(api.ProfileChangeDto change) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.profileChangeApproveTitle,
      message: l10n.profileChangeApproveMessage(name: change.employeeName),
      confirmLabel: l10n.clinicalAccessApprove,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminProfileChangesApprove(id: change.id),
      done: l10n.changeSaved,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  Future<void> _reject(api.ProfileChangeDto change) async {
    final l10n = AppLocalizations.of(context);
    final note = await showReasonDialog(
      context,
      title: l10n.profileChangeRejectTitle,
      message: l10n.profileChangeRejectMessage,
      confirmLabel: l10n.guardianReject,
      label: l10n.profileChangeNote,
      minLength: 1,
    );
    if (note == null || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminProfileChangesReject(
        id: change.id,
        body: api.RejectProfileChangeDto(note: note),
      ),
      done: l10n.changeSaved,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  String _profileStatusLabel(
    AppLocalizations l10n,
    api.ProfileChangeStatus status,
  ) => switch (status) {
    api.ProfileChangeStatus.pending => l10n.clinicalAccessPending,
    api.ProfileChangeStatus.approved => l10n.clinicalAccessApproved,
    api.ProfileChangeStatus.rejected => l10n.credentialRejected,
    api.ProfileChangeStatus.withdrawn => l10n.profileChangeWithdrawn,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.profileChangesTitle,
      backLabel: l10n.navEmployees,
      backPath: AdminEmployeesPaths.list,
      children: <Widget>[
        Text(l10n.profileChangesIntro),
        formGap,
        FilterChoice<api.ProfileChangeStatus>(
          label: l10n.filterStatus,
          value: _status,
          options: api.ProfileChangeStatus.values,
          optionLabel: (value) => _profileStatusLabel(l10n, value),
          onChanged: (value) => setState(() => _status = value),
        ),
        formGap,
        PagedList<api.ProfileChangeDto>(
          key: ValueKey<String>('$_status|$_generation'),
          emptyMessage: l10n.profileChangesEmpty,
          load: (client, cursor) async {
            final page = await client.admin.adminProfileChangesList(
              cursor: cursor,
              status: _status,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, change) => ClinicSection(
            title: change.employeeName,
            trailing: StatusChip(
              label: _profileStatusLabel(l10n, change.status),
              tone: change.status == api.ProfileChangeStatus.pending
                  ? StatusTone.warning
                  : StatusTone.neutral,
            ),
            children: <Widget>[
              Text(
                l10n.profileChangeSubmitted(
                  date: ClinicTime.date(change.submittedAt, l10n.localeName),
                ),
              ),
              formGap,
              ..._differences(l10n, change.current, change.proposed),
              if (change.reviewNote != null)
                LabelValue(l10n.profileChangeNote, change.reviewNote!),
              if (change.status == api.ProfileChangeStatus.pending) ...<Widget>[
                buttonGap,
                Wrap(
                  spacing: CimhansSpacing.xs,
                  runSpacing: CimhansSpacing.xs,
                  children: <Widget>[
                    FilledButton(
                      onPressed: () => _approve(change),
                      child: Text(l10n.clinicalAccessApprove),
                    ),
                    OutlinedButton(
                      onPressed: () => _reject(change),
                      child: Text(l10n.guardianReject),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Each field with its current and proposed value; unchanged fields are left out.
  List<Widget> _differences(
    AppLocalizations l10n,
    api.ProfileValuesDto current,
    api.ProfileValuesDto proposed,
  ) {
    String languages(api.ProfileValuesDto values) =>
        values.languages.map((value) => languageName(l10n, value)).join(', ');
    final rows = <(String, String, String)>[
      (
        l10n.employeeBio,
        current.bio ?? l10n.profileEmpty,
        proposed.bio ?? l10n.profileEmpty,
      ),
      (
        l10n.directoryExperience,
        current.experienceYears?.toString() ?? l10n.profileEmpty,
        proposed.experienceYears?.toString() ?? l10n.profileEmpty,
      ),
      (l10n.directoryLanguage, languages(current), languages(proposed)),
      (
        l10n.directorySpecialization,
        current.specializations.join(', '),
        proposed.specializations.join(', '),
      ),
    ];
    final changed = rows.where((row) => row.$2 != row.$3).toList();
    if (changed.isEmpty) {
      return <Widget>[Text(l10n.profileChangeNoDifference)];
    }
    return <Widget>[
      for (final (label, before, after) in changed) ...<Widget>[
        Text(label, style: Theme.of(context).textTheme.titleSmall),
        LabelValue(l10n.profileChangeBefore, before),
        LabelValue(l10n.profileChangeAfter, after),
        const SizedBox(height: CimhansSpacing.xs),
      ],
    ];
  }
}
