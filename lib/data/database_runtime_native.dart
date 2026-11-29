import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void prepareDatabaseRuntime() {
  sqfliteFfiInit();
  sqflite.databaseFactory = databaseFactoryFfi;
}

Future<sqflite.Database> openInMemoryDatabase(
  sqflite.OpenDatabaseOptions options,
) => databaseFactoryFfi.openDatabase(
  sqflite.inMemoryDatabasePath,
  options: options,
);
