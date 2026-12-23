import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:cimhans_care/core/session/activity_channel.dart';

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

/// The app's tabs of this origin talk on this channel (and nothing else does).
const String _channelName = 'cimhans-care-activity';

@JS('BroadcastChannel')
extension type _BroadcastChannel._(JSObject _) implements JSObject {
  external _BroadcastChannel(String name);

  external void postMessage(JSAny? message);

  external set onmessage(JSFunction? handler);

  external void close();
}

/// A BroadcastChannel to the app's other tabs: [onOtherTab] runs when one of them shares. The
/// browser delivers messages to the other tabs only, never back to the sender. Without
/// BroadcastChannel (old browsers) each tab counts its own activity.
ActivityChannel openActivityChannel(void Function() onOtherTab) {
  if (!globalContext.has('BroadcastChannel')) {
    return const NoActivityChannel();
  }
  final channel = _BroadcastChannel(_channelName)
    ..onmessage = ((JSAny? _) => onOtherTab()).toJS;
  return _BrowserActivityChannel(channel);
}

final class _BrowserActivityChannel implements ActivityChannel {
  _BrowserActivityChannel(this._channel);

  final _BroadcastChannel _channel;

  /// The message itself carries nothing: that it arrives is all the other tabs need.
  @override
  void share() => _channel.postMessage(null);

  @override
  void close() {
    _channel.onmessage = null;
    _channel.close();
  }
}
