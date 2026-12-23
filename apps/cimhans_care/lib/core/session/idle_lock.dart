import 'dart:async';

import 'package:cimhans_care/core/session/activity_channel.dart';
import 'package:cimhans_care/core/session/page_activity_stub.dart'
    if (dart.library.js_interop) 'package:cimhans_care/core/session/page_activity_web.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether staff sessions lock when idle on this platform: on the web only (AUTH-11 "staff web
/// sessions"). The phone apps rely on the device's own screen lock.
final idleLockOnThisPlatformProvider = Provider<bool>((ref) => kIsWeb);

/// Starts listening for input that Flutter's own handlers do not see and returns the function
/// that stops listening.
typedef PageActivityListener = void Function() Function(
  void Function() onActivity,
);

/// On the web: every pointer, key, input, click and focus event on the page, including the
/// clicks a screen reader sends to the accessibility tree and text typed through a phone's
/// on-screen keyboard. Elsewhere: nothing more than Flutter's handlers.
final pageActivityProvider = Provider<PageActivityListener>(
  (ref) => listenToPageActivity,
);

/// Opens the channel to the app's other tabs; [onOtherTab] runs when one of them is in use.
typedef ActivityChannelOpener = ActivityChannel Function(
  void Function() onOtherTab,
);

/// On the web a BroadcastChannel between the app's tabs; elsewhere nothing.
final activityChannelProvider = Provider<ActivityChannelOpener>(
  (ref) => openActivityChannel,
);

/// Activity here is told to the other tabs at most this often: soon enough for an idle time of
/// minutes, without a message for every movement of the pointer.
const Duration idleLockShareInterval = Duration(seconds: 10);

/// How often the idle lock looks at the clock. A tab in the background may run timers less
/// often; the lock then acts at the next check, or when the tab is shown again.
const Duration idleLockCheckInterval = Duration(seconds: 15);

/// Signs the user out after [minutes] without input: pointer, touch, scrolling, keys, typing or
/// a screen reader's actions (AUTH-11), in this tab or in another tab of the app in the same
/// browser, since they share the sign-in. Null [minutes] (parents) or another platform than the
/// web: does nothing.
///
/// The time comes from the setting `security.staff_idle_lock_minutes` through `GET /me`; the
/// server does not depend on it, it only protects an unattended screen.
class IdleLock extends ConsumerStatefulWidget {
  const IdleLock({super.key, required this.minutes, required this.child});

  final int? minutes;
  final Widget child;

  @override
  ConsumerState<IdleLock> createState() => _IdleLockState();
}

class _IdleLockState extends ConsumerState<IdleLock> {
  Timer? _timer;
  void Function()? _stopPageActivity;
  ActivityChannel? _otherTabs;
  DateTime? _lastShared;
  late DateTime _lastActivity;
  late final AppLifecycleListener _lifecycle;
  bool _signingOut = false;

  bool get _enabled =>
      widget.minutes != null && ref.read(idleLockOnThisPlatformProvider);

  DateTime _now() => ref.read(clockProvider)();

  @override
  void initState() {
    super.initState();
    _lastActivity = _now();
    HardwareKeyboard.instance.addHandler(_onKey);
    // A hidden tab may not have run its timer: check as soon as it is shown again.
    _lifecycle = AppLifecycleListener(onResume: _check, onShow: _check);
    _restart();
  }

  @override
  void didUpdateWidget(IdleLock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minutes != widget.minutes) {
      _lastActivity = _now();
      _restart();
    }
  }

  /// The timer, the page's own input events and the other tabs, only while the lock applies.
  void _restart() {
    _stop();
    if (_enabled) {
      _timer = Timer.periodic(idleLockCheckInterval, (_) => _check());
      _stopPageActivity = ref.read(pageActivityProvider)(_activity);
      _otherTabs = ref.read(activityChannelProvider)(_activityElsewhere);
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _stopPageActivity?.call();
    _stopPageActivity = null;
    _otherTabs?.close();
    _otherTabs = null;
    _lastShared = null;
  }

  bool _onKey(KeyEvent event) {
    _activity();
    // Only noticed, never handled: the key still reaches the focused widget.
    return false;
  }

  /// Input in this tab: counts here and is told to the other tabs, at most every
  /// [idleLockShareInterval].
  void _activity() {
    final now = _now();
    _lastActivity = now;
    final otherTabs = _otherTabs;
    final lastShared = _lastShared;
    if (otherTabs != null &&
        (lastShared == null ||
            now.difference(lastShared) >= idleLockShareInterval)) {
      _lastShared = now;
      otherTabs.share();
    }
  }

  /// Input in another tab of the app: counts here too, and is not passed on again.
  void _activityElsewhere() => _lastActivity = _now();

  void _check() {
    final minutes = widget.minutes;
    if (!mounted || _signingOut || !_enabled || minutes == null) {
      return;
    }
    if (_now().difference(_lastActivity) >= Duration(minutes: minutes)) {
      _signingOut = true;
      _stop();
      unawaited(ref.read(sessionProvider.notifier).signOutAfterIdle(minutes));
    }
  }

  @override
  void dispose() {
    _stop();
    _lifecycle.dispose();
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _activity(),
    onPointerMove: (_) => _activity(),
    onPointerHover: (_) => _activity(),
    onPointerSignal: (_) => _activity(),
    child: widget.child,
  );
}
