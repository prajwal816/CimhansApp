/// Tells the app's other tabs in this browser that someone is using it, and hears when they do.
/// The sign-in is shared by every tab of the browser, and so is the sign-out after idle time
/// (AUTH-11); with this, activity in any tab keeps all of them signed in. A message carries no
/// data, and nothing is stored.
abstract interface class ActivityChannel {
  /// Tells the other tabs that someone is using the app here.
  void share();

  /// Stops listening and telling.
  void close();
}

/// Where there are no other tabs to tell (the phone apps, tests) or the browser offers no way.
final class NoActivityChannel implements ActivityChannel {
  const NoActivityChannel();

  @override
  void share() {}

  @override
  void close() {}
}
