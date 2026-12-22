import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/auth/phone_enrolment_form.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Staff set up their second factor before anything else (AUTH-04): a mobile number that gets
/// a code by text message at every sign-in. The number is stored by the identity provider; the
/// app does not keep it and the API never shows it to anyone.
class SecondFactorPage extends ConsumerWidget {
  const SecondFactorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AuthScaffold(
      title: l10n.secondFactorTitle,
      children: <Widget>[
        Text(
          l10n.secondFactorBody,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        formGap,
        PhoneEnrolmentForm(
          // The new sign-in token says that a second factor was used; GET /me now agrees.
          onEnrolled: () => ref.read(sessionProvider.notifier).refresh(),
        ),
        buttonGap,
        TextButton(
          onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          child: Text(l10n.actionSignOut),
        ),
      ],
    );
  }
}
