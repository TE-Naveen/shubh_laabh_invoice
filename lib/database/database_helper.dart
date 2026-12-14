
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'shubh_laabh_invoice.db');

    _database = await openDatabase(
      path,
      version: 1,
      onCreate: _createDatabase,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );

    return _database!;
  }

  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE customers (
        phone TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        address TEXT,
        state TEXT,
        state_code TEXT,
        place_of_supply TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_sequence INTEGER NOT NULL UNIQUE,
        invoice_date TEXT NOT NULL,
        customer_phone TEXT NOT NULL,
        buyer_name TEXT,
        buyer_address TEXT,
        buyer_state TEXT,
        buyer_state_code TEXT,
        buyer_phone TEXT,
        place_of_supply TEXT,
        dispatch_doc_no TEXT,
        eway_bill_no TEXT,
        buyers_order_no TEXT,
        vehicle_no TEXT,
        destination TEXT,
        dispatched_through TEXT,
        lorry_name TEXT,
        other_references TEXT,
        credit_days TEXT,
        subtotal REAL,
        cgst REAL,
        sgst REAL,
        round_off REAL,
        grand_total REAL,
        FOREIGN KEY (customer_phone)
          REFERENCES customers(phone)
      )
    ''');

    await db.execute('''
      CREATE TABLE invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        description TEXT,
        hsn TEXT,
        qty REAL,
        rate_inclusive REAL,
        taxable_amount REAL,
        total_amount REAL,
        FOREIGN KEY (invoice_id)
          REFERENCES invoices(id)
          ON DELETE CASCADE
      )
    ''');
  }

  // Find customer using unique phone number
  Future<Map<String, dynamic>?> findCustomerByPhone(
    String phone,
  ) async {
    final db = await database;

    final result = await db.query(
      'customers',
      where: 'phone = ?',
      whereArgs: [phone.trim()],
    );

    if (result.isEmpty) return null;

    return result.first;
  }

  // Save or update customer
  Future<void> saveCustomer({
    required String phone,
    required String name,
    required String address,
    required String state,
    required String stateCode,
    required String placeOfSupply,
  }) async {
    final db = await database;

    final cleanPhone = phone.trim();

    if (cleanPhone.isEmpty) {
      throw Exception('Customer phone number is required');
    }

    await db.rawInsert(
      '''
      INSERT INTO customers (
        phone, name, address, state, state_code, place_of_supply
      )
      VALUES (?, ?, ?, ?, ?, ?)
      ON CONFLICT(phone) DO UPDATE SET
        name = excluded.name,
        address = excluded.address,
        state = excluded.state,
        state_code = excluded.state_code,
        place_of_supply = excluded.place_of_supply
      ''',
      [
        cleanPhone,
        name,
        address,
        state,
        stateCode,
        placeOfSupply,
      ],
    );
  }

  // Save invoice and all its items together
  Future<int> saveInvoice({
    required Map<String, dynamic> invoice,
    required List<Map<String, dynamic>> items,
  }) async {
    final db = await database;

    return await db.transaction((txn) async {
      final phone = invoice['customer_phone'] as String;

      if (phone.trim().isEmpty) {
        throw Exception('Customer phone number is required');
      }

      await txn.rawInsert(
        '''
        INSERT INTO customers (
          phone, name, address, state, state_code, place_of_supply
        )
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(phone) DO UPDATE SET
          name = excluded.name,
          address = excluded.address,
          state = excluded.state,
          state_code = excluded.state_code,
          place_of_supply = excluded.place_of_supply
        ''',
        [
          phone.trim(),
          invoice['buyer_name'] ?? '',
          invoice['buyer_address'] ?? '',
          invoice['buyer_state'] ?? '',
          invoice['buyer_state_code'] ?? '',
          invoice['place_of_supply'] ?? '',
        ],
      );

      final invoiceId = await txn.insert(
        'invoices',
        invoice,
      );

      for (final item in items) {
        await txn.insert(
          'invoice_items',
          {
            ...item,
            'invoice_id': invoiceId,
          },
        );
      }

      return invoiceId;
    });
  }

  // Get all invoices belonging to a customer
  Future<List<Map<String, dynamic>>> getInvoicesByPhone(
    String phone,
  ) async {
    final db = await database;

    return db.query(
      'invoices',
      where: 'customer_phone = ?',
      whereArgs: [phone.trim()],
      orderBy: 'invoice_sequence DESC',
    );
  }

  // Get one invoice and its line items for viewing/reprinting
  Future<Map<String, dynamic>?> getInvoiceWithItems(
    int invoiceId,
  ) async {
    final db = await database;

    final invoices = await db.query(
      'invoices',
      where: 'id = ?',
      whereArgs: [invoiceId],
    );

    if (invoices.isEmpty) return null;

    final items = await db.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
    );

    return {
      'invoice': invoices.first,
      'items': items,
    };
  }
  Future<bool> invoiceNumberExists(int number) async {
  final db = await database;

  final result = await db.query(
    'invoices',
    columns: ['id'],
    where: 'invoice_sequence = ?',
    whereArgs: [number],
    limit: 1,
  );

  return result.isNotEmpty;
}
}