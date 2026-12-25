import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Patients for the clinic's staff (ADM-03, M04-B): administrative details only. The API sends
// no clinical content to admin accounts, never deletes a patient (archive keeps the record) and
// gives the patient number on first activation.

abstract final class AdminPatientsPaths {
  static const String list = '/admin/patients';
  static const String create = '/admin/patients/new';
  static String patient(String id) => '/admin/patients/$id';
  static String guardianLink(String id) => '/admin/more/guardians/$id';

  /// Allocation for one patient, below the patient's page (not in Allocation).
  static String allocate(String patientId) =>
      '/admin/patients/$patientId/allocate';
}

String guardianLinkStatusLabel(
  AppLocalizations l10n,
  api.GuardianLinkStatus status,
) => switch (status) {
  api.GuardianLinkStatus.pending => l10n.linkStatusPending,
  api.GuardianLinkStatus.verified => l10n.linkStatusVerified,
  api.GuardianLinkStatus.rejected => l10n.linkStatusRejected,
  api.GuardianLinkStatus.revoked => l10n.linkStatusRevoked,
};

StatusTone guardianLinkStatusTone(api.GuardianLinkStatus status) =>
    switch (status) {
      api.GuardianLinkStatus.pending => StatusTone.warning,
      api.GuardianLinkStatus.verified => StatusTone.success,
      api.GuardianLinkStatus.rejected => StatusTone.error,
      api.GuardianLinkStatus.revoked => StatusTone.neutral,
    };

Widget guardianLinkStatusChip(
  AppLocalizations l10n,
  api.GuardianLinkStatus status,
) => StatusChip(
  label: guardianLinkStatusLabel(l10n, status),
  tone: guardianLinkStatusTone(status),
);

/// The four guardian flags (decision D8), as people read them.
String guardianPermissionsSummary(
  AppLocalizations l10n,
  api.GuardianPermissionsDto permissions,
) {
  final granted = <String>[
    if (permissions.canBook) l10n.guardianCanBook,
    if (permissions.canViewClinicalReports) l10n.guardianCanViewReports,
    if (permissions.canMessage) l10n.guardianCanMessage,
    if (permissions.canManageBilling) l10n.guardianCanManageBilling,
  ];
  return granted.isEmpty
      ? l10n.guardianNoPermissions
      : l10n.guardianPermissionsList(list: granted.join(', '));
}

/// The patient list.
class AdminPatientsPage extends ConsumerStatefulWidget {
  const AdminPatientsPage({super.key});

  @override
  ConsumerState<AdminPatientsPage> createState() => _AdminPatientsPageState();
}

class _AdminPatientsPageState extends ConsumerState<AdminPatientsPage> {
  String _q = '';
  api.PatientStatus? _status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!holds(ref, Permissions.patientsViewAdmin)) {
      return ClinicPage(
        title: l10n.navPatients,
        children: <Widget>[
          NoticeBanner(
            message: l10n.adminPatientsNotInRole,
            tone: StatusTone.info,
          ),
        ],
      );
    }
    return ClinicPage(
      title: l10n.navPatients,
      actions: <Widget>[
        if (holds(ref, Permissions.patientsManage))
          FilledButton.icon(
            onPressed: () => context.go(AdminPatientsPaths.create),
            icon: const Icon(Icons.person_add_alt_outlined),
            label: Text(l10n.adminPatientsRegister),
          ),
      ],
      children: <Widget>[
        SearchField(
          label: l10n.patientsSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        FilterChoice<api.PatientStatus>(
          label: l10n.filterStatus,
          value: _status,
          options: api.PatientStatus.values,
          optionLabel: (value) => patientStatusLabel(l10n, value),
          onChanged: (value) => setState(() => _status = value),
        ),
        formGap,
        PagedList<api.AdminPatientSummaryDto>(
          key: ValueKey<String>('$_q|$_status'),
          emptyMessage: l10n.adminPatientsEmpty,
          emptyIcon: Icons.people_outline,
          load: (client, cursor) async {
            final page = await client.admin.adminPatientsList(
              cursor: cursor,
              q: _q.isEmpty ? null : _q,
              status: _status,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, patient) => ListRow(
            title: patient.displayName,
            lines: <String>[
              <String>[
                patient.patientNumber ?? l10n.adminPatientNoNumber,
                readableDate(patient.dateOfBirth, l10n.localeName),
              ].join(' · '),
              l10n.adminPatientGuardianCounts(
                verified: patient.guardians.verified,
                pending: patient.guardians.pending,
              ),
              l10n.clinicalAccessAssignments(count: patient.activeAssignments),
            ],
            status: patientStatusChip(l10n, patient.status),
            onTap: () => context.go(AdminPatientsPaths.patient(patient.id)),
          ),
        ),
      ],
    );
  }
}

/// Values of the patient form, shared by registration and editing.
class _PatientForm extends StatefulWidget {
  const _PatientForm({
    required this.submitLabel,
    required this.onSubmit,
    this.initial,
  });

  final api.AdminPatientDto? initial;
  final String submitLabel;

  /// Completes with an error message for the form, or null when done.
  final Future<String?> Function(_PatientValues values) onSubmit;

  @override
  State<_PatientForm> createState() => _PatientFormState();
}

typedef _PatientValues = ({
  String firstName,
  String? lastName,
  String? preferredName,
  String dateOfBirth,
  api.Language language,
});

class _PatientFormState extends State<_PatientForm> {
  late final TextEditingController _firstName = TextEditingController(
    text: widget.initial?.firstName ?? '',
  );
  late final TextEditingController _lastName = TextEditingController(
    text: widget.initial?.lastName ?? '',
  );
  late final TextEditingController _preferredName = TextEditingController(
    text: widget.initial?.preferredName ?? '',
  );
  late String? _dateOfBirth = widget.initial?.dateOfBirth;
  late api.Language _language =
      widget.initial?.preferredLanguage ?? api.Language.en;
  Map<String, String> _errors = const <String, String>{};
  String? _failure;
  bool _busy = false;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _preferredName.dispose();
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final errors = <String, String>{
      if (_firstName.text.trim().isEmpty || _firstName.text.trim().length > 80)
        'firstName': l10n.registerChildFirstNameError,
      if (_lastName.text.trim().length > 80)
        'lastName': l10n.fieldTooLong(max: 80),
      if (_preferredName.text.trim().length > 80)
        'preferredName': l10n.fieldTooLong(max: 80),
      if (_dateOfBirth == null)
        'dateOfBirth': l10n.registerChildDateOfBirthError,
    };
    setState(() {
      _errors = errors;
      _failure = null;
    });
    if (errors.isNotEmpty) {
      return;
    }
    setState(() => _busy = true);
    final failure = await widget.onSubmit((
      firstName: _firstName.text.trim(),
      lastName: _optional(_lastName),
      preferredName: _optional(_preferredName),
      dateOfBirth: _dateOfBirth!,
      language: _language,
    ));
    if (mounted) {
      setState(() {
        _busy = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_failure != null) ...<Widget>[
          NoticeBanner(
            message: _failure!,
            tone: StatusTone.error,
            liveRegion: true,
          ),
          formGap,
        ],
        LabeledTextField(
          label: l10n.registerChildFirstName,
          controller: _firstName,
          errorText: _errors['firstName'],
        ),
        formGap,
        LabeledTextField(
          label: l10n.registerChildLastName,
          controller: _lastName,
          errorText: _errors['lastName'],
        ),
        formGap,
        LabeledTextField(
          label: l10n.registerChildPreferredName,
          controller: _preferredName,
          errorText: _errors['preferredName'],
        ),
        formGap,
        DateField(
          label: l10n.registerChildDateOfBirth,
          value: _dateOfBirth,
          errorText: _errors['dateOfBirth'],
          first: DateTime(1900, 1, 2),
          last: today,
          onChanged: (value) => setState(() => _dateOfBirth = value),
        ),
        formGap,
        FilterChoice<api.Language>(
          label: l10n.registerChildLanguage,
          value: _language,
          allowAny: false,
          options: api.Language.values,
          optionLabel: (value) => languageName(l10n, value),
          onChanged: (value) =>
              setState(() => _language = value ?? api.Language.en),
        ),
        formGap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(widget.submitLabel),
          ),
        ),
      ],
    );
  }
}

/// Registration of a prospective patient by staff (front desk); guardians are linked next.
class AdminPatientCreatePage extends ConsumerWidget {
  const AdminPatientCreatePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.adminPatientsRegister,
      backLabel: l10n.navPatients,
      backPath: AdminPatientsPaths.list,
      maxWidth: 640,
      children: <Widget>[
        Text(l10n.adminPatientRegisterIntro),
        formGap,
        _PatientForm(
          submitLabel: l10n.adminPatientsRegister,
          onSubmit: (values) async {
            try {
              final created = await sendChange(
                ref,
                (client) => client.admin.adminPatientsCreate(
                  body: api.CreatePatientDto(
                    firstName: values.firstName,
                    lastName: values.lastName,
                    preferredName: values.preferredName,
                    dateOfBirth: values.dateOfBirth,
                    preferredLanguage: values.language,
                  ),
                ),
              );
              if (context.mounted) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  SnackBar(content: Text(l10n.adminPatientRegistered)),
                );
                context.go(AdminPatientsPaths.patient(created.id));
              }
              return null;
            } on ApiProblem catch (problem) {
              await recheckSession(ref, problem);
              return problem.code == 'already_exists'
                  ? l10n.adminPatientDuplicate
                  : clinicProblemMessage(l10n, problem);
            }
          },
        ),
      ],
    );
  }
}

/// A patient's administrative record with its lifecycle, guardians and assignments.
class AdminPatientDetailPage extends ConsumerStatefulWidget {
  const AdminPatientDetailPage({super.key, required this.patientId});

  final String patientId;

  @override
  ConsumerState<AdminPatientDetailPage> createState() =>
      _AdminPatientDetailPageState();
}

enum _Lifecycle { activate, hold, resume, discharge, readmit, archive }

class _AdminPatientDetailPageState
    extends ConsumerState<AdminPatientDetailPage> {
  int _generation = 0;

  void _reload() => setState(() => _generation++);

  List<_Lifecycle> _actionsFor(api.PatientStatus status) => switch (status) {
    api.PatientStatus.prospective => <_Lifecycle>[
      _Lifecycle.activate,
      _Lifecycle.archive,
    ],
    api.PatientStatus.active => <_Lifecycle>[
      _Lifecycle.hold,
      _Lifecycle.discharge,
    ],
    api.PatientStatus.onHold => <_Lifecycle>[
      _Lifecycle.resume,
      _Lifecycle.discharge,
    ],
    api.PatientStatus.discharged => <_Lifecycle>[
      _Lifecycle.readmit,
      _Lifecycle.archive,
    ],
    api.PatientStatus.archived => const <_Lifecycle>[],
  };

  String _actionLabel(AppLocalizations l10n, _Lifecycle action) =>
      switch (action) {
        _Lifecycle.activate => l10n.patientActivate,
        _Lifecycle.hold => l10n.patientHold,
        _Lifecycle.resume => l10n.patientResume,
        _Lifecycle.discharge => l10n.patientDischarge,
        _Lifecycle.readmit => l10n.patientReadmit,
        _Lifecycle.archive => l10n.patientArchive,
      };

  String _actionMessage(
    AppLocalizations l10n,
    _Lifecycle action,
    String name,
  ) => switch (action) {
    _Lifecycle.activate => l10n.patientActivateMessage(name: name),
    _Lifecycle.hold => l10n.patientHoldMessage(name: name),
    _Lifecycle.resume => l10n.patientResumeMessage(name: name),
    _Lifecycle.discharge => l10n.patientDischargeMessage(name: name),
    _Lifecycle.readmit => l10n.patientReadmitMessage(name: name),
    _Lifecycle.archive => l10n.patientArchiveMessage(name: name),
  };

  Future<void> _change(api.AdminPatientDto patient, _Lifecycle action) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: _actionLabel(l10n, action),
      message: _actionMessage(l10n, action, patient.displayName),
      confirmLabel: _actionLabel(l10n, action),
      destructive:
          action == _Lifecycle.discharge || action == _Lifecycle.archive,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final admin = clinicApi(ref).admin;
    final id = patient.id;
    final done = await runChange(
      context,
      ref,
      (_) => switch (action) {
        _Lifecycle.activate => admin.adminPatientsActivate(id: id),
        _Lifecycle.hold => admin.adminPatientsHold(id: id),
        _Lifecycle.resume => admin.adminPatientsResume(id: id),
        _Lifecycle.discharge => admin.adminPatientsDischarge(id: id),
        _Lifecycle.readmit => admin.adminPatientsReadmit(id: id),
        _Lifecycle.archive => admin.adminPatientsArchive(id: id),
      },
      done: l10n.changeSaved,
    );
    if (done != null && mounted) {
      _reload();
    }
  }

  Future<void> _edit(api.AdminPatientDto patient) async {
    final l10n = AppLocalizations.of(context);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.adminPatientEdit),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: _PatientForm(
              initial: patient,
              submitLabel: l10n.actionSave,
              onSubmit: (values) async {
                try {
                  await sendChange(
                    ref,
                    (client) => client.admin.adminPatientsUpdate(
                      id: patient.id,
                      ifMatch: '"${patient.version}"',
                      body: api.UpdatePatientDto(
                        firstName: values.firstName,
                        lastName: (value: values.lastName),
                        preferredName: (value: values.preferredName),
                        dateOfBirth: values.dateOfBirth,
                        preferredLanguage: values.language,
                      ),
                    ),
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                  return null;
                } on ApiProblem catch (problem) {
                  await recheckSession(ref, problem);
                  return clinicProblemMessage(l10n, problem);
                }
              },
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(l10n.changeSaved)));
      _reload();
    }
  }

  Future<void> _addGuardian(api.AdminPatientDto patient) async {
    final l10n = AppLocalizations.of(context);
    final created = await showDialog<api.GuardianLinkDto>(
      context: context,
      builder: (dialogContext) => _AddGuardianDialog(patient: patient),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(l10n.adminGuardianLinkAdded)));
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canManage = holds(ref, Permissions.patientsManage);
    final canVerify = holds(ref, Permissions.guardiansVerify);
    final canAllocate = holds(ref, Permissions.assignmentsManage);
    return ClinicPage(
      title: l10n.adminPatientTitle,
      backLabel: l10n.navPatients,
      backPath: AdminPatientsPaths.list,
      children: <Widget>[
        Loader<api.AdminPatientDto>(
          key: ValueKey<String>('${widget.patientId}|$_generation'),
          notFoundPath: AdminPatientsPaths.list,
          load: (client) => client.admin.adminPatientsGet(id: widget.patientId),
          builder: (context, patient, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ClinicSection(
                title: patient.displayName,
                trailing: patientStatusChip(l10n, patient.status),
                children: <Widget>[
                  LabelValue(
                    l10n.childPatientNumberLabel,
                    patient.patientNumber ?? l10n.adminPatientNoNumber,
                  ),
                  LabelValue(
                    l10n.childDateOfBirth,
                    readableDate(patient.dateOfBirth, l10n.localeName),
                  ),
                  if (patient.isMinor)
                    LabelValue(l10n.adminPatientMinor, l10n.valueYes),
                  LabelValue(
                    l10n.registerChildLanguage,
                    languageName(l10n, patient.preferredLanguage),
                  ),
                  LabelValue(l10n.childBranch, patient.branchName),
                  LabelValue(
                    l10n.adminPatientRegisteredBy,
                    l10n.adminPatientByOn(
                      name: patient.registeredBy.name,
                      date: ClinicTime.date(patient.createdAt, l10n.localeName),
                    ),
                  ),
                  if (patient.activatedAt != null)
                    LabelValue(
                      l10n.adminPatientActivated,
                      l10n.adminPatientByOn(
                        name: patient.activatedBy?.name ?? l10n.profileEmpty,
                        date: ClinicTime.date(
                          patient.activatedAt!,
                          l10n.localeName,
                        ),
                      ),
                    ),
                  if (canManage &&
                      patient.status != api.PatientStatus.archived) ...<Widget>[
                    buttonGap,
                    Wrap(
                      spacing: CimhansSpacing.xs,
                      runSpacing: CimhansSpacing.xs,
                      children: <Widget>[
                        OutlinedButton(
                          onPressed: () => _edit(patient),
                          child: Text(l10n.adminPatientEdit),
                        ),
                        for (final action in _actionsFor(patient.status))
                          OutlinedButton(
                            onPressed: () => _change(patient, action),
                            child: Text(_actionLabel(l10n, action)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
              ClinicSection(
                title: l10n.patientOverviewGuardians,
                trailing:
                    canVerify && patient.status != api.PatientStatus.archived
                    ? TextButton.icon(
                        onPressed: () => _addGuardian(patient),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.adminGuardianLinkAdd),
                      )
                    : null,
                children: <Widget>[
                  if (patient.guardianLinks.isEmpty)
                    Text(l10n.adminPatientNoLinks),
                  for (final link in patient.guardianLinks)
                    ListRow(
                      title: link.parent.fullName,
                      lines: <String>[
                        <String>[
                          relationshipLabel(l10n, link.relationship),
                          if (link.isPrimary) l10n.childPrimaryGuardian,
                        ].join(' · '),
                        guardianPermissionsSummary(l10n, link.permissions),
                      ],
                      status: guardianLinkStatusChip(l10n, link.status),
                      onTap: canVerify
                          ? () => context.go(
                              AdminPatientsPaths.guardianLink(link.id),
                            )
                          : null,
                    ),
                ],
              ),
              ClinicSection(
                title: l10n.adminPatientAssignments,
                trailing:
                    canAllocate &&
                        (patient.status == api.PatientStatus.active ||
                            patient.status == api.PatientStatus.prospective)
                    ? TextButton.icon(
                        onPressed: () =>
                            context.go(AdminPatientsPaths.allocate(patient.id)),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.allocationCreate),
                      )
                    : null,
                children: <Widget>[
                  if (patient.assignments.isEmpty)
                    Text(l10n.adminPatientNoAssignments),
                  for (final assignment in patient.assignments)
                    ListRow(
                      title: assignment.therapistName,
                      lines: <String>[
                        <String>[
                          assignmentRoleLabel(l10n, assignment.role),
                          if (assignment.service != null)
                            assignment.service!.name,
                          l10n.myPatientsSince(
                            date: readableDate(
                              assignment.startsOn,
                              l10n.localeName,
                            ),
                          ),
                        ].join(' · '),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Links an existing parent account (found by its exact email) as a pending guardian.
class _AddGuardianDialog extends ConsumerStatefulWidget {
  const _AddGuardianDialog({required this.patient});

  final api.AdminPatientDto patient;

  @override
  ConsumerState<_AddGuardianDialog> createState() => _AddGuardianDialogState();
}

class _AddGuardianDialogState extends ConsumerState<_AddGuardianDialog> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _note = TextEditingController();
  api.GuardianRelationship? _relationship;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    if (!email.contains('@') || email.length > 254 || _relationship == null) {
      setState(() => _error = l10n.adminGuardianLinkFormError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final note = _note.text.trim();
      final created = await sendChange(
        ref,
        (client) => client.admin.adminPatientsAddGuardianLink(
          id: widget.patient.id,
          body: api.AddGuardianLinkDto(
            parentEmail: email,
            relationship: _relationship!,
            relationshipNote: note.isEmpty ? null : note,
          ),
        ),
      );
      if (mounted) {
        Navigator.of(context).pop(created);
      }
    } on ApiProblem catch (problem) {
      await recheckSession(ref, problem);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = switch (problem.code) {
            'already_exists' => l10n.adminGuardianLinkExists,
            'invalid_reference' => l10n.adminGuardianLinkNoAccount,
            _ => clinicProblemMessage(l10n, problem),
          };
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.adminGuardianLinkAdd),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.adminGuardianLinkIntro(name: widget.patient.displayName),
              ),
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
                label: l10n.adminGuardianLinkEmail,
                controller: _email,
                keyboardType: TextInputType.emailAddress,
              ),
              formGap,
              FilterChoice<api.GuardianRelationship>(
                label: l10n.guardianRelationship,
                value: _relationship,
                allowAny: false,
                options: api.GuardianRelationship.values,
                optionLabel: (value) => relationshipLabel(l10n, value),
                onChanged: (value) => setState(() => _relationship = value),
              ),
              formGap,
              LabeledTextField(
                label: l10n.registerChildRelationshipNote,
                controller: _note,
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(l10n.adminGuardianLinkAdd),
        ),
      ],
    );
  }
}
