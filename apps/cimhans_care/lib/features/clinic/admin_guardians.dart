import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/admin_patients.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Guardian verification (M04-B, decision D8) and parent accounts. A link gives a parent access
// to a child only once verified; each of its four permissions is enforced on its own by the API,
// and a revocation applies to the parent's next request.

abstract final class AdminGuardiansPaths {
  static const String queue = '/admin/more/guardians';
  static String link(String id) => '/admin/more/guardians/$id';
  static const String parents = '/admin/more/parents';
  static String parent(String userId) => '/admin/more/parents/$userId';
}

String verificationMethodLabel(
  AppLocalizations l10n,
  api.GuardianVerificationMethod method,
) => switch (method) {
  api.GuardianVerificationMethod.inPersonDocuments =>
    l10n.verifyMethodDocuments,
  api.GuardianVerificationMethod.courtOrderReviewed =>
    l10n.verifyMethodCourtOrder,
  api.GuardianVerificationMethod.existingClinicRecord =>
    l10n.verifyMethodClinicRecord,
  api.GuardianVerificationMethod.other => l10n.verifyMethodOther,
};

String _historyLabel(AppLocalizations l10n, String action) => switch (action) {
  'child.register' => l10n.linkEventRegistered,
  'guardian_link.create' => l10n.linkEventCreated,
  'guardian_link.verify' => l10n.linkEventVerified,
  'guardian_link.reject' => l10n.linkEventRejected,
  'guardian_link.revoke' => l10n.linkEventRevoked,
  'guardian_link.update' => l10n.linkEventUpdated,
  _ => action,
};

/// The verification queue: links waiting for a decision first, every status on request.
class GuardianQueuePage extends StatefulWidget {
  const GuardianQueuePage({super.key});

  @override
  State<GuardianQueuePage> createState() => _GuardianQueuePageState();
}

class _GuardianQueuePageState extends State<GuardianQueuePage> {
  String _q = '';
  api.GuardianLinkStatus? _status = api.GuardianLinkStatus.pending;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navGuardians,
      children: <Widget>[
        Text(l10n.guardianQueueIntro),
        formGap,
        SearchField(
          label: l10n.guardianQueueSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        FilterChoice<api.GuardianLinkStatus>(
          label: l10n.filterStatus,
          value: _status,
          options: api.GuardianLinkStatus.values,
          optionLabel: (value) => guardianLinkStatusLabel(l10n, value),
          onChanged: (value) => setState(() => _status = value),
        ),
        formGap,
        PagedList<api.GuardianLinkDto>(
          key: ValueKey<String>('$_q|$_status'),
          emptyMessage: _status == api.GuardianLinkStatus.pending
              ? l10n.guardianQueueEmpty
              : l10n.guardianListEmpty,
          emptyIcon: Icons.verified_user_outlined,
          load: (client, cursor) async {
            final page = await client.admin.adminGuardianLinksList(
              cursor: cursor,
              q: _q.isEmpty ? null : _q,
              status: _status,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, link) => ListRow(
            title: l10n.guardianLinkTitle(
              parent: link.parent.fullName,
              patient: link.patient.displayName,
            ),
            lines: <String>[
              relationshipLabel(l10n, link.relationship),
              link.requestedByParent
                  ? l10n.guardianRequestedByParent(
                      date: ClinicTime.date(link.createdAt, l10n.localeName),
                    )
                  : l10n.guardianAddedByClinic(
                      date: ClinicTime.date(link.createdAt, l10n.localeName),
                    ),
            ],
            status: guardianLinkStatusChip(l10n, link.status),
            onTap: () => context.go(AdminGuardiansPaths.link(link.id)),
          ),
        ),
      ],
    );
  }
}

/// One guardian link: who and which child, its permissions, the decision and its history.
class GuardianLinkPage extends ConsumerStatefulWidget {
  const GuardianLinkPage({super.key, required this.linkId});

  final String linkId;

  @override
  ConsumerState<GuardianLinkPage> createState() => _GuardianLinkPageState();
}

class _GuardianLinkPageState extends ConsumerState<GuardianLinkPage> {
  int _generation = 0;

  void _reload() => setState(() => _generation++);

  Future<void> _reject(api.GuardianLinkDetailDto link) async {
    final l10n = AppLocalizations.of(context);
    final reason = await showReasonDialog(
      context,
      title: l10n.guardianRejectTitle,
      message: l10n.guardianRejectMessage,
      confirmLabel: l10n.guardianReject,
      destructive: true,
    );
    if (reason == null || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminGuardianLinksReject(
        id: link.id,
        body: api.GuardianLinkReasonDto(reason: reason),
      ),
      done: l10n.guardianRejected,
    );
    if (done != null && mounted) {
      _reload();
    }
  }

  Future<void> _revoke(api.GuardianLinkDetailDto link) async {
    final l10n = AppLocalizations.of(context);
    final reason = await showReasonDialog(
      context,
      title: l10n.guardianRevokeTitle,
      message: l10n.guardianRevokeMessage(
        parent: link.parent.fullName,
        patient: link.patient.displayName,
      ),
      confirmLabel: l10n.guardianRevoke,
      destructive: true,
    );
    if (reason == null || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminGuardianLinksRevoke(
        id: link.id,
        body: api.GuardianLinkReasonDto(reason: reason),
      ),
      done: l10n.guardianRevoked,
    );
    if (done != null && mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.guardianLinkHeading,
      backLabel: l10n.navGuardians,
      backPath: AdminGuardiansPaths.queue,
      children: <Widget>[
        Loader<api.GuardianLinkDetailDto>(
          key: ValueKey<String>('${widget.linkId}|$_generation'),
          notFoundPath: AdminGuardiansPaths.queue,
          load: (client) =>
              client.admin.adminGuardianLinksGet(id: widget.linkId),
          builder: (context, link, reload) {
            final verification = link.verification;
            final revocation = link.revocation;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ClinicSection(
                  title: l10n.guardianLinkChild,
                  trailing: holds(ref, Permissions.patientsViewAdmin)
                      ? TextButton(
                          onPressed: () => context.go(
                            AdminPatientsPaths.patient(link.patient.id),
                          ),
                          child: Text(l10n.guardianOpenPatient),
                        )
                      : null,
                  children: <Widget>[
                    LabelValue(l10n.profileName, link.patient.displayName),
                    LabelValue(
                      l10n.childDateOfBirth,
                      readableDate(link.patient.dateOfBirth, l10n.localeName),
                    ),
                    LabelValue(
                      l10n.childPatientNumberLabel,
                      link.patient.patientNumber ?? l10n.adminPatientNoNumber,
                    ),
                    LabelValue(
                      l10n.filterStatus,
                      patientStatusLabel(l10n, link.patient.status),
                    ),
                  ],
                ),
                ClinicSection(
                  title: l10n.guardianLinkParent,
                  trailing: holds(ref, Permissions.parentsManage)
                      ? TextButton(
                          onPressed: () => context.go(
                            AdminGuardiansPaths.parent(link.parent.userId),
                          ),
                          child: Text(l10n.guardianOpenParent),
                        )
                      : null,
                  children: <Widget>[
                    LabelValue(l10n.profileName, link.parent.fullName),
                    LabelValue(l10n.parentEmail, link.parent.email),
                    if (link.parent.phoneE164 != null)
                      LabelValue(l10n.parentPhone, link.parent.phoneE164!),
                    LabelValue(
                      l10n.parentAccount,
                      accountStatusLabel(l10n, link.parent.accountStatus),
                    ),
                  ],
                ),
                ClinicSection(
                  title: l10n.guardianLinkDetails,
                  trailing: guardianLinkStatusChip(l10n, link.status),
                  children: <Widget>[
                    LabelValue(
                      l10n.registerChildRelationship,
                      relationshipLabel(l10n, link.relationship),
                    ),
                    if (link.relationshipNote != null)
                      LabelValue(
                        l10n.registerChildRelationshipNote,
                        link.relationshipNote!,
                      ),
                    LabelValue(
                      l10n.childPrimaryGuardian,
                      link.isPrimary ? l10n.valueYes : l10n.valueNo,
                    ),
                    LabelValue(
                      l10n.guardianPermissions,
                      guardianPermissionsSummary(l10n, link.permissions),
                    ),
                    LabelValue(
                      l10n.guardianValidity,
                      link.validUntil == null
                          ? l10n.guardianValidFrom(
                              date: readableDate(
                                link.validFrom,
                                l10n.localeName,
                              ),
                            )
                          : l10n.guardianValidBetween(
                              from: readableDate(
                                link.validFrom,
                                l10n.localeName,
                              ),
                              until: readableDate(
                                link.validUntil!,
                                l10n.localeName,
                              ),
                            ),
                    ),
                    if (verification != null)
                      LabelValue(
                        l10n.guardianVerification,
                        l10n.guardianVerifiedBy(
                          method: verificationMethodLabel(
                            l10n,
                            verification.method,
                          ),
                          name: verification.verifiedBy ?? l10n.profileEmpty,
                          date: ClinicTime.date(
                            verification.verifiedAt,
                            l10n.localeName,
                          ),
                        ),
                      ),
                    if (verification?.note != null)
                      LabelValue(l10n.guardianVerifyNote, verification!.note!),
                    if (link.rejectedReason != null)
                      LabelValue(
                        l10n.guardianRejectedReason,
                        link.rejectedReason!,
                      ),
                    if (revocation != null)
                      LabelValue(
                        l10n.guardianRevocation,
                        l10n.adminPatientByOn(
                          name: revocation.revokedBy ?? l10n.profileEmpty,
                          date: ClinicTime.date(
                            revocation.revokedAt,
                            l10n.localeName,
                          ),
                        ),
                      ),
                    if (revocation?.reason != null)
                      LabelValue(l10n.reasonLabel, revocation!.reason!),
                  ],
                ),
                if (link.status == api.GuardianLinkStatus.pending)
                  _VerifyForm(
                    link: link,
                    onVerified: _reload,
                    onReject: () => _reject(link),
                  ),
                if (link.status == api.GuardianLinkStatus.verified)
                  _PermissionsForm(
                    link: link,
                    onSaved: _reload,
                    onRevoke: () => _revoke(link),
                  ),
                ClinicSection(
                  title: l10n.guardianHistory,
                  children: <Widget>[
                    for (final event in link.history)
                      LabelValue(
                        ClinicTime.dateTime(event.occurredAt, l10n.localeName),
                        event.actorName == null
                            ? _historyLabel(l10n, event.action)
                            : l10n.guardianEventBy(
                                event: _historyLabel(l10n, event.action),
                                name: event.actorName!,
                              ),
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

/// The four permissions and the primary flag, shared by verification and later changes.
class _Flags {
  _Flags(api.GuardianPermissionsDto permissions, this.isPrimary)
    : canBook = permissions.canBook,
      canViewClinicalReports = permissions.canViewClinicalReports,
      canMessage = permissions.canMessage,
      canManageBilling = permissions.canManageBilling;

  bool isPrimary;
  bool canBook;
  bool canViewClinicalReports;
  bool canMessage;
  bool canManageBilling;
}

class _FlagSwitches extends StatelessWidget {
  const _FlagSwitches({required this.flags, required this.onChanged});

  final _Flags flags;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget flag(String label, bool value, ValueChanged<bool> set) =>
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: value,
          onChanged: (next) {
            set(next);
            onChanged();
          },
        );
    return Column(
      children: <Widget>[
        flag(
          l10n.childPrimaryGuardian,
          flags.isPrimary,
          (v) => flags.isPrimary = v,
        ),
        flag(l10n.guardianFlagBook, flags.canBook, (v) => flags.canBook = v),
        flag(
          l10n.guardianFlagReports,
          flags.canViewClinicalReports,
          (v) => flags.canViewClinicalReports = v,
        ),
        flag(
          l10n.guardianFlagMessage,
          flags.canMessage,
          (v) => flags.canMessage = v,
        ),
        flag(
          l10n.guardianFlagBilling,
          flags.canManageBilling,
          (v) => flags.canManageBilling = v,
        ),
      ],
    );
  }
}

class _VerifyForm extends ConsumerStatefulWidget {
  const _VerifyForm({
    required this.link,
    required this.onVerified,
    required this.onReject,
  });

  final api.GuardianLinkDetailDto link;
  final VoidCallback onVerified;
  final VoidCallback onReject;

  @override
  ConsumerState<_VerifyForm> createState() => _VerifyFormState();
}

class _VerifyFormState extends ConsumerState<_VerifyForm> {
  final TextEditingController _note = TextEditingController();
  late final _Flags _flags = _Flags(
    widget.link.permissions,
    widget.link.isPrimary,
  );
  api.GuardianVerificationMethod? _method;
  String? _validUntil;
  Map<String, String> _errors = const <String, String>{};
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final l10n = AppLocalizations.of(context);
    final note = _note.text.trim();
    final errors = <String, String>{
      if (_method == null) 'method': l10n.guardianVerifyMethodError,
      if (note.length < 5 || note.length > 500)
        'note': l10n.reasonLength(min: 5, max: 500),
    };
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      return;
    }
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.guardianVerifyTitle,
      message: l10n.guardianVerifyMessage(
        parent: widget.link.parent.fullName,
        patient: widget.link.patient.displayName,
      ),
      confirmLabel: l10n.guardianVerify,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminGuardianLinksVerify(
        id: widget.link.id,
        body: api.VerifyGuardianLinkDto(
          method: _method!,
          note: note,
          isPrimary: _flags.isPrimary,
          canBook: _flags.canBook,
          canViewClinicalReports: _flags.canViewClinicalReports,
          canMessage: _flags.canMessage,
          canManageBilling: _flags.canManageBilling,
          validUntil: _validUntil,
        ),
      ),
      done: l10n.guardianVerified,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (done != null) {
      widget.onVerified();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    return ClinicSection(
      title: l10n.guardianDecide,
      children: <Widget>[
        Text(l10n.guardianDecideIntro),
        formGap,
        FilterChoice<api.GuardianVerificationMethod>(
          label: l10n.guardianVerifyMethod,
          value: _method,
          allowAny: false,
          options: api.GuardianVerificationMethod.values,
          optionLabel: (value) => verificationMethodLabel(l10n, value),
          onChanged: (value) => setState(() => _method = value),
        ),
        if (_errors['method'] != null)
          Text(
            _errors['method']!,
            style: TextStyle(color: CimhansPalette.of(context).error),
          ),
        formGap,
        LabeledTextField(
          label: l10n.guardianVerifyNote,
          helperText: l10n.guardianVerifyNoteHelp,
          controller: _note,
          errorText: _errors['note'],
          maxLines: 3,
        ),
        formGap,
        _FlagSwitches(flags: _flags, onChanged: () => setState(() {})),
        DateField(
          label: l10n.guardianValidUntil,
          value: _validUntil,
          first: today,
          last: DateTime(today.year + 30),
          onChanged: (value) => setState(() => _validUntil = value),
        ),
        formGap,
        Wrap(
          spacing: CimhansSpacing.xs,
          runSpacing: CimhansSpacing.xs,
          children: <Widget>[
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: Text(l10n.guardianVerify),
            ),
            OutlinedButton(
              onPressed: _busy ? null : widget.onReject,
              child: Text(l10n.guardianReject),
            ),
          ],
        ),
      ],
    );
  }
}

class _PermissionsForm extends ConsumerStatefulWidget {
  const _PermissionsForm({
    required this.link,
    required this.onSaved,
    required this.onRevoke,
  });

  final api.GuardianLinkDetailDto link;
  final VoidCallback onSaved;
  final VoidCallback onRevoke;

  @override
  ConsumerState<_PermissionsForm> createState() => _PermissionsFormState();
}

class _PermissionsFormState extends ConsumerState<_PermissionsForm> {
  late final _Flags _flags = _Flags(
    widget.link.permissions,
    widget.link.isPrimary,
  );
  late String? _validUntil = widget.link.validUntil;
  bool _busy = false;

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminGuardianLinksUpdate(
        id: widget.link.id,
        ifMatch: '"${widget.link.version}"',
        body: api.UpdateGuardianLinkDto(
          isPrimary: _flags.isPrimary,
          canBook: _flags.canBook,
          canViewClinicalReports: _flags.canViewClinicalReports,
          canMessage: _flags.canMessage,
          canManageBilling: _flags.canManageBilling,
          validUntil: (value: _validUntil),
        ),
      ),
      done: l10n.changeSaved,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (done != null) {
      widget.onSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    return ClinicSection(
      title: l10n.guardianPermissions,
      children: <Widget>[
        Text(l10n.guardianPermissionsIntro),
        formGap,
        _FlagSwitches(flags: _flags, onChanged: () => setState(() {})),
        DateField(
          label: l10n.guardianValidUntil,
          value: _validUntil,
          first: today,
          last: DateTime(today.year + 30),
          onChanged: (value) => setState(() => _validUntil = value),
        ),
        if (_validUntil != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => setState(() => _validUntil = null),
              child: Text(l10n.guardianNoEndDate),
            ),
          ),
        formGap,
        Wrap(
          spacing: CimhansSpacing.xs,
          runSpacing: CimhansSpacing.xs,
          children: <Widget>[
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(l10n.actionSave),
            ),
            OutlinedButton(
              onPressed: _busy ? null : widget.onRevoke,
              child: Text(l10n.guardianRevoke),
            ),
          ],
        ),
      ],
    );
  }
}

/// Parent accounts.
class ParentAccountsPage extends StatefulWidget {
  const ParentAccountsPage({super.key});

  @override
  State<ParentAccountsPage> createState() => _ParentAccountsPageState();
}

class _ParentAccountsPageState extends State<ParentAccountsPage> {
  String _q = '';
  api.UserStatus? _status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navParents,
      children: <Widget>[
        SearchField(
          label: l10n.parentsSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        FilterChoice<api.UserStatus>(
          label: l10n.filterStatus,
          value: _status,
          options: api.UserStatus.values,
          optionLabel: (value) => accountStatusLabel(l10n, value),
          onChanged: (value) => setState(() => _status = value),
        ),
        formGap,
        PagedList<api.ParentSummaryDto>(
          key: ValueKey<String>('$_q|$_status'),
          emptyMessage: l10n.parentsEmpty,
          emptyIcon: Icons.family_restroom_outlined,
          load: (client, cursor) async {
            final page = await client.admin.adminParentsList(
              cursor: cursor,
              q: _q.isEmpty ? null : _q,
              status: _status,
            );
            return (items: page.items, next: page.nextCursor);
          },
          itemBuilder: (context, parent) => ListRow(
            title: parent.fullName,
            lines: <String>[
              parent.email,
              l10n.parentLinkCounts(
                verified: parent.links.verified,
                pending: parent.links.pending,
              ),
            ],
            status: StatusChip(
              label: accountStatusLabel(l10n, parent.status),
              tone: accountStatusTone(parent.status),
            ),
            onTap: () => context.go(AdminGuardiansPaths.parent(parent.userId)),
          ),
        ),
      ],
    );
  }
}

/// A parent account: contact details for the clinic, its children and its status.
class ParentAccountPage extends ConsumerStatefulWidget {
  const ParentAccountPage({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<ParentAccountPage> createState() => _ParentAccountPageState();
}

enum _AccountAction { suspend, reactivate, deactivate }

class _ParentAccountPageState extends ConsumerState<ParentAccountPage> {
  int _generation = 0;

  Future<void> _act(api.ParentAccountDto parent, _AccountAction action) async {
    final l10n = AppLocalizations.of(context);
    final admin = clinicApi(ref).admin;
    Future<api.ParentAccountDto> Function(api.CimhansApi client)? change;
    switch (action) {
      case _AccountAction.suspend:
        if (await showConfirmationDialog(
          context,
          title: l10n.accountSuspendTitle,
          message: l10n.parentSuspendMessage(name: parent.fullName),
          confirmLabel: l10n.accountSuspend,
          destructive: true,
        )) {
          change = (_) => admin.adminParentsSuspend(userId: parent.userId);
        }
      case _AccountAction.reactivate:
        if (await showConfirmationDialog(
          context,
          title: l10n.accountReactivateTitle,
          message: l10n.parentReactivateMessage(name: parent.fullName),
          confirmLabel: l10n.accountReactivate,
        )) {
          change = (_) => admin.adminParentsReactivate(userId: parent.userId);
        }
      case _AccountAction.deactivate:
        if (!mounted) {
          return;
        }
        final reason = await showReasonDialog(
          context,
          title: l10n.accountDeactivateTitle,
          message: l10n.parentDeactivateMessage(name: parent.fullName),
          confirmLabel: l10n.accountDeactivate,
          destructive: true,
        );
        if (reason != null) {
          change = (_) => admin.adminParentsDeactivate(
            userId: parent.userId,
            body: api.DeactivateAccountDto(reason: reason),
          );
        }
    }
    if (change == null || !mounted) {
      return;
    }
    final done = await runChange(context, ref, change, done: l10n.changeSaved);
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.parentAccountTitle,
      backLabel: l10n.navParents,
      backPath: AdminGuardiansPaths.parents,
      children: <Widget>[
        Loader<api.ParentAccountDto>(
          key: ValueKey<String>('${widget.userId}|$_generation'),
          notFoundPath: AdminGuardiansPaths.parents,
          load: (client) => client.admin.adminParentsGet(userId: widget.userId),
          builder: (context, parent, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ClinicSection(
                title: parent.fullName,
                trailing: StatusChip(
                  label: accountStatusLabel(l10n, parent.status),
                  tone: accountStatusTone(parent.status),
                ),
                children: <Widget>[
                  LabelValue(l10n.parentEmail, parent.email),
                  LabelValue(
                    l10n.parentEmailVerified,
                    parent.emailVerified ? l10n.valueYes : l10n.valueNo,
                  ),
                  if (parent.phoneE164 != null)
                    LabelValue(l10n.parentPhone, parent.phoneE164!),
                  LabelValue(
                    l10n.registerChildLanguage,
                    languageName(l10n, parent.preferredLanguage),
                  ),
                  LabelValue(
                    l10n.parentCreated,
                    ClinicTime.date(parent.createdAt, l10n.localeName),
                  ),
                  if (parent.deactivatedAt != null)
                    LabelValue(
                      l10n.parentDeactivated,
                      ClinicTime.date(parent.deactivatedAt!, l10n.localeName),
                    ),
                  if (parent.status != api.UserStatus.deactivated) ...<Widget>[
                    buttonGap,
                    Wrap(
                      spacing: CimhansSpacing.xs,
                      runSpacing: CimhansSpacing.xs,
                      children: <Widget>[
                        if (parent.status == api.UserStatus.suspended)
                          OutlinedButton(
                            onPressed: () =>
                                _act(parent, _AccountAction.reactivate),
                            child: Text(l10n.accountReactivate),
                          )
                        else
                          OutlinedButton(
                            onPressed: () =>
                                _act(parent, _AccountAction.suspend),
                            child: Text(l10n.accountSuspend),
                          ),
                        OutlinedButton(
                          onPressed: () =>
                              _act(parent, _AccountAction.deactivate),
                          child: Text(l10n.accountDeactivate),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              ClinicSection(
                title: l10n.parentChildren,
                children: <Widget>[
                  if (parent.guardianLinks.isEmpty) Text(l10n.parentNoChildren),
                  for (final link in parent.guardianLinks)
                    ListRow(
                      title: link.patient.displayName,
                      lines: <String>[
                        <String>[
                          relationshipLabel(l10n, link.relationship),
                          if (link.isPrimary) l10n.childPrimaryGuardian,
                        ].join(' · '),
                        guardianPermissionsSummary(l10n, link.permissions),
                      ],
                      status: guardianLinkStatusChip(l10n, link.status),
                      onTap: holds(ref, Permissions.guardiansVerify)
                          ? () => context.go(AdminGuardiansPaths.link(link.id))
                          : null,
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
