import 'package:likhavat/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A fresh in-memory database with the real schema.
Future<AppDatabase> openTestDatabase() {
  sqfliteFfiInit();
  return AppDatabase.open(databaseFactoryFfiNoIsolate, inMemoryDatabasePath);
}
