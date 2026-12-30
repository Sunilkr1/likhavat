import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/providers.dart';
import '../data/backup_service.dart';

final backupServiceProvider = Provider(
  (ref) => BackupService(ref.watch(appDatabaseProvider), getTemporaryDirectory),
);
