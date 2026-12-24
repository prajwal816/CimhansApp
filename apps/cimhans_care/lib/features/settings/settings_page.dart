import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/clinic/admin_clinic.dart';
import 'package:cimhans_care/features/clinic/therapist_clinic.dart';
import 'package:cimhans_care/features/settings/privacy_requests.dart';
import 'package:cimhans_care/features/settings/second_factor_settings.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Settings of every shell: who is signed in, the second step at sign-in (AUTH-04), privacy
/// requests (AUTH-13), sign out, and sign out of all devices (AUTH-07).
/// Language and notifications come with later milestones.
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _busy = false;
  String? _failure;

  Future<void> _signOutEverywhere() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.settingsSignOutEverywhereTitle,
      message: l10n.settingsSignOutEverywhereMessage,
      confirmLabel: l10n.settingsSignOutEverywhereConfirm,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await ref.read(sessionProvider.notifier).signOutEverywhere();
    } on ApiProblem catch (problem) {
      if (mounted) {
        setState(() => _failure = problemMessage(l10n, problem));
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
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    final signedIn = session is SignedIn ? session : null;
    return ListView(
      padding: CimhansSpacing.pagePadding(context),
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(l10n.navSettings, style: textTheme.headlineMedium),
        ),
        formGap,
        if (signedIn != null && signedIn.fullName.isNotEmpty) ...<Widget>[
          CimhansCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.settingsSignedInAs(name: signedIn.fullName),
                  style: textTheme.titleMedium,
                ),
                if (signedIn.email.isNotEmpty)
                  Text(
                    signedIn.email,
                    style: textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          formGap,
        ],
        if (signedIn != null) ..._clinicEntries(context, l10n, signedIn),
        if (signedIn != null) ...<Widget>[
          SecondFactorSettings(
            optional: signedIn.accountType == AccountType.parent,
          ),
          const SizedBox(height: CimhansSpacing.lg),
        ],
        if (signedIn != null &&
            signedIn.can(Permissions.privacySubmitOwn)) ...<Widget>[
          PrivacySettingsSection(area: signedIn.accountType),
          const SizedBox(height: CimhansSpacing.lg),
        ],
        if (_failure != null) FormNotice.error(_failure!),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            onPressed: _busy
                ? null
                : () => ref.read(sessionProvider.notifier).signOut(),
            child: Text(l10n.actionSignOut),
          ),
        ),
        const SizedBox(height: CimhansSpacing.lg),
        Text(l10n.settingsSignOutEverywhereHelp, style: textTheme.bodyMedium),
        buttonGap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: BusyFilledButton(
            label: l10n.settingsSignOutEverywhere,
            busy: _busy,
            onPressed: _signOutEverywhere,
          ),
        ),
        const SizedBox(height: CimhansSpacing.xl),
        Text(
          l10n.settingsLater,
          style: textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
        ),
      ],
    );
  }

  /// Clinic management pages that live in Settings (M04), by account type and permission.
  List<Widget> _clinicEntries(
    BuildContext context,
    AppLocalizations l10n,
    SignedIn signedIn,
  ) {
    final tiles = <Widget>[
      if (signedIn.accountType == AccountType.therapist &&
          signedIn.can(Permissions.profileManageOwn))
        const ProfessionalProfileTile(),
      if (signedIn.accountType == AccountType.admin &&
          signedIn.can(Permissions.settingsManage))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.store_mall_directory_outlined),
          title: Text(l10n.clinicSettingsTitle),
          subtitle: Text(l10n.settingsClinicSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(AdminClinicPaths.clinic),
        ),
      if (signedIn.accountType == AccountType.admin &&
          signedIn.can(Permissions.rolesView))
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.admin_panel_settings_outlined),
          title: Text(l10n.rolesTitle),
          subtitle: Text(l10n.settingsRolesSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(AdminClinicPaths.roles),
        ),
    ];
    if (tiles.isEmpty) {
      return const <Widget>[];
    }
    return <Widget>[
      CimhansCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: tiles,
        ),
      ),
      const SizedBox(height: CimhansSpacing.lg),
    ];
  }
}
