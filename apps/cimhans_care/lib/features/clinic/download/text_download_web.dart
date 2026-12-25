import 'dart:async';
import 'dart:js_interop';

// The few browser APIs a download needs (no `package:web` dependency): a Blob of the text, an
// object URL for it and a temporary link with the `download` attribute. Nothing leaves the
// browser: the file is created from data the app already has.

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSString> parts, _BlobOptions options);
}

extension type _BlobOptions._(JSObject _) implements JSObject {
  external factory _BlobOptions({String type});
}

@JS('URL.createObjectURL')
external String _createObjectUrl(_Blob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('document.createElement')
external _Anchor _createAnchor(String tagName);

extension type _Anchor._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
}

/// Whether this platform can save a downloaded file.
bool get canDownloadText => true;

/// Saves [text] as a file called [fileName] through the browser's download.
void downloadText(String fileName, String text, {required String mimeType}) {
  final blob = _Blob(<JSString>[text.toJS].toJS, _BlobOptions(type: mimeType));
  final url = _createObjectUrl(blob);
  _createAnchor('a')
    ..href = url
    ..download = fileName
    ..click();
  // Some browsers read the URL after click() returns: release it a little later.
  Timer(const Duration(seconds: 30), () => _revokeObjectUrl(url));
}
