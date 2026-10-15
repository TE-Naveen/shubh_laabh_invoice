import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('invoice_store.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // Table to keep track of the last used sequence number
    await db.execute('''
      CREATE TABLE invoice_sequence (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        last_seq INTEGER NOT NULL
      )
    ''');

    // Initialize with a starting sequence number (e.g., starting at 1316)
    await db.insert('invoice_sequence', {'last_seq': 1316});
  }

  /// Fetches the NEXT sequence number and updates the database atomically
  Future<int> getNextSequenceNumber() async {
    final db = await instance.database;

    return await db.transaction((txn) async {
      // Get the current highest sequence number
      final List<Map<String, dynamic>> result = await txn.query('invoice_sequence');
      
      int currentSeq = 1000; // Default starting point if empty
      if (result.isNotEmpty) {
        currentSeq = result.first['last_seq'] as int;
      }

      int nextSeq = currentSeq + 1;

      // Update the sequence table with the new number
      await txn.update(
        'invoice_sequence',
        {'last_seq': nextSeq},
        where: 'id = ?',
        whereArgs: [result.first['id']],
      );

      return nextSeq;
    });
  }
}