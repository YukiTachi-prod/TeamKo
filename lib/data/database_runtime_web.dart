import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

void prepareDatabaseRuntime() {
  sqflite.databaseFactory = databaseFactoryFfiWeb;
}

Future<sqflite.Database> openInMemoryDatabase(
  sqflite.OpenDatabaseOptions options,
) => databaseFactoryFfiWeb.openDatabase('teamko_test.sqlite', options: options);
