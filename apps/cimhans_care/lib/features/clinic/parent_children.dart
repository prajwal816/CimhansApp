import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// A parent's children (PAR-03, PAR-04, PAR-07): registration, the children list with each
// link's status, a child's profile and care team. The API shows a child's details only to a
// verified guardian with a valid link; the app shows what it is given and nothing else.

abstract final class ParentChildrenPaths {
  static const String list = '/parent/children';
  static const String register = '/parent/children/register';
  static String child(String patientId) => '/parent/children/$patientId';
  static const String careTeam = '/parent/more/care-team';
  static String careTeamProfile(String id) => '/parent/more/care-team/$id';
  static String childTeamProfile(String patientId, String id) =>
      '/parent/children/$patientId/team/$id';
  static const String directory = '/parent/more/directory';
  static String directoryProfile(String id) => '/parent/more/directory/$id';
}

/// Where a directory profile was opened from: its back link, and Android's back button, return
/// there.
sealed class ProfileOrigin {
  const ProfileOrigin();
}

final class FromDirectory extends ProfileOrigin {
  const FromDirectory();
}

final class FromCareTeam extends ProfileOrigin {
  const FromCareTeam();
}

final class FromChild extends ProfileOrigin {
  const FromChild(this.patientId);

  final String patientId;
}

/// The parent's children: verified links, and their own registrations waiting or refused.
class ChildrenPage extends StatelessWidget {
  const ChildrenPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.childrenTitle,
      backLabel: l10n.navHome,
      backPath: '/parent',
      actions: <Widget>[
        FilledButton.icon(
          onPressed: () => context.go(ParentChildrenPaths.register),
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: Text(l10n.childrenRegister),
        ),
      ],
      children: <Widget>[
        Loader<api.ChildListDto>(
          load: (client) => client.parent.parentChildrenList(),
          builder: (context, list, reload) => list.items.isEmpty
              ? EmptyState(
                  message: l10n.childrenEmpty,
                  icon: Icons.child_care_outlined,
                  actionLabel: l10n.childrenRegister,
                  onAction: () => context.go(ParentChildrenPaths.register),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final child in list.items) _ChildRow(child: child),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ChildRow extends StatelessWidget {
  const _ChildRow({required this.child});

  final api.ChildListItemDto child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final relationship = relationshipLabel(l10n, child.relationship);
    return switch (child.linkStatus) {
      api.ChildLinkStatus.verified => ListRow(
        title: child.displayName,
        lines: <String>[
          relationship,
          if (child.patientNumber != null)
            l10n.childPatientNumber(number: child.patientNumber!),
        ],
        status: switch (child.patientStatus) {
          final status? => patientStatusChip(l10n, status),
          null => null,
        },
        onTap: () => context.go(ParentChildrenPaths.child(child.patientId)),
      ),
      api.ChildLinkStatus.pending => ListRow(
        title: child.displayName,
        lines: <String>[relationship, l10n.childPendingGuidance],
        status: StatusChip(
          label: l10n.childLinkPending,
          tone: StatusTone.warning,
        ),
      ),
      // Never the clinic's reason: only what the parent can do next.
      api.ChildLinkStatus.rejected => ListRow(
        title: child.displayName,
        lines: <String>[relationship, l10n.childRejectedGuidance],
        status: StatusChip(
          label: l10n.childLinkRejected,
          tone: StatusTone.error,
        ),
      ),
    };
  }
}

/// Registers a child: the details, a confirmation, then the request waits for the clinic to
/// verify the relationship. Nothing is linked automatically.
class RegisterChildPage extends ConsumerStatefulWidget {
  const RegisterChildPage({super.key});

  @override
  ConsumerState<RegisterChildPage> createState() => _RegisterChildPageState();
}

class _RegisterChildPageState extends ConsumerState<RegisterChildPage> {
  final TextEditingController _firstName = TextEditingController();
  final TextEditingController _lastName = TextEditingController();
  final TextEditingController _preferredName = TextEditingController();
  final TextEditingController _note = TextEditingController();
  String? _dateOfBirth;
  api.Language _language = api.Language.en;
  api.GuardianRelationship? _relationship;
  Map<String, String> _errors = const <String, String>{};
  bool _confirming = false;
  bool _busy = false;
  String? _failure;
  api.ChildListItemDto? _registered;

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _preferredName.dispose();
    _note.dispose();
    super.dispose();
  }

  Map<String, String> _validate(AppLocalizations l10n) => <String, String>{
    if (_firstName.text.trim().isEmpty || _firstName.text.trim().length > 80)
      'firstName': l10n.registerChildFirstNameError,
    if (_lastName.text.trim().length > 80)
      'lastName': l10n.fieldTooLong(max: 80),
    if (_preferredName.text.trim().length > 80)
      'preferredName': l10n.fieldTooLong(max: 80),
    if (_dateOfBirth == null) 'dateOfBirth': l10n.registerChildDateOfBirthError,
    if (_relationship == null)
      'relationship': l10n.registerChildRelationshipError,
    if (_note.text.trim().length > 200) 'note': l10n.fieldTooLong(max: 200),
  };

  void _review() {
    final l10n = AppLocalizations.of(context);
    final errors = _validate(l10n);
    setState(() {
      _errors = errors;
      _confirming = errors.isEmpty;
      _failure = null;
    });
  }

  String? _optional(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final created = await sendChange(
        ref,
        (client) => client.parent.parentChildrenRegister(
          body: api.RegisterChildDto(
            firstName: _firstName.text.trim(),
            lastName: _optional(_lastName),
            preferredName: _optional(_preferredName),
            dateOfBirth: _dateOfBirth!,
            preferredLanguage: _language,
            relationship: _relationship!,
            relationshipNote: _optional(_note),
          ),
        ),
      );
      if (mounted) {
        setState(() => _registered = created);
      }
    } on ApiProblem catch (problem) {
      if (mounted) {
        setState(() {
          _failure = problem.code == 'already_exists'
              ? l10n.registerChildDuplicate
              : clinicProblemMessage(l10n, problem);
          _confirming = false;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final registered = _registered;
    if (registered != null) {
      return ClinicPage(
        title: l10n.registerChildDoneTitle,
        children: <Widget>[
          NoticeBanner(
            message: l10n.registerChildDoneMessage(
              name: registered.displayName,
            ),
            tone: StatusTone.success,
            liveRegion: true,
          ),
          formGap,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton(
              onPressed: () => context.go(ParentChildrenPaths.list),
              child: Text(l10n.registerChildBackToList),
            ),
          ),
        ],
      );
    }
    final today = clinicToday(context);
    return ClinicPage(
      title: l10n.registerChildTitle,
      backLabel: l10n.childrenTitle,
      backPath: ParentChildrenPaths.list,
      maxWidth: 640,
      children: <Widget>[
        Text(l10n.registerChildIntro),
        formGap,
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
          enabled: !_confirming,
        ),
        formGap,
        LabeledTextField(
          label: l10n.registerChildLastName,
          controller: _lastName,
          errorText: _errors['lastName'],
          enabled: !_confirming,
        ),
        formGap,
        LabeledTextField(
          label: l10n.registerChildPreferredName,
          controller: _preferredName,
          errorText: _errors['preferredName'],
          enabled: !_confirming,
        ),
        formGap,
        DateField(
          label: l10n.registerChildDateOfBirth,
          value: _dateOfBirth,
          errorText: _errors['dateOfBirth'],
          first: DateTime(1900, 1, 2),
          last: today,
          enabled: !_confirming,
          onChanged: (value) => setState(() => _dateOfBirth = value),
        ),
        formGap,
        FilterChoice<api.Language>(
          label: l10n.registerChildLanguage,
          value: _language,
          allowAny: false,
          options: api.Language.values,
          enabled: !_confirming,
          optionLabel: (value) => languageName(l10n, value),
          onChanged: (value) =>
              setState(() => _language = value ?? api.Language.en),
        ),
        formGap,
        FilterChoice<api.GuardianRelationship>(
          label: l10n.registerChildRelationship,
          value: _relationship,
          allowAny: false,
          options: api.GuardianRelationship.values,
          enabled: !_confirming,
          optionLabel: (value) => relationshipLabel(l10n, value),
          onChanged: (value) => setState(() => _relationship = value),
        ),
        if (_errors['relationship'] != null)
          Text(
            _errors['relationship']!,
            style: TextStyle(color: CimhansPalette.of(context).error),
          ),
        formGap,
        LabeledTextField(
          label: l10n.registerChildRelationshipNote,
          controller: _note,
          errorText: _errors['note'],
          enabled: !_confirming,
        ),
        formGap,
        if (_confirming) ...<Widget>[
          NoticeBanner(
            title: l10n.registerChildConfirmTitle,
            message: l10n.registerChildConfirmMessage,
            tone: StatusTone.info,
          ),
          formGap,
          Wrap(
            spacing: CimhansSpacing.xs,
            runSpacing: CimhansSpacing.xs,
            children: <Widget>[
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(l10n.registerChildConfirm),
              ),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => setState(() => _confirming = false),
                child: Text(l10n.registerChildEdit),
              ),
            ],
          ),
        ] else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton(
              onPressed: _review,
              child: Text(l10n.registerChildReview),
            ),
          ),
      ],
    );
  }
}

/// One child's profile: what a verified guardian may see.
class ChildProfilePage extends StatelessWidget {
  const ChildProfilePage({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.childProfileTitle,
      backLabel: l10n.childrenTitle,
      backPath: ParentChildrenPaths.list,
      children: <Widget>[
        Loader<api.ChildProfileDto>(
          // A new child is a new loader: nothing of the previous child stays on screen.
          key: ValueKey<String>(patientId),
          notFoundPath: ParentChildrenPaths.list,
          load: (client) =>
              client.parent.parentChildrenProfile(patientId: patientId),
          builder: (context, child, reload) => _ChildProfile(child: child),
        ),
      ],
    );
  }
}

class _ChildProfile extends StatelessWidget {
  const _ChildProfile({required this.child});

  final api.ChildProfileDto child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final permissions = child.permissions;
    String yesNo(bool value) => value ? l10n.valueYes : l10n.valueNo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ClinicSection(
          title: child.displayName,
          trailing: patientStatusChip(l10n, child.status),
          children: <Widget>[
            LabelValue(
              l10n.childDateOfBirth,
              readableDate(child.dateOfBirth, l10n.localeName),
            ),
            LabelValue(
              l10n.registerChildLanguage,
              languageName(l10n, child.preferredLanguage),
            ),
            if (child.patientNumber != null)
              LabelValue(l10n.childPatientNumberLabel, child.patientNumber!),
            LabelValue(l10n.childBranch, child.branchName),
          ],
        ),
        ClinicSection(
          title: l10n.childYourLink,
          children: <Widget>[
            LabelValue(
              l10n.registerChildRelationship,
              relationshipLabel(l10n, child.relationship),
            ),
            LabelValue(l10n.childPrimaryGuardian, yesNo(child.isPrimary)),
            LabelValue(l10n.permissionCanBook, yesNo(permissions.canBook)),
            LabelValue(
              l10n.permissionCanViewReports,
              yesNo(permissions.canViewClinicalReports),
            ),
            LabelValue(
              l10n.permissionCanMessage,
              yesNo(permissions.canMessage),
            ),
            LabelValue(
              l10n.permissionCanManageBilling,
              yesNo(permissions.canManageBilling),
            ),
          ],
        ),
        ClinicSection(
          title: l10n.childServices,
          children: <Widget>[
            if (child.services.isEmpty) Text(l10n.childServicesNone),
            for (final service in child.services) Text(service.name),
          ],
        ),
        ClinicSection(
          title: l10n.navCareTeam,
          children: <Widget>[
            if (child.careTeam.isEmpty) Text(l10n.careTeamNone),
            for (final member in child.careTeam)
              _CareTeamMember(
                member: member,
                profilePath: (id) =>
                    ParentChildrenPaths.childTeamProfile(child.patientId, id),
              ),
          ],
        ),
        ClinicSection(
          title: l10n.childOtherGuardians,
          children: <Widget>[
            if (child.otherGuardians.isEmpty)
              Text(l10n.childOtherGuardiansNone),
            for (final guardian in child.otherGuardians)
              LabelValue(
                guardian.name,
                relationshipLabel(l10n, guardian.relationship),
              ),
          ],
        ),
      ],
    );
  }
}

class _CareTeamMember extends StatelessWidget {
  const _CareTeamMember({required this.member, required this.profilePath});

  final api.ChildCareTeamMemberDto member;

  /// The member's directory profile, below the page that lists them.
  final String Function(String directoryId) profilePath;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final directoryId = member.directoryId;
    return ListRow(
      title: member.name,
      lines: <String>[
        member.designation,
        <String>[
          assignmentRoleLabel(l10n, member.role),
          if (member.service != null) member.service!.name,
        ].join(' · '),
      ],
      onTap: directoryId == null
          ? null
          : () => context.go(profilePath(directoryId)),
    );
  }
}

/// The care team of one child, from the clinic's current assignments. Appointments and
/// messages open from here once they exist (M05, M07).
class CareTeamPage extends StatefulWidget {
  const CareTeamPage({super.key});

  @override
  State<CareTeamPage> createState() => _CareTeamPageState();
}

class _CareTeamPageState extends State<CareTeamPage> {
  String? _patientId;
  int _generation = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navCareTeam,
      actions: <Widget>[
        OutlinedButton.icon(
          onPressed: () => setState(() => _generation++),
          icon: const Icon(Icons.refresh),
          label: Text(l10n.actionRefresh),
        ),
      ],
      children: <Widget>[
        Loader<api.ChildListDto>(
          key: ValueKey<int>(_generation),
          load: (client) => client.parent.parentChildrenList(),
          builder: (context, list, reload) {
            final verified = <api.ChildListItemDto>[
              for (final child in list.items)
                if (child.linkStatus == api.ChildLinkStatus.verified) child,
            ];
            if (verified.isEmpty) {
              return EmptyState(
                message: l10n.careTeamNoChildren,
                icon: Icons.groups_outlined,
              );
            }
            final selected =
                verified.any((child) => child.patientId == _patientId)
                ? _patientId!
                : verified.first.patientId;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (verified.length > 1) ...<Widget>[
                  FilterChoice<String>(
                    key: ValueKey<String>('child-$selected'),
                    label: l10n.careTeamChild,
                    value: selected,
                    allowAny: false,
                    options: <String>[
                      for (final child in verified) child.patientId,
                    ],
                    optionLabel: (id) => verified
                        .firstWhere((child) => child.patientId == id)
                        .displayName,
                    onChanged: (id) => setState(() => _patientId = id),
                  ),
                  formGap,
                ],
                Loader<api.ChildCareTeamDto>(
                  key: ValueKey<String>('team-$selected-$_generation'),
                  load: (client) =>
                      client.parent.parentChildrenCareTeam(patientId: selected),
                  builder: (context, team, reload) => team.items.isEmpty
                      ? EmptyState(
                          message: l10n.careTeamNone,
                          icon: Icons.groups_outlined,
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            for (final member in team.items)
                              _CareTeamMember(
                                member: member,
                                profilePath:
                                    ParentChildrenPaths.careTeamProfile,
                              ),
                          ],
                        ),
                ),
                formGap,
                NoticeBanner(
                  message: l10n.careTeamLaterFeatures,
                  tone: StatusTone.info,
                ),
                buttonGap,
                Wrap(
                  spacing: CimhansSpacing.xs,
                  runSpacing: CimhansSpacing.xs,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.event_outlined),
                      label: Text(l10n.careTeamBookLater),
                    ),
                    OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: Text(l10n.careTeamMessageLater),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The employee directory (PAR-13): approved profiles only, never contact details.
class DirectoryPage extends StatefulWidget {
  const DirectoryPage({super.key});

  @override
  State<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends State<DirectoryPage> {
  String _q = '';
  String? _specialization;
  String? _serviceCode;
  api.Language? _language;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navDirectory,
      children: <Widget>[
        SearchField(
          label: l10n.directorySearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        Loader<api.DirectoryFiltersDto>(
          load: (client) => client.directory.directoryFilters(),
          builder: (context, filters, reload) => Wrap(
            spacing: CimhansSpacing.sm,
            runSpacing: CimhansSpacing.sm,
            children: <Widget>[
              SizedBox(
                width: 260,
                child: FilterChoice<String>(
                  label: l10n.directorySpecialization,
                  value: _specialization,
                  options: filters.specializations,
                  optionLabel: (value) => value,
                  onChanged: (value) => setState(() => _specialization = value),
                ),
              ),
              SizedBox(
                width: 260,
                child: FilterChoice<String>(
                  label: l10n.directoryService,
                  value: _serviceCode,
                  options: <String>[
                    for (final service in filters.services) service.code,
                  ],
                  optionLabel: (code) => filters.services
                      .firstWhere((service) => service.code == code)
                      .name,
                  onChanged: (value) => setState(() => _serviceCode = value),
                ),
              ),
              SizedBox(
                width: 200,
                child: FilterChoice<api.Language>(
                  label: l10n.directoryLanguage,
                  value: _language,
                  options: filters.languages,
                  optionLabel: (value) => languageName(l10n, value),
                  onChanged: (value) => setState(() => _language = value),
                ),
              ),
            ],
          ),
        ),
        formGap,
        PagedList<api.DirectoryEmployeeDto>(
          key: ValueKey<String>(
            '$_q|$_specialization|$_serviceCode|$_language',
          ),
          emptyMessage: l10n.directoryEmpty,
          emptyIcon: Icons.contacts_outlined,
          load: (client, cursor) async {
            final page = await client.directory.directoryList(
              cursor: cursor,
              q: _q.isEmpty ? null : _q,
              specialization: _specialization,
              serviceCode: _serviceCode,
              language: _language,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, employee) => ListRow(
            title: employee.displayName,
            lines: <String>[
              employee.designation,
              if (employee.services.isNotEmpty)
                employee.services.map((service) => service.name).join(', '),
            ],
            onTap: () =>
                context.go(ParentChildrenPaths.directoryProfile(employee.id)),
          ),
        ),
      ],
    );
  }
}

/// One directory profile, with the booking entry point that M05 enables. Opened from the
/// directory, the care team or a child's profile, it returns there.
class DirectoryProfilePage extends StatelessWidget {
  const DirectoryProfilePage({
    super.key,
    required this.id,
    this.origin = const FromDirectory(),
  });

  final String id;
  final ProfileOrigin origin;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (backLabel, backPath) = switch (origin) {
      FromDirectory() => (l10n.navDirectory, ParentChildrenPaths.directory),
      FromCareTeam() => (l10n.navCareTeam, ParentChildrenPaths.careTeam),
      FromChild(:final patientId) => (
        l10n.childProfileTitle,
        ParentChildrenPaths.child(patientId),
      ),
    };
    return ClinicPage(
      title: l10n.directoryProfileTitle,
      backLabel: backLabel,
      backPath: backPath,
      children: <Widget>[
        Loader<api.DirectoryEmployeeDto>(
          key: ValueKey<String>(id),
          notFoundPath: backPath,
          load: (client) => client.directory.directoryGet(id: id),
          builder: (context, employee, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ClinicSection(
                title: employee.displayName,
                children: <Widget>[
                  Text(employee.designation),
                  if (employee.bio != null) ...<Widget>[
                    buttonGap,
                    Text(employee.bio!),
                  ],
                  buttonGap,
                  if (employee.experienceYears != null)
                    LabelValue(
                      l10n.directoryExperience,
                      l10n.directoryYears(years: employee.experienceYears!),
                    ),
                  if (employee.languages.isNotEmpty)
                    LabelValue(
                      l10n.directoryLanguage,
                      employee.languages
                          .map((value) => languageName(l10n, value))
                          .join(', '),
                    ),
                  if (employee.specializations.isNotEmpty)
                    LabelValue(
                      l10n.directorySpecialization,
                      employee.specializations.join(', '),
                    ),
                  if (employee.services.isNotEmpty)
                    LabelValue(
                      l10n.directoryService,
                      employee.services
                          .map((service) => service.name)
                          .join(', '),
                    ),
                ],
              ),
              if (employee.credentials.isNotEmpty)
                ClinicSection(
                  title: l10n.directoryCredentials,
                  children: <Widget>[
                    for (final credential in employee.credentials)
                      LabelValue(
                        credential.title,
                        credential.issuingBody ?? '',
                      ),
                  ],
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(l10n.directoryBookLater),
                ),
              ),
              buttonGap,
              Text(l10n.directoryBookLaterNote),
            ],
          ),
        ),
      ],
    );
  }
}
