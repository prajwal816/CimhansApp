import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current instant. Screens and the idle lock read the time through this provider, so that
/// tests (and golden images) can fix it.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
