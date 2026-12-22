{{flutter_js}}
{{flutter_build_config}}

// CIMHANS Care makes no requests to third-party servers (docs/06-ui-spec.md §4): a request to a
// font or script CDN would tell that server who opens a mental-health clinic's app, and when.
//
// - Characters that the bundled Noto fonts do not cover would be fetched from
//   fontFallbackBaseUrl, by default https://fonts.gstatic.com/s/. It points at a path on the
//   app's own origin that holds no fonts, so such characters show a placeholder glyph instead.
// - The engine's last-resort font family, "Roboto", is bundled (mapped to Noto Sans in
//   pubspec.yaml), so it is not downloaded either.
// - CanvasKit is loaded from the app's own origin: build with --no-web-resources-cdn
//   (tool/build_release.*, CI).
_flutter.loader.load({
  config: {
    fontFallbackBaseUrl: 'assets/no-font-downloads/',
  },
});
