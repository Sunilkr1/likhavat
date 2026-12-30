import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database/app_database.dart';

/// Both are created in `main()` and injected through ProviderScope overrides.
final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('appDatabaseProvider must be overridden'),
);

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) =>
      throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

/// Watch this to re-run a query whenever the database changes.
final dataRevisionProvider = NotifierProvider<DataRevision, int>(
  DataRevision.new,
);

class DataRevision extends Notifier<int> {
  @override
  int build() {
    final revision = ref.watch(appDatabaseProvider).revision;
    void onChange() => state = revision.value;
    revision.addListener(onChange);
    ref.onDispose(() => revision.removeListener(onChange));
    return revision.value;
  }
}
