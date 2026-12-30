import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/folders_repository.dart';
import '../domain/folder.dart';

final foldersRepositoryProvider = Provider(
  (ref) => FoldersRepository(ref.watch(appDatabaseProvider)),
);

final foldersProvider = FutureProvider<List<Folder>>((ref) {
  ref.watch(dataRevisionProvider);
  return ref.watch(foldersRepositoryProvider).getAll();
});
