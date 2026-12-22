import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_router.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The CIMHANS Care app: one app for parents, therapists and clinic staff. Which shell opens is
/// decided by the account type the server reports, never by a choice in the app.
class CimhansCareApp extends ConsumerWidget {
  const CimhansCareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    theme: CimhansTheme.light,
    darkTheme: CimhansTheme.dark,
    // Follows the system setting; a choice in Settings comes with the parent features (PAR-13).
    themeMode: ThemeMode.system,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    routerConfig: ref.watch(routerProvider),
    debugShowCheckedModeBanner: false,
  );
}
