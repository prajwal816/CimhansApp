import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/features/dev/design_gallery_page.dart';
import 'package:cimhans_care/features/dev/diagnostics_page.dart';
import 'package:go_router/go_router.dart';

/// Developer tools. The router registers them only in `dev` builds; staging and production
/// builds do not contain them (`kDevToolsCompiledIn`).
List<RouteBase> devToolRoutes() => <RouteBase>[
  GoRoute(
    path: AppPaths.devGallery,
    builder: (context, state) => const DesignGalleryPage(),
  ),
  GoRoute(
    path: AppPaths.devDiagnostics,
    builder: (context, state) => const DiagnosticsPage(),
  ),
];
