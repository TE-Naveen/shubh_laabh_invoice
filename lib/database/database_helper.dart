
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
     version: 3,
     onCreate: _createDatabase,
     onUpgrade: _onUpgrade,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );

    return _database!;
  }
Future<void> _onUpgrade(
  Database db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion < 2) {
    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        payment_date TEXT NOT NULL,
        payment_mode TEXT NOT NULL,
        reference_no TEXT,
        notes TEXT,
        FOREIGN KEY (invoice_id)
          REFERENCES invoices(id)
          ON DELETE CASCADE
      )
    ''');
  }

  if (oldVersion < 3) {
    await db.execute(
      'ALTER TABLE payments ADD COLUMN previous_balance REAL',
    );

    await db.execute(
      'ALTER TABLE payments ADD COLUMN balance_after REAL',
    );

    // Populate balance snapshots for payments already recorded.
    final oldPayments = await db.rawQuery('''
      SELECT
        p.id,
        p.invoice_id,
        p.amount,
        i.grand_total
      FROM payments p
      INNER JOIN invoices i ON i.id = p.invoice_id
      ORDER BY p.invoice_id ASC, p.id ASC
    ''');

    final runningBalances = <int, double>{};

    for (final payment in oldPayments) {
      final id = payment['id'] as int;
      final invoiceId = payment['invoice_id'] as int;
      final total = (payment['grand_total'] as num).toDouble();
      final amount = (payment['amount'] as num).toDouble();

      final previous =
          runningBalances[invoiceId] ?? total;

      final after = (previous - amount).clamp(0.0, total);

      await db.update(
        'payments',
        {
          'previous_balance': previous,
          'balance_after': after,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

      runningBalances[invoiceId] = after;
    }
  }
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
    await db.execute('''
  CREATE TABLE payments (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    invoice_id INTEGER NOT NULL,
    amount REAL NOT NULL,
    payment_date TEXT NOT NULL,
    payment_mode TEXT NOT NULL,
    reference_no TEXT,
    notes TEXT,
    previous_balance REAL,
    balance_after REAL,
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
// Add a payment against an invoice
Future<int> addPayment({
  required int invoiceId,
  required double amount,
  required DateTime paymentDate,
  required String paymentMode,
  String referenceNo = '',
  String notes = '',
}) async {
  final db = await database;

  if (amount <= 0) {
    throw Exception('Payment amount must be greater than zero');
  }

  return await db.transaction((txn) async {
    final invoiceResult = await txn.query(
      'invoices',
      columns: ['grand_total'],
      where: 'id = ?',
      whereArgs: [invoiceId],
    );

    if (invoiceResult.isEmpty) {
      throw Exception('Invoice not found');
    }

    final invoiceTotal =
        (invoiceResult.first['grand_total'] as num).toDouble();

    final paidResult = await txn.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total_paid
      FROM payments
      WHERE invoice_id = ?
      ''',
      [invoiceId],
    );

    final alreadyPaid =
        (paidResult.first['total_paid'] as num).toDouble();

    final previousBalance = invoiceTotal - alreadyPaid;

    if (amount > previousBalance + 0.001) {
      throw Exception(
        'Payment exceeds outstanding balance of '
        '₹${previousBalance.toStringAsFixed(2)}',
      );
    }

    final balanceAfter =
        (previousBalance - amount).clamp(0.0, invoiceTotal);

    return await txn.insert('payments', {
      'invoice_id': invoiceId,
      'amount': amount,
      'payment_date': paymentDate.toIso8601String(),
      'payment_mode': paymentMode,
      'reference_no': referenceNo,
      'notes': notes,
      'previous_balance': previousBalance,
      'balance_after': balanceAfter,
    });
  });
}
// Get all payments for an invoice
Future<List<Map<String, dynamic>>> getPaymentsForInvoice(
  int invoiceId,
) async {
  final db = await database;

  return db.query(
    'payments',
    where: 'invoice_id = ?',
    whereArgs: [invoiceId],
    orderBy: 'payment_date DESC, id DESC',
  );
}

// Calculate total amount received
Future<double> getTotalPaidForInvoice(int invoiceId) async {
  final db = await database;

  final result = await db.rawQuery(
    '''
    SELECT COALESCE(SUM(amount), 0) AS total_paid
    FROM payments
    WHERE invoice_id = ?
    ''',
    [invoiceId],
  );

  return (result.first['total_paid'] as num).toDouble();
}

// Calculate outstanding balance
Future<double> getBalanceForInvoice(int invoiceId) async {
  final db = await database;

  final result = await db.query(
    'invoices',
    columns: ['grand_total'],
    where: 'id = ?',
    whereArgs: [invoiceId],
  );

  if (result.isEmpty) return 0;

  final total = (result.first['grand_total'] as num).toDouble();
  final paid = await getTotalPaidForInvoice(invoiceId);

  return total - paid;
}

Future<Map<String, dynamic>?> getPaymentWithInvoice(
  int paymentId,
) async {
  final db = await database;

  final result = await db.rawQuery(
    '''
    SELECT
      p.id AS payment_id,
      p.amount AS payment_amount,
      p.payment_date,
      p.payment_mode,
      p.reference_no,
      p.notes,
      p.previous_balance,
      p.balance_after,

      i.id AS invoice_id,
      i.invoice_sequence,
      i.invoice_date,
      i.grand_total,
      i.buyer_name,
      i.buyer_address,
      i.buyer_phone,
      i.customer_phone

    FROM payments p
    INNER JOIN invoices i
      ON p.invoice_id = i.id

    WHERE p.id = ?
    ''',
    [paymentId],
  );

  if (result.isEmpty) return null;

  return result.first;
}
}