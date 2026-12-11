import 'package:flutter/foundation.dart';

/// Signals database changes to screens that load analytics directly.
final ValueNotifier<int> appDataRevision = ValueNotifier<int>(0);

void notifyAppDataChanged() {
  appDataRevision.value++;
}
