/// Outside the web every input reaches Flutter's own pointer and key handlers, so there is
/// nothing more to listen to. Returns the function that stops listening.
void Function() listenToPageActivity(void Function() onActivity) => () {};
