import 'package:cimhans_care/core/session/activity_channel.dart';

/// Outside the web every input reaches Flutter's own pointer and key handlers, so there is
/// nothing more to listen to. Returns the function that stops listening.
void Function() listenToPageActivity(void Function() onActivity) => () {};

/// Outside the web there are no other tabs to tell.
ActivityChannel openActivityChannel(void Function() onOtherTab) =>
    const NoActivityChannel();
