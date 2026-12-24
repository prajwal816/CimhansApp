// Saving a text file (the audit export) from the app: in the browser through a download, on
// other platforms not offered (the export is a web feature for now).
export 'text_download_stub.dart'
    if (dart.library.js_interop) 'text_download_web.dart';
