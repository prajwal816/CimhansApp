import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// `dev` builds only: shows the configuration and calls `GET /api/v1/health/live` through the
/// generated client.
class DiagnosticsPage extends ConsumerStatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  ConsumerState<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends ConsumerState<DiagnosticsPage> {
  HealthCheckResult? _result;
  bool _checking = false;

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _result = null;
    });
    final result = await ref.read(healthCheckProvider).checkLive();
    if (!mounted) {
      return;
    }
    setState(() {
      _checking = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    return Scaffold(
      appBar: CimhansAppBar(title: Text(l10n.diagnosticsTitle)),
      body: ListView(
        padding: CimhansSpacing.pagePadding(context),
        children: <Widget>[
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.diagnosticsEnvironment),
            subtitle: Text(config.environment.name),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.diagnosticsApiAddress),
            subtitle: Text(config.apiBaseUrl.toString()),
          ),
          const SizedBox(height: CimhansSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: _checking ? null : _check,
              child: Text(l10n.diagnosticsCheck),
            ),
          ),
          const SizedBox(height: CimhansSpacing.md),
          Semantics(
            liveRegion: true,
            child: Align(
              alignment: Alignment.centerLeft,
              child: switch ((_checking, _result)) {
                (true, _) => Text(l10n.diagnosticsChecking),
                (false, HealthCheckOk(:final status)) => StatusChip(
                  label: l10n.diagnosticsHealthy(status: status),
                  tone: StatusTone.success,
                ),
                (false, HealthCheckFailed()) => StatusChip(
                  label: l10n.diagnosticsUnreachable,
                  tone: StatusTone.error,
                ),
                (false, null) => const SizedBox.shrink(),
              },
            ),
          ),
        ],
      ),
    );
  }
}
