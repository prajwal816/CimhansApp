import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/features/support/support_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// The service catalogue and the clinic settings (M04-D). Fees, durations, opening hours and
// holidays come from CIMHANS (decision D5): nothing here invents them, an empty value stays
// "not published", and a service can be booked by parents only when the API agrees it is ready.

abstract final class AdminClinicPaths {
  static const String services = '/admin/more/services';
  static const String newService = '/admin/more/services/new';
  static String service(String id) => '/admin/more/services/$id';
  static const String settings = '/admin/more/settings';
  static const String clinic = '/admin/more/settings/clinic';
  static const String roles = '/admin/more/settings/roles';
}

/// Rupees as typed (1500 or 1500.50) in integer paise; null when empty or not a valid amount.
int? paiseFromRupees(String text) {
  final value = text.trim();
  if (value.isEmpty) {
    return null;
  }
  final match = RegExp(r'^(\d{1,7})(?:\.(\d{1,2}))?$').firstMatch(value);
  if (match == null) {
    return -1;
  }
  final rupees = int.parse(match.group(1)!);
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  return rupees * 100 + int.parse(fraction);
}

String rupeesText(int? paise) {
  if (paise == null) {
    return '';
  }
  final rest = paise % 100;
  return rest == 0
      ? '${paise ~/ 100}'
      : '${paise ~/ 100}.${rest.toString().padLeft(2, '0')}';
}

/// The service catalogue.
class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  String _q = '';
  api.ServiceDivision? _division;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicPage(
      title: l10n.navServices,
      actions: <Widget>[
        FilledButton.icon(
          onPressed: () => context.go(AdminClinicPaths.newService),
          icon: const Icon(Icons.add),
          label: Text(l10n.serviceAdd),
        ),
      ],
      children: <Widget>[
        NoticeBanner(message: l10n.servicesD5Notice, tone: StatusTone.info),
        formGap,
        SearchField(
          label: l10n.servicesSearch,
          onSearch: (value) => setState(() => _q = value),
        ),
        formGap,
        FilterChoice<api.ServiceDivision>(
          label: l10n.serviceDivision,
          value: _division,
          options: api.ServiceDivision.values,
          optionLabel: (value) => divisionLabel(l10n, value),
          onChanged: (value) => setState(() => _division = value),
        ),
        formGap,
        Loader<api.AdminServiceListDto>(
          key: ValueKey<String>('$_q|$_division'),
          load: (client) => client.admin.adminServicesList(
            q: _q.isEmpty ? null : _q,
            division: _division,
          ),
          builder: (context, services, reload) => services.items.isEmpty
              ? EmptyState(
                  message: l10n.servicesEmpty,
                  icon: Icons.list_alt_outlined,
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final service in services.items)
                      ListRow(
                        title: service.name,
                        lines: <String>[
                          <String>[
                            service.code,
                            divisionLabel(l10n, service.division),
                          ].join(' · '),
                          <String>[
                            service.defaultDurationMinutes == null
                                ? l10n.serviceNoDuration
                                : l10n.serviceMinutes(
                                    minutes: service.defaultDurationMinutes!,
                                  ),
                            feeLabel(l10n, service.feePaise),
                          ].join(' · '),
                          l10n.serviceUse(
                            offeredBy: service.offeredBy,
                            assignments: service.activeAssignments,
                          ),
                        ],
                        status: Wrap(
                          spacing: CimhansSpacing.xs,
                          runSpacing: CimhansSpacing.xxs,
                          children: <Widget>[
                            StatusChip(
                              label: service.isActive
                                  ? l10n.serviceActive
                                  : l10n.serviceInactive,
                              tone: service.isActive
                                  ? StatusTone.success
                                  : StatusTone.neutral,
                            ),
                            StatusChip(
                              label: service.bookableByParent
                                  ? l10n.serviceBookable
                                  : l10n.serviceNotBookable,
                              tone: service.bookableByParent
                                  ? StatusTone.info
                                  : StatusTone.neutral,
                            ),
                          ],
                        ),
                        onTap: () =>
                            context.go(AdminClinicPaths.service(service.id)),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// A new service, or changes to an existing one (code and clinical kind stay fixed).
class ServiceFormPage extends ConsumerStatefulWidget {
  const ServiceFormPage({super.key, this.serviceId});

  final String? serviceId;

  @override
  ConsumerState<ServiceFormPage> createState() => _ServiceFormPageState();
}

class _ServiceFormPageState extends ConsumerState<ServiceFormPage> {
  // A saved change reads the service again, so that the form holds its new version.
  int _generation = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = widget.serviceId;
    return ClinicPage(
      title: id == null ? l10n.serviceAdd : l10n.serviceEdit,
      backLabel: l10n.navServices,
      backPath: AdminClinicPaths.services,
      maxWidth: 640,
      children: <Widget>[
        if (id == null)
          const _ServiceForm()
        else
          Loader<api.AdminServiceDto>(
            key: ValueKey<String>('$id|$_generation'),
            notFoundPath: AdminClinicPaths.services,
            load: (client) => client.admin.adminServicesGet(id: id),
            builder: (context, service, reload) => _ServiceForm(
              service: service,
              onSaved: () => setState(() => _generation++),
            ),
          ),
      ],
    );
  }
}

class _ServiceForm extends ConsumerStatefulWidget {
  const _ServiceForm({this.service, this.onSaved});

  final api.AdminServiceDto? service;

  /// After a change to an existing service (a new one opens its own page instead).
  final VoidCallback? onSaved;

  @override
  ConsumerState<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends ConsumerState<_ServiceForm> {
  late final api.AdminServiceDto? _s = widget.service;
  late final TextEditingController _code = TextEditingController(
    text: _s?.code ?? '',
  );
  late final TextEditingController _name = TextEditingController(
    text: _s?.name ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: _s?.description ?? '',
  );
  late final TextEditingController _duration = TextEditingController(
    text: _s?.defaultDurationMinutes?.toString() ?? '',
  );
  late final TextEditingController _fee = TextEditingController(
    text: rupeesText(_s?.feePaise),
  );
  late final TextEditingController _sortOrder = TextEditingController(
    text: (_s?.sortOrder ?? 0).toString(),
  );
  late api.ServiceDivision _division =
      _s?.division ?? api.ServiceDivision.childDevelopmentCentre;
  late bool _isClinical = _s?.isClinical ?? true;
  late bool _isActive = _s?.isActive ?? false;
  late bool _bookable = _s?.bookableByParent ?? false;
  late bool _prospective = _s?.bookableForProspective ?? false;
  late final Set<api.ConsultationMode> _modes =
      _s?.consultationModes.toSet() ??
      <api.ConsultationMode>{api.ConsultationMode.inPerson};
  String? _failure;
  bool _busy = false;

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _code,
      _name,
      _description,
      _duration,
      _fee,
      _sortOrder,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final durationText = _duration.text.trim();
    final duration = durationText.isEmpty ? null : int.tryParse(durationText);
    final fee = paiseFromRupees(_fee.text);
    final sortOrder = int.tryParse(_sortOrder.text.trim());
    final description = _description.text.trim();
    final problems = <String>[
      if (_s == null &&
          !RegExp(r'^[a-z0-9_]{2,60}$').hasMatch(_code.text.trim()))
        l10n.serviceCodeError,
      if (_name.text.trim().length < 2 || _name.text.trim().length > 120)
        l10n.serviceNameError,
      if (durationText.isNotEmpty &&
          (duration == null || duration < 5 || duration > 480))
        l10n.serviceDurationError,
      if (fee != null && (fee < 0 || fee > 100000000)) l10n.serviceFeeError,
      if (sortOrder == null || sortOrder < 0 || sortOrder > 10000)
        l10n.serviceSortError,
      if (_modes.isEmpty) l10n.serviceModesError,
    ];
    if (problems.isNotEmpty) {
      setState(() => _failure = problems.join(' '));
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final admin = clinicApi(ref).admin;
      final saved = await callApi(
        () => _s == null
            ? admin.adminServicesCreate(
                body: api.CreateServiceDto(
                  code: _code.text.trim(),
                  division: _division,
                  name: _name.text.trim(),
                  description: description.isEmpty ? null : description,
                  isClinical: _isClinical,
                  consultationModes: _modes.toList(),
                  defaultDurationMinutes: duration,
                  feePaise: fee,
                  isActive: _isActive,
                  sortOrder: sortOrder!,
                  bookableByParent: _bookable,
                  bookableForProspective: _prospective,
                ),
              )
            : admin.adminServicesUpdate(
                id: _s.id,
                ifMatch: '"${_s.version}"',
                body: api.UpdateServiceDto(
                  division: _division,
                  name: _name.text.trim(),
                  description: (
                    value: description.isEmpty ? null : description,
                  ),
                  consultationModes: _modes.toList(),
                  defaultDurationMinutes: (value: duration),
                  feePaise: (value: fee),
                  isActive: _isActive,
                  sortOrder: sortOrder,
                  bookableByParent: _bookable,
                  bookableForProspective: _prospective,
                ),
              ),
      );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(l10n.changeSaved)));
        if (_s == null) {
          context.go(AdminClinicPaths.service(saved.id));
        } else {
          // Already on this service's page: going there again would keep this form, busy
          // and with the old version.
          widget.onSaved?.call();
        }
      }
    } on ApiProblem catch (problem) {
      await recheckSession(ref, problem);
      if (mounted) {
        setState(() {
          _busy = false;
          _failure = problem.code == 'already_exists'
              ? l10n.serviceExists
              : clinicProblemMessage(l10n, problem);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final service = _s;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        NoticeBanner(message: l10n.servicesD5Notice, tone: StatusTone.info),
        formGap,
        if (service != null) ...<Widget>[
          LabelValue(
            l10n.serviceReady,
            service.readyForParentBooking
                ? l10n.valueYes
                : l10n.serviceNotReady,
          ),
          LabelValue(
            l10n.serviceUseLabel,
            l10n.serviceUse(
              offeredBy: service.offeredBy,
              assignments: service.activeAssignments,
            ),
          ),
          formGap,
        ],
        if (_failure != null) ...<Widget>[
          NoticeBanner(
            message: _failure!,
            tone: StatusTone.error,
            liveRegion: true,
          ),
          formGap,
        ],
        if (service == null)
          LabeledTextField(
            label: l10n.serviceCode,
            helperText: l10n.serviceCodeHelp,
            controller: _code,
          )
        else
          LabelValue(l10n.serviceCode, service.code),
        formGap,
        LabeledTextField(label: l10n.serviceName, controller: _name),
        formGap,
        FilterChoice<api.ServiceDivision>(
          label: l10n.serviceDivision,
          value: _division,
          allowAny: false,
          options: api.ServiceDivision.values,
          optionLabel: (value) => divisionLabel(l10n, value),
          onChanged: (value) => setState(() => _division = value ?? _division),
        ),
        formGap,
        LabeledTextField(
          label: l10n.serviceDescription,
          controller: _description,
          maxLines: 4,
        ),
        formGap,
        if (service == null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.serviceClinical),
            subtitle: Text(l10n.serviceClinicalHelp),
            value: _isClinical,
            onChanged: (value) => setState(() => _isClinical = value),
          )
        else
          LabelValue(
            l10n.serviceClinical,
            service.isClinical ? l10n.valueYes : l10n.valueNo,
          ),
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
        formGap,
        LabeledTextField(
          label: l10n.serviceDuration,
          helperText: l10n.serviceDurationHelp,
          controller: _duration,
          keyboardType: TextInputType.number,
        ),
        formGap,
        LabeledTextField(
          label: l10n.serviceFee,
          helperText: l10n.serviceFeeHelp,
          controller: _fee,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        formGap,
        LabeledTextField(
          label: l10n.serviceSortOrder,
          controller: _sortOrder,
          keyboardType: TextInputType.number,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.serviceActiveSwitch),
          value: _isActive,
          onChanged: (value) => setState(() => _isActive = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.serviceBookableSwitch),
          subtitle: Text(l10n.serviceBookableHelp),
          value: _bookable,
          onChanged: (value) => setState(() {
            _bookable = value;
            if (!value) {
              _prospective = false;
            }
          }),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.serviceProspectiveSwitch),
          value: _prospective,
          onChanged: _bookable
              ? (value) => setState(() => _prospective = value)
              : null,
        ),
        formGap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(l10n.actionSave),
          ),
        ),
      ],
    );
  }
}

/// Settings → Clinic: details, branches, opening hours and holidays.
class ClinicSettingsPage extends ConsumerStatefulWidget {
  const ClinicSettingsPage({super.key});

  @override
  ConsumerState<ClinicSettingsPage> createState() => _ClinicSettingsPageState();
}

class _ClinicSettingsPageState extends ConsumerState<ClinicSettingsPage> {
  int _generation = 0;

  void _reload() => setState(() => _generation++);

  Future<void> _editDetails(api.ClinicSettingsDto settings) async {
    final body = await showDialog<api.UpdateClinicSettingsDto>(
      context: context,
      builder: (_) => _ClinicDetailsDialog(settings: settings),
    );
    if (body != null && mounted) {
      final done = await runChange(
        context,
        ref,
        (client) => client.admin.adminClinicSettingsUpdate(body: body),
        done: AppLocalizations.of(context).changeSaved,
      );
      if (done != null && mounted) {
        _reload();
      }
    }
  }

  Future<void> _editBranch(api.AdminBranchDto branch) async {
    final body = await showDialog<api.UpdateBranchDto>(
      context: context,
      builder: (_) => _BranchDialog(branch: branch),
    );
    if (body != null && mounted) {
      final done = await runChange(
        context,
        ref,
        (client) => client.admin.adminBranchesUpdate(
          id: branch.id,
          ifMatch: '"${branch.version}"',
          body: body,
        ),
        done: AppLocalizations.of(context).changeSaved,
      );
      if (done != null && mounted) {
        _reload();
      }
    }
  }

  Future<void> _editHours(api.AdminBranchDto branch) async {
    final hours = await showDialog<List<api.BranchHoursEntryDto>>(
      context: context,
      builder: (_) => _HoursDialog(branch: branch),
    );
    if (hours != null && mounted) {
      final done = await runChange(
        context,
        ref,
        (client) => client.admin.adminBranchesSetHours(
          id: branch.id,
          body: api.SetBranchHoursDto(hours: hours),
        ),
        done: AppLocalizations.of(context).changeSaved,
      );
      if (done != null && mounted) {
        _reload();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (!holds(ref, Permissions.settingsManage)) {
      return ClinicPage(
        title: l10n.clinicSettingsTitle,
        backLabel: l10n.navSettings,
        backPath: AdminClinicPaths.settings,
        children: <Widget>[
          NoticeBanner(
            message: l10n.clinicSettingsNotInRole,
            tone: StatusTone.info,
          ),
        ],
      );
    }
    return ClinicPage(
      title: l10n.clinicSettingsTitle,
      backLabel: l10n.navSettings,
      backPath: AdminClinicPaths.settings,
      children: <Widget>[
        Loader<api.ClinicSettingsDto>(
          key: ValueKey<int>(_generation),
          load: (client) => client.admin.adminClinicSettingsGet(),
          builder: (context, settings, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (!settings.detailsConfirmed ||
                  !settings.supportDetailsConfirmed) ...<Widget>[
                NoticeBanner(
                  title: l10n.clinicNotConfirmedTitle,
                  message: l10n.clinicNotConfirmed,
                  tone: StatusTone.warning,
                ),
                formGap,
              ],
              ClinicSection(
                title: l10n.clinicDetails,
                trailing: TextButton(
                  onPressed: () => _editDetails(settings),
                  child: Text(l10n.adminPatientEdit),
                ),
                children: <Widget>[
                  LabelValue(
                    l10n.profileName,
                    settings.name ?? l10n.profileEmpty,
                  ),
                  LabelValue(
                    l10n.clinicWebsite,
                    settings.website ?? l10n.profileEmpty,
                  ),
                  LabelValue(
                    l10n.employeeConsultationModes,
                    settings.consultationModes
                        .map((mode) => consultationModeLabel(l10n, mode))
                        .join(', '),
                  ),
                  LabelValue(
                    l10n.directoryLanguage,
                    settings.languages
                        .map((value) => languageName(l10n, value))
                        .join(', '),
                  ),
                ],
              ),
              for (final branch in settings.branches)
                ClinicSection(
                  title: branch.name,
                  trailing: StatusChip(
                    label: branch.isActive
                        ? l10n.serviceActive
                        : l10n.serviceInactive,
                    tone: branch.isActive
                        ? StatusTone.success
                        : StatusTone.neutral,
                  ),
                  children: <Widget>[
                    LabelValue(
                      l10n.clinicAddress,
                      <String?>[
                            branch.addressLine1,
                            branch.addressLine2,
                            branch.city,
                            branch.state,
                            branch.postalCode,
                          ]
                          .whereType<String>()
                          .join(', ')
                          .ifEmpty(l10n.profileEmpty),
                    ),
                    LabelValue(
                      l10n.parentPhone,
                      branch.phoneE164 ?? l10n.profileEmpty,
                    ),
                    LabelValue(
                      l10n.parentEmail,
                      branch.email ?? l10n.profileEmpty,
                    ),
                    LabelValue(
                      l10n.clinicHours,
                      branch.hours.isEmpty
                          ? l10n.clinicHoursNotSet
                          : <String>[
                              for (final entry in branch.hours)
                                l10n.clinicHoursEntry(
                                  day: ClinicTime.weekdayName(
                                    entry.weekday,
                                    l10n.localeName,
                                  ),
                                  opens: ClinicTime.clockTime(
                                    entry.opensAt,
                                    l10n.localeName,
                                  ),
                                  closes: ClinicTime.clockTime(
                                    entry.closesAt,
                                    l10n.localeName,
                                  ),
                                ),
                            ].join('; '),
                    ),
                    buttonGap,
                    Wrap(
                      spacing: CimhansSpacing.xs,
                      runSpacing: CimhansSpacing.xs,
                      children: <Widget>[
                        OutlinedButton(
                          onPressed: () => _editBranch(branch),
                          child: Text(l10n.clinicEditBranch),
                        ),
                        OutlinedButton(
                          onPressed: () => _editHours(branch),
                          child: Text(l10n.clinicEditHours),
                        ),
                      ],
                    ),
                  ],
                ),
              _Holidays(branches: settings.branches),
            ],
          ),
        ),
      ],
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _ClinicDetailsDialog extends StatefulWidget {
  const _ClinicDetailsDialog({required this.settings});

  final api.ClinicSettingsDto settings;

  @override
  State<_ClinicDetailsDialog> createState() => _ClinicDetailsDialogState();
}

class _ClinicDetailsDialogState extends State<_ClinicDetailsDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.settings.name ?? '',
  );
  late final TextEditingController _website = TextEditingController(
    text: widget.settings.website ?? '',
  );
  late final Set<api.ConsultationMode> _modes = widget
      .settings
      .consultationModes
      .toSet();
  late final Set<api.Language> _languages = widget.settings.languages.toSet();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _website.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    final website = _website.text.trim();
    if (name.length < 2 ||
        (website.isNotEmpty && !website.startsWith('https://')) ||
        _modes.isEmpty ||
        _languages.isEmpty) {
      setState(() => _error = l10n.clinicDetailsError);
      return;
    }
    Navigator.of(context).pop(
      api.UpdateClinicSettingsDto(
        name: name,
        website: (value: website.isEmpty ? null : website),
        consultationModes: _modes.toList(),
        languages: _languages.toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.clinicDetails),
      content: SizedBox(
        width: 480,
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
                label: l10n.clinicWebsite,
                helperText: l10n.clinicWebsiteHelp,
                controller: _website,
                keyboardType: TextInputType.url,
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
                      onSelected: (value) => setState(
                        () => value
                            ? _languages.add(language)
                            : _languages.remove(language),
                      ),
                    ),
                ],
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
        FilledButton(onPressed: _submit, child: Text(l10n.actionSave)),
      ],
    );
  }
}

class _BranchDialog extends StatefulWidget {
  const _BranchDialog({required this.branch});

  final api.AdminBranchDto branch;

  @override
  State<_BranchDialog> createState() => _BranchDialogState();
}

class _BranchDialogState extends State<_BranchDialog> {
  late final api.AdminBranchDto _b = widget.branch;
  late final Map<String, TextEditingController> _fields =
      <String, TextEditingController>{
        'name': TextEditingController(text: _b.name),
        'addressLine1': TextEditingController(text: _b.addressLine1 ?? ''),
        'addressLine2': TextEditingController(text: _b.addressLine2 ?? ''),
        'city': TextEditingController(text: _b.city ?? ''),
        'state': TextEditingController(text: _b.state ?? ''),
        'postalCode': TextEditingController(text: _b.postalCode ?? ''),
        'phoneE164': TextEditingController(text: _b.phoneE164 ?? ''),
        'email': TextEditingController(text: _b.email ?? ''),
      };
  late bool _isActive = _b.isActive;
  String? _error;

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  ({String? value}) _optional(String key) {
    final text = _fields[key]!.text.trim();
    return (value: text.isEmpty ? null : text);
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final name = _fields['name']!.text.trim();
    final phone = _fields['phoneE164']!.text.trim();
    if (name.length < 2 || (phone.isNotEmpty && !isE164PhoneNumber(phone))) {
      setState(() => _error = l10n.clinicBranchError);
      return;
    }
    Navigator.of(context).pop(
      api.UpdateBranchDto(
        name: name,
        addressLine1: _optional('addressLine1'),
        addressLine2: _optional('addressLine2'),
        city: _optional('city'),
        state: _optional('state'),
        postalCode: _optional('postalCode'),
        phoneE164: _optional('phoneE164'),
        email: _optional('email'),
        isActive: _isActive,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = <String, String>{
      'name': l10n.profileName,
      'addressLine1': l10n.clinicAddressLine1,
      'addressLine2': l10n.clinicAddressLine2,
      'city': l10n.clinicCity,
      'state': l10n.clinicState,
      'postalCode': l10n.clinicPostalCode,
      'phoneE164': l10n.clinicBranchPhone,
      'email': l10n.clinicBranchEmail,
    };
    return AlertDialog(
      title: Text(l10n.clinicEditBranch),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.clinicBranchIntro),
              formGap,
              if (_error != null) ...<Widget>[
                NoticeBanner(
                  message: _error!,
                  tone: StatusTone.error,
                  liveRegion: true,
                ),
                formGap,
              ],
              for (final entry in labels.entries) ...<Widget>[
                LabeledTextField(
                  label: entry.value,
                  controller: _fields[entry.key],
                ),
                formGap,
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.clinicBranchActive),
                value: _isActive,
                onChanged: (value) => setState(() => _isActive = value),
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
        FilledButton(onPressed: _submit, child: Text(l10n.actionSave)),
      ],
    );
  }
}

/// Opening hours: each weekday open (from–until) or closed.
class _HoursDialog extends StatefulWidget {
  const _HoursDialog({required this.branch});

  final api.AdminBranchDto branch;

  @override
  State<_HoursDialog> createState() => _HoursDialogState();
}

class _HoursDialogState extends State<_HoursDialog> {
  late final Map<int, (TextEditingController, TextEditingController)> _days =
      <int, (TextEditingController, TextEditingController)>{
        for (var weekday = 1; weekday <= 7; weekday++)
          weekday: (
            TextEditingController(text: _entry(weekday)?.opensAt ?? ''),
            TextEditingController(text: _entry(weekday)?.closesAt ?? ''),
          ),
      };
  late final Set<int> _open = <int>{
    for (final entry in widget.branch.hours) entry.weekday,
  };
  String? _error;

  api.OpeningHoursDto? _entry(int weekday) => widget.branch.hours
      .where((entry) => entry.weekday == weekday)
      .firstOrNull;

  @override
  void dispose() {
    for (final (opens, closes) in _days.values) {
      opens.dispose();
      closes.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final time = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    final hours = <api.BranchHoursEntryDto>[];
    for (final weekday in _open.toList()..sort()) {
      final (opens, closes) = _days[weekday]!;
      final from = opens.text.trim();
      final until = closes.text.trim();
      if (!time.hasMatch(from) ||
          !time.hasMatch(until) ||
          from.compareTo(until) >= 0) {
        setState(() => _error = l10n.clinicHoursError);
        return;
      }
      hours.add(
        api.BranchHoursEntryDto(
          weekday: weekday,
          opensAt: from,
          closesAt: until,
        ),
      );
    }
    Navigator.of(context).pop(hours);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.clinicEditHours),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.clinicHoursIntro),
              formGap,
              if (_error != null) ...<Widget>[
                NoticeBanner(
                  message: _error!,
                  tone: StatusTone.error,
                  liveRegion: true,
                ),
                formGap,
              ],
              for (var weekday = 1; weekday <= 7; weekday++) ...<Widget>[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ClinicTime.weekdayName(weekday, l10n.localeName)),
                  subtitle: Text(
                    _open.contains(weekday)
                        ? l10n.clinicOpen
                        : l10n.clinicClosed,
                  ),
                  value: _open.contains(weekday),
                  onChanged: (value) => setState(
                    () => value ? _open.add(weekday) : _open.remove(weekday),
                  ),
                ),
                if (_open.contains(weekday))
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: LabeledTextField(
                          label: l10n.clinicOpensAt,
                          controller: _days[weekday]!.$1,
                          keyboardType: TextInputType.datetime,
                        ),
                      ),
                      const SizedBox(width: CimhansSpacing.sm),
                      Expanded(
                        child: LabeledTextField(
                          label: l10n.clinicClosesAt,
                          controller: _days[weekday]!.$2,
                          keyboardType: TextInputType.datetime,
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
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.actionSave)),
      ],
    );
  }
}

/// Holidays from today on: added and removed by the clinic; past ones stay as a record.
class _Holidays extends ConsumerStatefulWidget {
  const _Holidays({required this.branches});

  final List<api.AdminBranchDto> branches;

  @override
  ConsumerState<_Holidays> createState() => _HolidaysState();
}

class _HolidaysState extends ConsumerState<_Holidays> {
  int _generation = 0;

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final body = await showDialog<api.CreateHolidayDto>(
      context: context,
      builder: (_) => _HolidayDialog(branches: widget.branches),
    );
    if (body == null || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminHolidaysCreate(body: body),
      done: l10n.changeSaved,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  Future<void> _remove(api.HolidayDto holiday) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.clinicHolidayRemoveTitle,
      message: l10n.clinicHolidayRemoveMessage(
        name: holiday.name,
        date: readableDate(holiday.date, l10n.localeName),
      ),
      confirmLabel: l10n.clinicHolidayRemove,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final done = await runChange<bool>(context, ref, (client) async {
      await client.admin.adminHolidaysRemove(id: holiday.id);
      return true;
    }, done: l10n.changeSaved);
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClinicSection(
      title: l10n.clinicHolidays,
      trailing: TextButton.icon(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: Text(l10n.clinicHolidayAdd),
      ),
      children: <Widget>[
        Text(l10n.clinicHolidaysIntro),
        formGap,
        Loader<api.HolidayListDto>(
          key: ValueKey<int>(_generation),
          load: (client) => client.admin.adminHolidaysList(),
          builder: (context, holidays, reload) => holidays.items.isEmpty
              ? Text(l10n.clinicNoHolidays)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final holiday in holidays.items)
                      ListRow(
                        title: holiday.name,
                        lines: <String>[
                          readableDate(holiday.date, l10n.localeName),
                          holiday.branchCode == null
                              ? l10n.clinicAllBranches
                              : widget.branches
                                        .where(
                                          (branch) =>
                                              branch.code == holiday.branchCode,
                                        )
                                        .firstOrNull
                                        ?.name ??
                                    holiday.branchCode!,
                        ],
                        status: TextButton(
                          onPressed: () => _remove(holiday),
                          child: Text(l10n.clinicHolidayRemove),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _HolidayDialog extends StatefulWidget {
  const _HolidayDialog({required this.branches});

  final List<api.AdminBranchDto> branches;

  @override
  State<_HolidayDialog> createState() => _HolidayDialogState();
}

class _HolidayDialogState extends State<_HolidayDialog> {
  final TextEditingController _name = TextEditingController();
  String? _date;
  String? _branchCode;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final name = _name.text.trim();
    if (_date == null || name.length < 2 || name.length > 120) {
      setState(() => _error = l10n.clinicHolidayError);
      return;
    }
    Navigator.of(context).pop(
      api.CreateHolidayDto(date: _date!, name: name, branchCode: _branchCode),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = clinicToday(context);
    return AlertDialog(
      title: Text(l10n.clinicHolidayAdd),
      content: SizedBox(
        width: 420,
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
            DateField(
              label: l10n.clinicHolidayDate,
              value: _date,
              first: today,
              last: DateTime(today.year + 3),
              onChanged: (value) => setState(() => _date = value),
            ),
            formGap,
            LabeledTextField(label: l10n.clinicHolidayName, controller: _name),
            formGap,
            FilterChoice<String>(
              label: l10n.childBranch,
              value: _branchCode,
              options: <String>[
                for (final branch in widget.branches) branch.code,
              ],
              optionLabel: (code) => widget.branches
                  .firstWhere((branch) => branch.code == code)
                  .name,
              onChanged: (value) => setState(() => _branchCode = value),
            ),
            Text(l10n.clinicHolidayBranchHelp),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.clinicHolidayAdd)),
      ],
    );
  }
}

/// Settings → Roles and access: the M02 roles, their permissions and holders.
class RolesPage extends ConsumerStatefulWidget {
  const RolesPage({super.key});

  @override
  ConsumerState<RolesPage> createState() => _RolesPageState();
}

class _RolesPageState extends ConsumerState<RolesPage> {
  int _generation = 0;

  Future<void> _revoke(api.RoleDto role, api.RoleHolderDto holder) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.clinicalRoleRevokeTitle(role: role.name),
      message: l10n.clinicalRoleRevokeMessage(
        name: holder.fullName,
        role: role.name,
      ),
      confirmLabel: l10n.clinicalRoleRevoke,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final done = await runChange(
      context,
      ref,
      (client) => client.admin.adminRolesRevoke(
        userId: holder.userId,
        roleKey: role.key,
      ),
      done: l10n.rolesChanged,
    );
    if (done != null && mounted) {
      setState(() => _generation++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canManage = holds(ref, Permissions.rolesManage);
    if (!holds(ref, Permissions.rolesView)) {
      return ClinicPage(
        title: l10n.rolesTitle,
        backLabel: l10n.navSettings,
        backPath: AdminClinicPaths.settings,
        children: <Widget>[
          NoticeBanner(message: l10n.rolesNotInRole, tone: StatusTone.info),
        ],
      );
    }
    return ClinicPage(
      title: l10n.rolesTitle,
      backLabel: l10n.navSettings,
      backPath: AdminClinicPaths.settings,
      children: <Widget>[
        Text(l10n.rolesIntro),
        formGap,
        Loader<api.RoleListDto>(
          key: ValueKey<int>(_generation),
          load: (client) => client.admin.adminRolesList(),
          builder: (context, roles, reload) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final role in roles.items)
                ClinicSection(
                  title: role.name,
                  trailing: StatusChip(
                    label: l10n.rolesHolders(count: role.holderCount.toInt()),
                    tone: StatusTone.neutral,
                  ),
                  children: <Widget>[
                    Text(role.description),
                    if (role.grantRequiresClinicalDirector)
                      Text(l10n.rolesClinicalDirectorOnly),
                    formGap,
                    Text(
                      l10n.rolesPermissions(
                        list: role.permissions
                            .map((key) => key.value)
                            .join(', '),
                      ),
                    ),
                    for (final holder in role.holders)
                      ListRow(
                        title: holder.fullName,
                        lines: <String>[
                          l10n.rolesGranted(
                            date: ClinicTime.date(
                              holder.grantedAt,
                              l10n.localeName,
                            ),
                            by: holder.grantedBy ?? l10n.profileEmpty,
                          ),
                        ],
                        status:
                            canManage &&
                                !role.grantRequiresClinicalDirector &&
                                role.key != 'parent'
                            ? TextButton(
                                onPressed: () => _revoke(role, holder),
                                child: Text(l10n.clinicalRoleRevoke),
                              )
                            : StatusChip(
                                label: accountStatusLabel(l10n, holder.status),
                                tone: accountStatusTone(holder.status),
                              ),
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
