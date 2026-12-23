import 'dart:js_interop';

/// Events that show someone is using the page. Some never reach Flutter's pointer and key
/// handlers: the clicks a screen reader sends to the accessibility tree, and text typed through
/// a phone's on-screen keyboard.
const List<String> _events = <String>[
  'pointerdown',
  'pointermove',
  'wheel',
  'touchstart',
  'keydown',
  'input',
  'click',
  'focusin',
];

@JS('addEventListener')
external void _addEventListener(
  String type,
  JSFunction listener,
  _ListenerOptions options,
);

@JS('removeEventListener')
external void _removeEventListener(
  String type,
  JSFunction listener,
  _ListenerOptions options,
);

extension type _ListenerOptions._(JSObject _) implements JSObject {
  external factory _ListenerOptions({bool capture, bool passive});
}

/// Calls [onActivity] for each of those events anywhere on the page: listened to on the window
/// while they are captured, so no element can hide them, and passively, so scrolling is never
/// delayed. Returns the function that stops listening.
void Function() listenToPageActivity(void Function() onActivity) {
  final JSFunction listener = ((JSAny? _) => onActivity()).toJS;
  final options = _ListenerOptions(capture: true, passive: true);
  for (final type in _events) {
    _addEventListener(type, listener, options);
  }
  return () {
    for (final type in _events) {
      _removeEventListener(type, listener, options);
    }
  };
}
