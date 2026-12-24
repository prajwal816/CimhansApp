import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// The therapist's patients (THR-02, THR-03), clinical access approval for the clinical director
// (M04-C) and the professional profile (THR-12). The API lists only patients with an active
// assignment and approved clinical access, and answers 404 for any other patient.

abstract final class TherapistClinicPaths {
  static const String patients = '/therapist/patients';
  static String patient(String id) => '/therapist/patients/$id';
  static const String clinicalAccess = '/therapist/more/clinical-access';
  static const String settings = '/therapist/more/settings';
  static const String professionalProfile =
      '/therapist/more/settings/professional-profile';
}

/// My Patients.
class TherapistPatientsPage extends StatefulWidget {
  const TherapistPatientsPage({super.key});

  @override
  State<TherapistPatientsPage> createState() => _TherapistPatientsPageState();
}

class _TherapistPatientsPageState extends State<TherapistPatientsPage> {
  String _q = '';
  String? _serviceCode;
  api.ClinicalAccessState? _access;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final access = _access;
    return ClinicPage(
      title: l10n.navPatients,
      children: <Widget>[
        if (access != null &&
            access != api.ClinicalAccessState.approved) ...<Widget>[
          NoticeBanner(
            title: l10n.myPatientsNoAccessTitle,
            message: l10n.myPatientsNoAccess,
            tone: StatusTone.warning,
          ),
          formGap,
        ],
        SearchField(
          label: l10n.patientsSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        Loader<api.ClinicDto>(
          load: (client) => client.clinic.clinicInformation(),
          builder: (context, clinic, reload) => FilterChoice<String>(
            label: l10n.directoryService,
            value: _serviceCode,
            options: <String>[
              for (final service in clinic.services) service.code,
            ],
            optionLabel: (code) => clinic.services
                .firstWhere((service) => service.code == code)
                .name,
            onChanged: (value) => setState(() => _serviceCode = value),
          ),
        ),
        formGap,
        PagedList<api.TherapistPatientSummaryDto>(
          key: ValueKey<String>('$_q|$_serviceCode'),
          emptyMessage: l10n.myPatientsEmpty,
          emptyIcon: Icons.people_outline,
          load: (client, cursor) async {
            final page = await client.therapist.therapistPatientsList(
              cursor: cursor,
              q: _q.isEmpty ? null : _q,
              serviceCode: _serviceCode,
            );
            if (mounted && page.clinicalAccess != _access) {
              setState(() => _access = page.clinicalAccess);
            }
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, patient) => ListRow(
            title: patient.displayName,
            lines: <String>[
              <String>[
                if (patient.patientNumber != null) patient.patientNumber!,
                readableDate(patient.dateOfBirth, l10n.localeName),
              ].join(' · '),
              patient.services.map((service) => service.name).join(', '),
              l10n.myPatientsSince(
                date: readableDate(patient.assignedSince, l10n.localeName),
              ),
            ],
            status: patientStatusChip(l10n, patient.status),
            onTap: () =>
                context.go(TherapistClinicPaths.patient(patient.patientId)),
          ),
        ),
      ],
    );
  }
}

/// A patient's overview: administrative details, the care team and the guardians the therapist
/// may contact. Clinical sections arrive with later milestones and say so.
class TherapistPatientOverviewPage extends StatelessWidget {
  const TherapistPatientOverviewPage({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.patientOverviewTitle,
      backLabel: l10n.navPatients,
      backPath: TherapistClinicPaths.patients,
      children: <Widget>[
        Loader<api.TherapistPatientOverviewDto>(
          key: ValueKey<String>(patientId),
          notFoundPath: TherapistClinicPaths.patients,
          load: (client) =>
              client.therapist.therapistPatientsOverview(patientId: patientId),
          builder: (context, patient, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ClinicSection(
                title: patient.displayName,
                trailing: patientStatusChip(l10n, patient.status),
                children: <Widget>[
                  LabelValue(
                    l10n.childDateOfBirth,
                    readableDate(patient.dateOfBirth, l10n.localeName),
                  ),
                  if (patient.patientNumber != null)
                    LabelValue(
                      l10n.childPatientNumberLabel,
                      patient.patientNumber!,
                    ),
                  LabelValue(
                    l10n.registerChildLanguage,
                    languageName(l10n, patient.preferredLanguage),
                  ),
                  LabelValue(l10n.childBranch, patient.branchName),
                  LabelValue(
                    l10n.patientOverviewMyServices,
                    patient.myServices
                        .map((service) => service.name)
                        .join(', '),
                  ),
                ],
              ),
              ClinicSection(
                title: l10n.navCareTeam,
                children: <Widget>[
                  for (final member in patient.careTeam)
                    ListRow(
                      title: member.isMe
                          ? l10n.patientOverviewYou(name: member.therapistName)
                          : member.therapistName,
                      lines: <String>[
                        member.designation,
                        <String>[
                          assignmentRoleLabel(l10n, member.role),
                          if (member.service != null) member.service!.name,
                          l10n.myPatientsSince(
                            date: readableDate(
                              member.startsOn,
                              l10n.localeName,
                            ),
                          ),
                        ].join(' · '),
                      ],
                    ),
                ],
              ),
              ClinicSection(
                title: l10n.patientOverviewGuardians,
                children: <Widget>[
                  if (patient.guardians.isEmpty)
                    Text(l10n.patientOverviewNoGuardians),
                  for (final guardian in patient.guardians)
                    ListRow(
                      title: guardian.name,
                      lines: <String>[
                        relationshipLabel(l10n, guardian.relationship),
                        if (guardian.isPrimary) l10n.childPrimaryGuardian,
                        if (guardian.canMessage) ...<String>[
                          ?guardian.email,
                          ?guardian.phoneE164,
                        ] else
                          l10n.patientOverviewNoContact,
                      ],
                    ),
                ],
              ),
              ClinicSection(
                title: l10n.patientOverviewLater,
                children: <Widget>[
                  Text(l10n.patientOverviewLaterIntro),
                  buttonGap,
                  for (final section in <String>[
                    l10n.navAppointments,
                    l10n.patientOverviewPlans,
                    l10n.patientOverviewActivities,
                    l10n.patientOverviewSubmissions,
                    l10n.patientOverviewNotes,
                    l10n.navReports,
                    l10n.navMessages,
                  ])
                    LabelValue(section, l10n.patientOverviewNotYet),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The roles only a clinical director grants (M02, `grant_requires_clinical_director`).
const List<String> clinicalRoleKeys = <String>[
  'clinical_supervisor',
  'clinical_director',
];

String clinicalAccessStateLabel(
  AppLocalizations l10n,
  api.ClinicalAccessState state,
) => switch (state) {
  api.ClinicalAccessState.pending => l10n.clinicalAccessPending,
  api.ClinicalAccessState.approved => l10n.clinicalAccessApproved,
  api.ClinicalAccessState.revoked => l10n.clinicalAccessRevoked,
};

StatusTone clinicalAccessTone(api.ClinicalAccessState state) => switch (state) {
  api.ClinicalAccessState.pending => StatusTone.warning,
  api.ClinicalAccessState.approved => StatusTone.success,
  api.ClinicalAccessState.revoked => StatusTone.neutral,
};

/// Clinical access approval (clinical director only). Approving or revoking needs a recent
/// sign-in; nobody decides about their own access; revoking never ends assignments by itself.
class ClinicalAccessPage extends ConsumerStatefulWidget {
  const ClinicalAccessPage({super.key});

  @override
  ConsumerState<ClinicalAccessPage> createState() => _ClinicalAccessPageState();
}

class _ClinicalAccessPageState extends ConsumerState<ClinicalAccessPage> {
  String _q = '';
  api.ClinicalAccessState? _state;
  int _generation = 0;

  Future<void> _decide(api.ClinicalAccessEntryDto entry, bool approve) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: approve
          ? l10n.clinicalAccessApproveTitle
          : l10n.clinicalAccessRevokeTitle,
      message: approve
          ? l10n.clinicalAccessApproveMessage(name: entry.fullName)
          : l10n.clinicalAccessRevokeMessage(
              name: entry.fullName,
              count: entry.activeAssignments,
            ),
      confirmLabel: approve
          ? l10n.clinicalAccessApprove
          : l10n.clinicalAccessRevoke,
      destructive: !approve,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => approve
          ? client.therapist.clinicalAccessApprove(
              therapistProfileId: entry.therapistProfileId,
            )
          : client.therapist.clinicalAccessRevoke(
              therapistProfileId: entry.therapistProfileId,
            ),
      done: approve ? l10n.clinicalAccessApproved : l10n.clinicalAccessRevoked,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  /// Grants or removes a clinical role (M02 clinical role grants: clinical director only).
  Future<void> _changeRole(
    api.ClinicalAccessEntryDto entry,
    String roleKey,
    bool grant,
  ) async {
    final l10n = AppLocalizations.of(context);
    final account = entry.account;
    if (account == null) {
      return;
    }
    final role = roleLabel(l10n, roleKey);
    final confirmed = await showConfirmationDialog(
      context,
      title: grant
          ? l10n.clinicalRoleGrantTitle(role: role)
          : l10n.clinicalRoleRevokeTitle(role: role),
      message: grant
          ? l10n.clinicalRoleGrantMessage(name: entry.fullName, role: role)
          : l10n.clinicalRoleRevokeMessage(name: entry.fullName, role: role),
      confirmLabel: grant ? l10n.clinicalRoleGrant : l10n.clinicalRoleRevoke,
      destructive: !grant,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => grant
          ? client.therapist.clinicalRolesGrant(
              userId: account.userId,
              body: api.GrantRoleDto(roleKey: roleKey),
            )
          : client.therapist.clinicalRolesRevoke(
              userId: account.userId,
              roleKey: roleKey,
            ),
      done: l10n.rolesChanged,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  List<Widget> _roleActions(api.ClinicalAccessEntryDto entry) {
    final l10n = AppLocalizations.of(context);
    final account = entry.account;
    if (account == null ||
        entry.isSelf ||
        entry.state != api.ClinicalAccessState.approved) {
      return const <Widget>[];
    }
    return <Widget>[
      for (final roleKey in clinicalRoleKeys)
        account.roles.contains(roleKey)
            ? TextButton(
                onPressed: () => _changeRole(entry, roleKey, false),
                child: Text(
                  l10n.clinicalRoleRemoveAction(role: roleLabel(l10n, roleKey)),
                ),
              )
            : TextButton(
                onPressed: () => _changeRole(entry, roleKey, true),
                child: Text(
                  l10n.clinicalRoleGrantAction(role: roleLabel(l10n, roleKey)),
                ),
              ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navClinicalAccess,
      children: <Widget>[
        Text(l10n.clinicalAccessIntro),
        formGap,
        SearchField(
          label: l10n.employeesSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        FilterChoice<api.ClinicalAccessState>(
          label: l10n.filterStatus,
          value: _state,
          options: api.ClinicalAccessState.values,
          optionLabel: (state) => clinicalAccessStateLabel(l10n, state),
          onChanged: (value) => setState(() => _state = value),
        ),
        formGap,
        PagedList<api.ClinicalAccessEntryDto>(
          key: ValueKey<String>('$_q|$_state|$_generation'),
          emptyMessage: l10n.clinicalAccessEmpty,
          load: (client, cursor) async {
            final page = await client.therapist.clinicalAccessList(
              cursor: cursor,
              q: _q.isEmpty ? null : _q,
              state: _state,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, entry) => Padding(
            padding: const EdgeInsets.only(bottom: CimhansSpacing.xs),
            child: CimhansCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.fullName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(entry.designation),
                  Text(
                    l10n.clinicalAccessAssignments(
                      count: entry.activeAssignments,
                    ),
                  ),
                  if (entry.account == null)
                    Text(l10n.clinicalAccessNoAccount)
                  else if (entry.account!.roles.any(clinicalRoleKeys.contains))
                    Text(
                      l10n.clinicalRolesHeld(
                        roles: entry.account!.roles
                            .where(clinicalRoleKeys.contains)
                            .map((key) => roleLabel(l10n, key))
                            .join(', '),
                      ),
                    ),
                  if (entry.approvedAt != null)
                    Text(
                      l10n.clinicalAccessApprovedOn(
                        date: ClinicTime.date(
                          entry.approvedAt!,
                          l10n.localeName,
                        ),
                      ),
                    ),
                  const SizedBox(height: CimhansSpacing.xxs),
                  StatusChip(
                    label: clinicalAccessStateLabel(l10n, entry.state),
                    tone: clinicalAccessTone(entry.state),
                  ),
                  if (entry.isSelf)
                    Padding(
                      padding: const EdgeInsets.only(top: CimhansSpacing.xxs),
                      child: Text(l10n.clinicalAccessSelf),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: CimhansSpacing.xs),
                      child: entry.state == api.ClinicalAccessState.approved
                          ? OutlinedButton(
                              onPressed: () => _decide(entry, false),
                              child: Text(l10n.clinicalAccessRevoke),
                            )
                          : FilledButton(
                              onPressed: () => _decide(entry, true),
                              child: Text(l10n.clinicalAccessApprove),
                            ),
                    ),
                  if (_roleActions(entry) case final actions
                      when actions.isNotEmpty)
                    Wrap(spacing: CimhansSpacing.xs, children: actions),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The therapist's directory profile and their proposed changes, which families see only
/// once an admin has approved them.
class ProfessionalProfilePage extends ConsumerStatefulWidget {
  const ProfessionalProfilePage({super.key});

  @override
  ConsumerState<ProfessionalProfilePage> createState() =>
      _ProfessionalProfilePageState();
}

class _ProfessionalProfilePageState
    extends ConsumerState<ProfessionalProfilePage> {
  int _generation = 0;

  void _reload() => setState(() => _generation++);

  Future<void> _withdraw() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.profileWithdrawTitle,
      message: l10n.profileWithdrawMessage,
      confirmLabel: l10n.profileWithdraw,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final done = await runChange<bool>(context, ref, (client) async {
      await client.therapist.therapistProfileWithdraw();
      return true;
    }, done: l10n.profileWithdrawn);
    if (done != null && mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.profileTitle,
      backLabel: l10n.navSettings,
      backPath: TherapistClinicPaths.settings,
      children: <Widget>[
        Loader<api.OwnProfessionalProfileDto>(
          key: ValueKey<int>(_generation),
          load: (client) => client.therapist.therapistProfileGet(),
          builder: (context, profile, reload) {
            final pending = profile.pendingChange;
            final decision = profile.lastDecision;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                NoticeBanner(
                  message: profile.directoryPublished
                      ? l10n.profilePublished
                      : l10n.profileNotPublished,
                  tone: StatusTone.info,
                ),
                formGap,
                _ProfileValues(
                  title: l10n.profileCurrent,
                  values: profile.current,
                  header: <Widget>[
                    LabelValue(l10n.profileName, profile.fullName),
                    LabelValue(l10n.profileDesignation, profile.designation),
                  ],
                ),
                if (decision != null && pending == null)
                  NoticeBanner(
                    message: switch ((decision.status, decision.reviewNote)) {
                      (api.ProfileDecision.approved, _) =>
                        l10n.profileLastApproved,
                      (_, final String note) => l10n.profileLastRejected(
                        note: note,
                      ),
                      _ => l10n.profileLastRejectedNoNote,
                    },
                    tone: decision.status == api.ProfileDecision.approved
                        ? StatusTone.success
                        : StatusTone.warning,
                  ),
                if (pending != null) ...<Widget>[
                  _ProfileValues(
                    title: l10n.profilePending(
                      date: ClinicTime.date(
                        pending.submittedAt,
                        l10n.localeName,
                      ),
                    ),
                    values: pending.proposed,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton(
                      onPressed: _withdraw,
                      child: Text(l10n.profileWithdraw),
                    ),
                  ),
                ] else ...<Widget>[
                  formGap,
                  _ProposeForm(current: profile.current, onSubmitted: _reload),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ProfileValues extends StatelessWidget {
  const _ProfileValues({
    required this.title,
    required this.values,
    this.header = const <Widget>[],
  });

  final String title;
  final api.ProfileValuesDto values;
  final List<Widget> header;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicSection(
      title: title,
      children: <Widget>[
        ...header,
        LabelValue(l10n.profileBio, values.bio ?? l10n.profileEmpty),
        LabelValue(
          l10n.directoryExperience,
          values.experienceYears == null
              ? l10n.profileEmpty
              : l10n.directoryYears(years: values.experienceYears!),
        ),
        LabelValue(
          l10n.directoryLanguage,
          values.languages.map((value) => languageName(l10n, value)).join(', '),
        ),
        LabelValue(
          l10n.directorySpecialization,
          values.specializations.isEmpty
              ? l10n.profileEmpty
              : values.specializations.join(', '),
        ),
      ],
    );
  }
}

class _ProposeForm extends ConsumerStatefulWidget {
  const _ProposeForm({required this.current, required this.onSubmitted});

  final api.ProfileValuesDto current;
  final VoidCallback onSubmitted;

  @override
  ConsumerState<_ProposeForm> createState() => _ProposeFormState();
}

class _ProposeFormState extends ConsumerState<_ProposeForm> {
  late final TextEditingController _bio = TextEditingController(
    text: widget.current.bio ?? '',
  );
  late final TextEditingController _experience = TextEditingController(
    text: widget.current.experienceYears?.toString() ?? '',
  );
  late final TextEditingController _specializations = TextEditingController(
    text: widget.current.specializations.join(', '),
  );
  late final Set<api.Language> _languages = widget.current.languages.toSet();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _bio.dispose();
    _experience.dispose();
    _specializations.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final bio = _bio.text.trim();
    final experienceText = _experience.text.trim();
    final experience = experienceText.isEmpty
        ? null
        : int.tryParse(experienceText);
    final specializations = <String>{
      for (final item in _specializations.text.split(','))
        if (item.trim().isNotEmpty) item.trim(),
    }.toList();
    if (bio.length > 2000 ||
        (experienceText.isNotEmpty &&
            (experience == null || experience < 0 || experience > 70)) ||
        _languages.isEmpty ||
        specializations.length > 12 ||
        specializations.any((item) => item.length < 2 || item.length > 60)) {
      setState(() => _error = l10n.profileFormInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final done = await runChange(
      context,
      ref,
      (client) => client.therapist.therapistProfilePropose(
        body: api.ProposeProfileChangeDto(
          bio: (value: bio.isEmpty ? null : bio),
          experienceYears: (value: experience),
          languages: _languages.toList(),
          specializations: specializations,
        ),
      ),
      done: l10n.profileSubmitted,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (done != null) {
      widget.onSubmitted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicSection(
      title: l10n.profileProposeTitle,
      children: <Widget>[
        Text(l10n.profileProposeIntro),
        formGap,
        if (_error != null) ...<Widget>[
          NoticeBanner(
            message: _error!,
            tone: StatusTone.error,
            liveRegion: true,
          ),
          formGap,
        ],
        LabeledTextField(label: l10n.profileBio, controller: _bio, maxLines: 5),
        formGap,
        LabeledTextField(
          label: l10n.profileExperienceYears,
          controller: _experience,
          keyboardType: TextInputType.number,
        ),
        formGap,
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
                selected: _languages.contains(language),
                onSelected: (selected) => setState(
                  () => selected
                      ? _languages.add(language)
                      : _languages.remove(language),
                ),
              ),
          ],
        ),
        formGap,
        LabeledTextField(
          label: l10n.profileSpecializations,
          controller: _specializations,
          helperText: l10n.profileSpecializationsHelp,
        ),
        formGap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(l10n.profileSubmit),
          ),
        ),
      ],
    );
  }
}

/// Settings entry that opens the professional profile.
class ProfessionalProfileTile extends StatelessWidget {
  const ProfessionalProfileTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.badge_outlined),
      title: Text(l10n.profileTitle),
      subtitle: Text(l10n.profileTileSubtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.go(TherapistClinicPaths.professionalProfile),
    );
  }
}
