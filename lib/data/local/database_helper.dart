import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:book_store/data/local/database_schema.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const int _dbVersion = 18;
  static const String _dbName = 'book_store.db';

  final _schema = DatabaseSchema();
  Future<Database>? _dbFuture;

  Future<Database> get database => _dbFuture ??= _initDatabase();

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _schema.create,
      onUpgrade: _schema.upgrade,
    );
  }
}
