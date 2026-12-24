import 'dart:convert';

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/admin_employees.dart';
import 'package:cimhans_care/features/clinic/admin_guardians.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/clinic/download/text_download.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/features/dashboards/dashboard_data.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// The audit log viewer and export (M04-E, `audit.view`: super admin). Every search and every
// export is itself recorded in the audit log, so searches run only when asked for (no search
// while typing). The export needs a recent sign-in, is limited in size and contains no clinical
// content, tokens or IP addresses.

abstract final class AdminAuditPaths {
  static const String auditLog = '/admin/more/audit-log';
  static const String queues = '/admin/queues';
}

final RegExp _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);
final RegExp _action = RegExp(r'^[a-z_]+\.[a-z_]+$');

String _categoryLabel(AppLocalizations l10n, api.AuditCategory category) =>
    switch (category) {
      api.AuditCategory.staff => l10n.auditCategoryStaff,
      api.AuditCategory.accounts => l10n.auditCategoryAccounts,
      api.AuditCategory.access => l10n.auditCategoryAccess,
      api.AuditCategory.patients => l10n.auditCategoryPatients,
      api.AuditCategory.allocation => l10n.auditCategoryAllocation,
      api.AuditCategory.clinic => l10n.auditCategoryClinic,
      api.AuditCategory.audit => l10n.auditCategoryAudit,
    };

(String, StatusTone) _outcome(
  AppLocalizations l10n,
  api.AuditOutcome outcome,
) => switch (outcome) {
  api.AuditOutcome.success => (l10n.auditOutcomeSuccess, StatusTone.success),
  api.AuditOutcome.denied => (l10n.auditOutcomeDenied, StatusTone.warning),
  api.AuditOutcome.error => (l10n.auditOutcomeError, StatusTone.error),
};

String _accountTypeLabel(AppLocalizations l10n, api.AccountType type) =>
    switch (type) {
      api.AccountType.parent => l10n.roleParent,
      api.AccountType.therapist => l10n.roleTherapist,
      api.AccountType.admin => l10n.auditActorAdmin,
    };

/// The filters of a search, as sent to the API.
typedef _AuditFilters = ({
  String? actorUserId,
  String? patientId,
  String? action,
  api.AuditCategory? category,
  api.AuditOutcome? outcome,
  String? from,
  String? to,
});

/// Fetches the CSV export. Errors of a streamed response arrive as a stream too: they are read
/// and turned into the usual problem, so that a missing recent sign-in is recognised.
Future<String> _fetchExport(api.CimhansApi client, _AuditFilters f) async {
  try {
    return await client.admin.adminAuditLogsExport(
      actorUserId: f.actorUserId,
      patientId: f.patientId,
      action: f.action,
      category: f.category,
      outcome: f.outcome,
      from: f.from,
      to: f.to,
    );
  } on DioException catch (error) {
    final response = error.response;
    final data = response?.data;
    if (response == null || data is! ResponseBody) {
      rethrow;
    }
    Object? body;
    try {
      body = jsonDecode(await utf8.decoder.bind(data.stream).join());
    } on FormatException {
      body = null;
    }
    throw DioException(
      requestOptions: error.requestOptions,
      response: Response<Object?>(
        requestOptions: error.requestOptions,
        statusCode: response.statusCode,
        data: body,
      ),
      type: error.type,
      error: error.error,
    );
  }
}

class AuditLogPage extends ConsumerStatefulWidget {
  const AuditLogPage({super.key});

  @override
  ConsumerState<AuditLogPage> createState() => _AuditLogPageState();
}

class _AuditLogPageState extends ConsumerState<AuditLogPage> {
  final TextEditingController _actor = TextEditingController();
  final TextEditingController _patient = TextEditingController();
  final TextEditingController _actionText = TextEditingController();
  api.AuditCategory? _category;
  api.AuditOutcome? _outcomeFilter;
  String? _from;
  String? _to;
  String? _error;

  /// The filters of the search on screen; null before the first search.
  _AuditFilters? _search;
  int _generation = 0;
  bool _exporting = false;

  @override
  void dispose() {
    _actor.dispose();
    _patient.dispose();
    _actionText.dispose();
    super.dispose();
  }

  _AuditFilters? _filters() {
    final l10n = AppLocalizations.of(context);
    String? text(TextEditingController controller) {
      final value = controller.text.trim();
      return value.isEmpty ? null : value;
    }

    final actor = text(_actor);
    final patient = text(_patient);
    final action = text(_actionText);
    if ((actor != null && !_uuid.hasMatch(actor)) ||
        (patient != null && !_uuid.hasMatch(patient)) ||
        (action != null && !_action.hasMatch(action)) ||
        (_from != null && _to != null && _from!.compareTo(_to!) > 0)) {
      setState(() => _error = l10n.auditFilterError);
      return null;
    }
    setState(() => _error = null);
    return (
      actorUserId: actor,
      patientId: patient,
      action: action,
      category: _category,
      outcome: _outcomeFilter,
      from: _from,
      to: _to,
    );
  }

  void _runSearch() {
    final filters = _filters();
    if (filters != null) {
      setState(() {
        _search = filters;
        _generation++;
      });
    }
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context);
    final filters = _filters();
    if (filters == null) {
      return;
    }
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.auditExportTitle,
      message: l10n.auditExportMessage,
      confirmLabel: l10n.auditExport,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() => _exporting = true);
    final csv = await runChange(
      context,
      ref,
      (client) => _fetchExport(client, filters),
    );
    if (!mounted) {
      return;
    }
    setState(() => _exporting = false);
    if (csv != null) {
      final now = ClinicTime.wallClock(clinicNow(context));
      String two(int value) => value.toString().padLeft(2, '0');
      final name =
          'cimhans-audit-${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}.csv';
      downloadText(name, csv, mimeType: 'text/csv;charset=utf-8');
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(l10n.auditExported)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    final search = _search;
    return ClinicPage(
      title: l10n.navAuditLog,
      children: <Widget>[
        Text(l10n.auditIntro),
        formGap,
        ClinicSection(
          title: l10n.auditFilters,
          children: <Widget>[
            if (_error != null) ...<Widget>[
              NoticeBanner(
                message: _error!,
                tone: StatusTone.error,
                liveRegion: true,
              ),
              formGap,
            ],
            FilterChoice<api.AuditCategory>(
              label: l10n.auditCategory,
              value: _category,
              options: api.AuditCategory.values,
              optionLabel: (value) => _categoryLabel(l10n, value),
              onChanged: (value) => setState(() => _category = value),
            ),
            formGap,
            FilterChoice<api.AuditOutcome>(
              label: l10n.auditOutcome,
              value: _outcomeFilter,
              options: api.AuditOutcome.values,
              optionLabel: (value) => _outcome(l10n, value).$1,
              onChanged: (value) => setState(() => _outcomeFilter = value),
            ),
            formGap,
            LabeledTextField(
              label: l10n.auditAction,
              helperText: l10n.auditActionHelp,
              controller: _actionText,
            ),
            formGap,
            LabeledTextField(
              label: l10n.auditActor,
              helperText: l10n.auditActorHelp,
              controller: _actor,
            ),
            formGap,
            LabeledTextField(
              label: l10n.auditPatient,
              helperText: l10n.auditPatientHelp,
              controller: _patient,
            ),
            formGap,
            DateField(
              label: l10n.auditFrom,
              value: _from,
              first: DateTime(2024),
              last: today,
              onChanged: (value) => setState(() => _from = value),
            ),
            formGap,
            DateField(
              label: l10n.auditTo,
              value: _to,
              first: DateTime(2024),
              last: today,
              onChanged: (value) => setState(() => _to = value),
            ),
            formGap,
            Wrap(
              spacing: CimhansSpacing.xs,
              runSpacing: CimhansSpacing.xs,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: _runSearch,
                  icon: const Icon(Icons.search),
                  label: Text(l10n.auditSearch),
                ),
                if (canDownloadText)
                  OutlinedButton.icon(
                    onPressed: _exporting ? null : _export,
                    icon: const Icon(Icons.download_outlined),
                    label: Text(l10n.auditExport),
                  ),
              ],
            ),
            if (!canDownloadText)
              Padding(
                padding: const EdgeInsets.only(top: CimhansSpacing.xs),
                child: Text(l10n.auditExportWebOnly),
              ),
          ],
        ),
        if (search == null)
          Text(l10n.auditNotSearched)
        else
          PagedList<api.AuditLogEntryDto>(
            key: ValueKey<int>(_generation),
            emptyMessage: l10n.auditEmpty,
            emptyIcon: Icons.history,
            load: (client, cursor) async {
              final page = await client.admin.adminAuditLogsSearch(
                cursor: cursor,
                actorUserId: search.actorUserId,
                patientId: search.patientId,
                action: search.action,
                category: search.category,
                outcome: search.outcome,
                from: search.from,
                to: search.to,
              );
              return (items: page.items, next: page.nextCursor);
            },
            itemBuilder: (context, entry) => _AuditEntry(entry: entry),
          ),
      ],
    );
  }
}

class _AuditEntry extends StatelessWidget {
  const _AuditEntry({required this.entry});

  final api.AuditLogEntryDto entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (label, tone) = _outcome(l10n, entry.outcome);
    final actor = entry.actor;
    return ClinicSection(
      title: entry.action,
      trailing: StatusChip(label: label, tone: tone),
      children: <Widget>[
        LabelValue(
          l10n.auditWhen,
          ClinicTime.dateTime(entry.occurredAt, l10n.localeName),
        ),
        // Actions of later milestones may have no category yet.
        if (entry.category case final category?)
          LabelValue(l10n.auditCategory, _categoryLabel(l10n, category)),
        LabelValue(
          l10n.auditActor,
          actor == null
              ? l10n.auditSystem
              : l10n.auditActorValue(
                  type: _accountTypeLabel(l10n, actor.accountType),
                  name: actor.name ?? actor.userId,
                ),
        ),
        if (entry.entityType != null)
          LabelValue(
            l10n.auditEntity,
            '${entry.entityType}${entry.entityId == null ? '' : ' ${entry.entityId}'}',
          ),
        if (entry.patientId != null)
          LabelValue(l10n.auditPatient, entry.patientId!),
        if (entry.requestId != null)
          LabelValue(l10n.auditRequest, entry.requestId!),
        if (entry.ipAddress != null) LabelValue(l10n.auditIp, entry.ipAddress!),
        if (entry.details.isNotEmpty)
          LabelValue(
            l10n.auditDetails,
            entry.details
                .map((detail) => '${detail.key}=${detail.value}')
                .join('; '),
          ),
      ],
    );
  }
}

/// The admin's work queues: the M04 ones open their screen, later ones say when they come.
class AdminQueuesPage extends ConsumerWidget {
  const AdminQueuesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    recheckSessionOnFailure(ref, adminDashboardProvider);
    final dashboard = ref.watch(adminDashboardProvider);
    final counts = <api.AdminQueueKind, int>{
      for (final queue
          in dashboard.value?.queues ?? const <api.AdminQueueDto>[])
        queue.kind: queue.count,
    };
    final entries = <({String title, String? path, int? count, String? later})>[
      if (holds(ref, Permissions.guardiansVerify))
        (
          title: l10n.queueGuardianVerifications,
          path: AdminGuardiansPaths.queue,
          count: counts[api.AdminQueueKind.guardianVerifications],
          later: null,
        ),
      if (holds(ref, Permissions.employeesManage))
        (
          title: l10n.profileChangesTitle,
          path: AdminEmployeesPaths.profileChanges,
          count: null,
          later: null,
        ),
      if (counts.containsKey(api.AdminQueueKind.invitations))
        (
          title: l10n.queueInvitations,
          path: holds(ref, Permissions.employeesManage)
              ? AdminEmployeesPaths.list
              : null,
          count: counts[api.AdminQueueKind.invitations],
          later: null,
        ),
      if (counts.containsKey(api.AdminQueueKind.bookingRequests))
        (
          title: l10n.queueBookingRequests,
          path: null,
          count: counts[api.AdminQueueKind.bookingRequests],
          later: l10n.queueLaterAppointments,
        ),
      if (counts.containsKey(api.AdminQueueKind.escalations))
        (
          title: l10n.queueEscalations,
          path: null,
          count: counts[api.AdminQueueKind.escalations],
          later: l10n.queueLaterMessages,
        ),
      if (counts.containsKey(api.AdminQueueKind.privacyRequests))
        (
          title: l10n.queuePrivacyRequests,
          path: null,
          count: counts[api.AdminQueueKind.privacyRequests],
          later: l10n.queueLaterPrivacy,
        ),
    ];
    return ClinicPage(
      title: l10n.navQueues,
      children: <Widget>[
        if (dashboard.hasError && !dashboard.hasValue)
          NoticeBanner(
            message: l10n.queueCountsUnavailable,
            tone: StatusTone.warning,
          ),
        if (entries.isEmpty)
          EmptyState(message: l10n.queuesNone, icon: Icons.inbox_outlined)
        else
          for (final entry in entries)
            ListRow(
              title: entry.title,
              lines: <String>[
                if (entry.count != null) l10n.queueWaiting(count: entry.count!),
                ?entry.later,
              ],
              onTap: entry.path == null ? null : () => context.go(entry.path!),
            ),
      ],
    );
  }
}
