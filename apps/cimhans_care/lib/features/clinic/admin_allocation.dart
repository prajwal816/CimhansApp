import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/admin_patients.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Therapist allocation (M04-C): assign, transfer and end, with the history kept. The API refuses
// overlapping assignments and therapists without approved clinical access for the service, and
// ending or transferring never deletes the record.

abstract final class AdminAllocationPaths {
  static const String list = '/admin/more/allocation';
  static const String create = '/admin/more/allocation/new';
}

String _assignmentStatusLabel(
  AppLocalizations l10n,
  api.AssignmentStatus status,
) => switch (status) {
  api.AssignmentStatus.active => l10n.assignmentActive,
  api.AssignmentStatus.ended => l10n.assignmentEnded,
};

/// Every assignment, active ones first by default.
class AllocationPage extends ConsumerStatefulWidget {
  const AllocationPage({super.key});

  @override
  ConsumerState<AllocationPage> createState() => _AllocationPageState();
}

class _AllocationPageState extends ConsumerState<AllocationPage> {
  api.AssignmentStatus? _status = api.AssignmentStatus.active;
  String? _serviceCode;
  int _generation = 0;

  Future<void> _end(api.AssignmentDto assignment) async {
    final l10n = AppLocalizations.of(context);
    final reason = await showReasonDialog(
      context,
      title: l10n.assignmentEndTitle,
      message: l10n.assignmentEndMessage(
        therapist: assignment.therapist.name,
        patient: assignment.patient.displayName,
      ),
      confirmLabel: l10n.assignmentEnd,
      destructive: true,
    );
    if (reason == null || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminAllocationEnd(
        id: assignment.id,
        body: api.EndAssignmentDto(reason: reason),
      ),
      done: l10n.assignmentEndedDone,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  Future<void> _transfer(api.AssignmentDto assignment) async {
    final l10n = AppLocalizations.of(context);
    final body = await showDialog<api.TransferAssignmentDto>(
      context: context,
      builder: (_) => _TransferDialog(assignment: assignment),
    );
    if (body == null || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) =>
          client.admin.adminAllocationTransfer(id: assignment.id, body: body),
      done: l10n.assignmentTransferred,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navAllocation,
      actions: <Widget>[
        FilledButton.icon(
          onPressed: () => context.go(AdminAllocationPaths.create),
          icon: const Icon(Icons.add),
          label: Text(l10n.allocationCreate),
        ),
      ],
      children: <Widget>[
        Text(l10n.allocationIntro),
        formGap,
        FilterChoice<api.AssignmentStatus>(
          label: l10n.filterStatus,
          value: _status,
          options: api.AssignmentStatus.values,
          optionLabel: (value) => _assignmentStatusLabel(l10n, value),
          onChanged: (value) => setState(() => _status = value),
        ),
        formGap,
        Loader<api.AdminServiceListDto>(
          load: (client) => client.admin.adminServicesList(),
          builder: (context, services, reload) => FilterChoice<String>(
            label: l10n.directoryService,
            value: _serviceCode,
            options: <String>[
              for (final service in services.items)
                if (service.isClinical) service.code,
            ],
            optionLabel: (code) => services.items
                .firstWhere((service) => service.code == code)
                .name,
            onChanged: (value) => setState(() => _serviceCode = value),
          ),
        ),
        formGap,
        PagedList<api.AssignmentDto>(
          key: ValueKey<String>('$_status|$_serviceCode|$_generation'),
          emptyMessage: l10n.allocationEmpty,
          emptyIcon: Icons.assignment_ind_outlined,
          load: (client, cursor) async {
            final page = await client.admin.adminAllocationList(
              cursor: cursor,
              status: _status,
              serviceCode: _serviceCode,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, assignment) => _AssignmentCard(
            assignment: assignment,
            onEnd: () => _end(assignment),
            onTransfer: () => _transfer(assignment),
          ),
        ),
      ],
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.assignment,
    required this.onEnd,
    required this.onTransfer,
  });

  final api.AssignmentDto assignment;
  final VoidCallback onEnd;
  final VoidCallback onTransfer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active = assignment.status == api.AssignmentStatus.active;
    return ClinicSection(
      title: l10n.guardianLinkTitle(
        parent: assignment.therapist.name,
        patient: assignment.patient.displayName,
      ),
      trailing: StatusChip(
        label: _assignmentStatusLabel(l10n, assignment.status),
        tone: active ? StatusTone.success : StatusTone.neutral,
      ),
      children: <Widget>[
        Text(
          <String>[
            assignment.therapist.designation,
            if (assignment.service != null) assignment.service!.name,
            assignmentRoleLabel(l10n, assignment.role),
          ].join(' · '),
        ),
        Text(
          assignment.endsOn == null
              ? l10n.myPatientsSince(
                  date: readableDate(assignment.startsOn, l10n.localeName),
                )
              : l10n.assignmentPeriod(
                  from: readableDate(assignment.startsOn, l10n.localeName),
                  until: readableDate(assignment.endsOn!, l10n.localeName),
                ),
        ),
        Text(
          l10n.assignmentBy(
            name: assignment.assignedBy,
            date: ClinicTime.date(assignment.assignedAt, l10n.localeName),
          ),
        ),
        if (assignment.endReason != null)
          LabelValue(l10n.reasonLabel, assignment.endReason!),
        if (active) ...<Widget>[
          buttonGap,
          Wrap(
            spacing: CimhansSpacing.xs,
            runSpacing: CimhansSpacing.xs,
            children: <Widget>[
              TextButton(
                onPressed: () => context.go(
                  AdminPatientsPaths.patient(assignment.patient.id),
                ),
                child: Text(l10n.guardianOpenPatient),
              ),
              if (assignment.service != null)
                OutlinedButton(
                  onPressed: onTransfer,
                  child: Text(l10n.assignmentTransfer),
                ),
              OutlinedButton(onPressed: onEnd, child: Text(l10n.assignmentEnd)),
            ],
          ),
        ],
      ],
    );
  }
}

/// Lists the therapists who can take a service and lets the admin pick one.
class _TherapistPicker extends StatefulWidget {
  const _TherapistPicker({
    required this.serviceCode,
    required this.selected,
    required this.onSelected,
    this.exclude,
  });

  final String serviceCode;
  final String? selected;
  final String? exclude;
  final ValueChanged<api.AllocatableTherapistDto> onSelected;

  @override
  State<_TherapistPicker> createState() => _TherapistPickerState();
}

class _TherapistPickerState extends State<_TherapistPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SearchField(
          label: l10n.employeesSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        PagedList<api.AllocatableTherapistDto>(
          key: ValueKey<String>('${widget.serviceCode}|$_q'),
          emptyMessage: l10n.allocationNoTherapists,
          load: (client, cursor) async {
            final page = await client.admin.adminAllocationTherapists(
              cursor: cursor,
              serviceCode: widget.serviceCode,
              q: _q.isEmpty ? null : _q,
            );
            return (
              items: <api.AllocatableTherapistDto>[
                for (final therapist in page.items)
                  if (therapist.therapistProfileId != widget.exclude) therapist,
              ],
              next: page.nextCursor,
            );
          },
          itemBuilder: (context, therapist) {
            final selected = therapist.therapistProfileId == widget.selected;
            return Semantics(
              selected: selected,
              child: ListRow(
                title: selected
                    ? l10n.allocationSelected(name: therapist.fullName)
                    : therapist.fullName,
                lines: <String>[
                  therapist.designation,
                  <String>[
                    l10n.clinicalAccessAssignments(
                      count: therapist.activeAssignments,
                    ),
                    if (!therapist.acceptsNewPatients)
                      l10n.allocationNotAccepting,
                  ].join(' · '),
                ],
                onTap: () => widget.onSelected(therapist),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _TransferDialog extends StatefulWidget {
  const _TransferDialog({required this.assignment});

  final api.AssignmentDto assignment;

  @override
  State<_TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<_TransferDialog> {
  final TextEditingController _reason = TextEditingController();
  api.AllocatableTherapistDto? _therapist;
  late api.AssignmentRole _role = widget.assignment.role;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final reason = _reason.text.trim();
    if (_therapist == null || reason.length < 5 || reason.length > 500) {
      setState(() => _error = l10n.assignmentTransferError);
      return;
    }
    Navigator.of(context).pop(
      api.TransferAssignmentDto(
        therapistProfileId: _therapist!.therapistProfileId,
        reason: reason,
        role: _role,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.assignmentTransfer),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.assignmentTransferIntro(
                  patient: widget.assignment.patient.displayName,
                  therapist: widget.assignment.therapist.name,
                ),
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
              _TherapistPicker(
                serviceCode: widget.assignment.service!.code,
                selected: _therapist?.therapistProfileId,
                exclude: widget.assignment.therapist.therapistProfileId,
                onSelected: (therapist) =>
                    setState(() => _therapist = therapist),
              ),
              formGap,
              FilterChoice<api.AssignmentRole>(
                label: l10n.assignmentRole,
                value: _role,
                allowAny: false,
                options: api.AssignmentRole.values,
                optionLabel: (value) => assignmentRoleLabel(l10n, value),
                onChanged: (value) => setState(() => _role = value ?? _role),
              ),
              formGap,
              LabeledTextField(
                label: l10n.reasonLabel,
                helperText: l10n.reasonLength(min: 5, max: 500),
                controller: _reason,
                maxLines: 3,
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
        FilledButton(onPressed: _submit, child: Text(l10n.assignmentTransfer)),
      ],
    );
  }
}

/// A new assignment: patient, clinical service, therapist, role and start date.
class AllocationCreatePage extends ConsumerStatefulWidget {
  const AllocationCreatePage({
    super.key,
    this.patientId,
    this.fromPatient = false,
  });

  /// The patient chosen before, if any.
  final String? patientId;

  /// Opened below the page of [patientId], in Patients: it allocates for that patient and
  /// returns there, back or done. Otherwise it belongs to Allocation and returns to its list.
  /// Either way the form closes within its own destination: left open in another one, it kept
  /// the values just sent, ready to be sent again (found on a phone, M04).
  final bool fromPatient;

  @override
  ConsumerState<AllocationCreatePage> createState() =>
      _AllocationCreatePageState();
}

class _AllocationCreatePageState extends ConsumerState<AllocationCreatePage> {
  late String? _patientId = widget.patientId;
  String? _patientName;
  String _patientQuery = '';
  String? _serviceCode;
  api.AllocatableTherapistDto? _therapist;
  api.AssignmentRole _role = api.AssignmentRole.primary;
  late String _startsOn = isoDate(clinicToday(context));
  String? _failure;
  bool _busy = false;

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_patientId == null || _serviceCode == null || _therapist == null) {
      setState(
        () => _failure = _forOnePatient
            ? l10n.allocationIncompleteForPatient
            : l10n.allocationIncomplete,
      );
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final created = await runChange(
      context,
      ref,
      (client) => client.admin.adminAllocationCreate(
        body: api.CreateAssignmentDto(
          patientId: _patientId!,
          therapistProfileId: _therapist!.therapistProfileId,
          serviceCode: _serviceCode!,
          role: _role,
          startsOn: _startsOn,
        ),
      ),
      done: l10n.allocationCreated,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (created != null) {
      context.go(_returnPath);
    }
  }

  bool get _forOnePatient => widget.fromPatient && widget.patientId != null;

  String get _returnPath => _forOnePatient
      ? AdminPatientsPaths.patient(widget.patientId!)
      : AdminAllocationPaths.list;

  Widget _patientStep(AppLocalizations l10n) {
    final chosen = _patientId;
    if (chosen != null) {
      return Loader<api.AdminPatientDto>(
        key: ValueKey<String>(chosen),
        load: (client) => client.admin.adminPatientsGet(id: chosen),
        builder: (context, patient, reload) {
          // The summary names the patient also when the page was opened for one (from the
          // patient's record), not only after a search.
          if (_patientName == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _patientId == patient.id && _patientName == null) {
                setState(() => _patientName = patient.displayName);
              }
            });
          }
          return ListRow(
            title: patient.displayName,
            lines: <String>[
              patient.patientNumber ?? l10n.adminPatientNoNumber,
              patientStatusLabel(l10n, patient.status),
            ],
            // Opened from the patient's page, the form is for that patient only.
            status: _forOnePatient
                ? null
                : TextButton(
                    onPressed: () => setState(() {
                      _patientId = null;
                      _patientName = null;
                    }),
                    child: Text(l10n.allocationChangePatient),
                  ),
          );
        },
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SearchField(
          label: l10n.patientsSearch,
          onSearch: (value) => setState(() => _patientQuery = value),
        ),
        formGap,
        if (_patientQuery.isNotEmpty)
          PagedList<api.AdminPatientSummaryDto>(
            key: ValueKey<String>(_patientQuery),
            emptyMessage: l10n.adminPatientsEmpty,
            load: (client, cursor) async {
              final page = await client.admin.adminPatientsList(
                cursor: cursor,
                q: _patientQuery,
              );
              return (
                items: <api.AdminPatientSummaryDto>[
                  for (final patient in page.items)
                    if (patient.status == api.PatientStatus.active ||
                        patient.status == api.PatientStatus.prospective)
                      patient,
                ],
                next: page.nextCursor,
              );
            },
            itemBuilder: (context, patient) => ListRow(
              title: patient.displayName,
              lines: <String>[
                patient.patientNumber ?? l10n.adminPatientNoNumber,
              ],
              onTap: () => setState(() {
                _patientId = patient.id;
                _patientName = patient.displayName;
              }),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    return ClinicPage(
      title: l10n.allocationCreate,
      backLabel: _forOnePatient ? l10n.adminPatientTitle : l10n.navAllocation,
      backPath: _returnPath,
      maxWidth: 720,
      children: <Widget>[
        Text(
          _forOnePatient
              ? l10n.allocationCreateIntroForPatient
              : l10n.allocationCreateIntro,
        ),
        formGap,
        if (_failure != null) ...<Widget>[
          NoticeBanner(
            message: _failure!,
            tone: StatusTone.error,
            liveRegion: true,
          ),
          formGap,
        ],
        ClinicSection(
          title: l10n.allocationStepPatient,
          children: <Widget>[_patientStep(l10n)],
        ),
        ClinicSection(
          title: l10n.allocationStepService,
          children: <Widget>[
            Loader<api.AdminServiceListDto>(
              load: (client) => client.admin.adminServicesList(isActive: true),
              builder: (context, services, reload) => FilterChoice<String>(
                label: l10n.directoryService,
                value: _serviceCode,
                allowAny: false,
                options: <String>[
                  for (final service in services.items)
                    if (service.isClinical) service.code,
                ],
                optionLabel: (code) => services.items
                    .firstWhere((service) => service.code == code)
                    .name,
                onChanged: (value) => setState(() {
                  _serviceCode = value;
                  _therapist = null;
                }),
              ),
            ),
          ],
        ),
        if (_serviceCode != null)
          ClinicSection(
            title: l10n.allocationStepTherapist,
            children: <Widget>[
              Text(l10n.allocationTherapistHelp),
              formGap,
              _TherapistPicker(
                serviceCode: _serviceCode!,
                selected: _therapist?.therapistProfileId,
                onSelected: (therapist) =>
                    setState(() => _therapist = therapist),
              ),
            ],
          ),
        ClinicSection(
          title: l10n.allocationStepDetails,
          children: <Widget>[
            FilterChoice<api.AssignmentRole>(
              label: l10n.assignmentRole,
              value: _role,
              allowAny: false,
              options: api.AssignmentRole.values,
              optionLabel: (value) => assignmentRoleLabel(l10n, value),
              onChanged: (value) => setState(() => _role = value ?? _role),
            ),
            formGap,
            DateField(
              label: l10n.allocationStartsOn,
              value: _startsOn,
              first: today,
              last: DateTime(today.year + 1, today.month, today.day),
              onChanged: (value) => setState(() => _startsOn = value),
            ),
          ],
        ),
        if (_patientName != null || _therapist != null)
          Text(
            l10n.allocationSummary(
              patient: _patientName ?? l10n.allocationPatientChosen,
              therapist: _therapist?.fullName ?? '—',
            ),
          ),
        formGap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(l10n.allocationCreate),
          ),
        ),
      ],
    );
  }
}
