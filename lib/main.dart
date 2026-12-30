import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app.dart';
import 'core/database/app_database.dart';
import 'core/providers.dart';
import 'features/notes/data/notes_repository.dart';
import 'features/settings/presentation/legal_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final path = p.join(await getDatabasesPath(), 'likhavat.db');
  final database = await AppDatabase.open(databaseFactory, path);
  await NotesRepository(database).purgeExpiredTrash();
  final preferences = await SharedPreferences.getInstance();
  LegalScreen.registerFontLicenses();
  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        sharedPreferencesProvider.overrideWithValue(preferences),
      ],
      child: const LikhavatApp(),
    ),
  );
}
