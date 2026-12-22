import 'dart:async';

import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/account_creation.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Where a staff invitation link (`/invitation?token=…`) leads. The token is kept in memory
/// while the person creates or uses a sign-in and verifies the email address; with a verified
/// sign-in this screen accepts the invitation.
class InvitationPage extends ConsumerStatefulWidget {
  const InvitationPage({super.key, this.token});

  /// The token from the link, if the link had one.
  final String? token;

  @override
  ConsumerState<InvitationPage> createState() => _InvitationPageState();
}

class _InvitationPageState extends ConsumerState<InvitationPage> {
  @override
  void initState() {
    super.initState();
    final token = widget.token;
    if (token != null && token.isNotEmpty) {
      // Providers cannot change while the tree builds.
      unawaited(
        Future<void>.microtask(() {
          if (mounted) {
            ref.read(pendingInvitationProvider.notifier).remember(token);
          }
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final linkToken = widget.token;
    final token = linkToken != null && linkToken.isNotEmpty
        ? linkToken
        : ref.watch(pendingInvitationProvider);
    if (token == null) {
      return AuthScaffold(
        title: l10n.invitationTitle,
        onBack: () => context.go(AppPaths.welcome),
        children: <Widget>[FormNotice.error(l10n.invitationMissingToken)],
      );
    }
    if (ref.watch(sessionProvider) is RegistrationRequired) {
      return InvitationAcceptance(token: token);
    }
    return AuthScaffold(
      title: l10n.invitationTitle,
      onBack: () => context.go(AppPaths.welcome),
      children: <Widget>[
        Text(l10n.invitationBody, style: Theme.of(context).textTheme.bodyLarge),
        formGap,
        FilledButton(
          onPressed: () => context.go(AppPaths.signUp),
          child: Text(l10n.invitationCreateSignIn),
        ),
        buttonGap,
        OutlinedButton(
          onPressed: () => context.go(AppPaths.signIn),
          child: Text(l10n.invitationSignIn),
        ),
      ],
    );
  }
}
