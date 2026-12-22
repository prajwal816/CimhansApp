import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/features/dev/component_catalog.dart';
import 'package:cimhans_care/features/dev/shell_preview.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// `dev` builds only: the design system and the three shells with synthetic content.
class DesignGalleryPage extends StatelessWidget {
  const DesignGalleryPage({super.key});

  static const Size _phone = Size(360, 640);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;

    Widget frame(String caption, Widget preview) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(caption, style: textTheme.titleMedium),
        const SizedBox(height: CimhansSpacing.xs),
        DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: palette.outline)),
          child: SizedBox.fromSize(
            size: _phone,
            child: ClipRect(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                removeBottom: true,
                child: preview,
              ),
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: CimhansAppBar(title: Text(l10n.galleryTitle)),
      body: ListView(
        padding: CimhansSpacing.pagePadding(context),
        children: <Widget>[
          const ComponentCatalog(),
          Semantics(
            header: true,
            child: Text(l10n.galleryShells, style: textTheme.titleLarge),
          ),
          const SizedBox(height: CimhansSpacing.sm),
          Wrap(
            spacing: CimhansSpacing.md,
            runSpacing: CimhansSpacing.md,
            children: <Widget>[
              frame(
                l10n.galleryShellParent,
                const ShellPreview(
                  spec: RoleShellSpec.parent,
                  permissions: <String>{},
                ),
              ),
              frame(
                l10n.galleryShellTherapist,
                const ShellPreview(
                  spec: RoleShellSpec.therapist,
                  permissions: <String>{},
                ),
              ),
              frame(
                l10n.galleryShellAdmin,
                const ShellPreview(
                  spec: RoleShellSpec.admin,
                  permissions: Permissions.adminSections,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
