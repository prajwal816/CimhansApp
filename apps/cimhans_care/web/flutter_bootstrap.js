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
// - The Firebase JS SDK (sign-in) comes from this origin too (web/firebase/README.md). FlutterFire
//   downloads nothing when window.firebase_core is set before the app starts; the ignore list
//   keeps it from falling back to www.gstatic.com if loading fails.
window.flutterfire_ignore_scripts = ['core', 'auth'];

(async () => {
  try {
    // firebase-auth.js imports firebase-app.js by its CDN address; the import map in index.html
    // resolves that address to this same file, so both share one instance of the SDK.
    window.firebase_core = await import('./firebase/13.4.0/firebase-app.js');
    const auth = await import('./firebase/13.4.0/firebase-auth.js');
    // FlutterFire gives Firebase Auth its pop-up and redirect resolver, which on phones and in
    // Safari prepares itself at start-up by loading https://apis.google.com/js/api.js. The app
    // has no pop-up or redirect sign-in, so this resolver prepares itself only when one starts.
    class OnDemandPopupRedirectResolver extends auth.browserPopupRedirectResolver {
      get _shouldInitProactively() {
        return false;
      }
    }
    window.firebase_auth = {
      ...auth,
      browserPopupRedirectResolver: OnDemandPopupRedirectResolver,
    };
  } catch (error) {
    // The app still starts; sign-in reports that it is unavailable.
    console.error('The sign-in library could not be loaded.', error);
  }
  _flutter.loader.load({
    config: {
      fontFallbackBaseUrl: 'assets/no-font-downloads/',
    },
  });
})();
