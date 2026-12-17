
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/foundation.dart';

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
     version: 10,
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

if (oldVersion < 4) {
  await db.execute('''
    CREATE TABLE expenses (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      expense_date TEXT NOT NULL,
      category TEXT NOT NULL,
      description TEXT,
      amount REAL NOT NULL,
      payment_mode TEXT,
      reference_no TEXT,
      notes TEXT
    )
  ''');
}
if (oldVersion < 5) {
  await db.execute('''
    CREATE TABLE purchases (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      purchase_date TEXT NOT NULL,
      supplier_name TEXT NOT NULL,
      supplier_invoice_no TEXT,
      subtotal REAL NOT NULL DEFAULT 0,
      cgst REAL NOT NULL DEFAULT 0,
      sgst REAL NOT NULL DEFAULT 0,
      grand_total REAL NOT NULL DEFAULT 0,
      payment_mode TEXT,
      notes TEXT
    )
  ''');

  await db.execute('''
    CREATE TABLE purchase_items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      purchase_id INTEGER NOT NULL,
      product_name TEXT NOT NULL,
      hsn TEXT,
      quantity REAL NOT NULL DEFAULT 0,
      unit TEXT,
      rate REAL NOT NULL DEFAULT 0,
      taxable_amount REAL NOT NULL DEFAULT 0,
      cgst REAL NOT NULL DEFAULT 0,
      sgst REAL NOT NULL DEFAULT 0,
      total_amount REAL NOT NULL DEFAULT 0,
      FOREIGN KEY (purchase_id)
        REFERENCES purchases(id)
        ON DELETE CASCADE
    )
  ''');
}

if (oldVersion < 6) {
  await db.execute('''
    CREATE TABLE products (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      product_name TEXT NOT NULL,
      hsn TEXT NOT NULL DEFAULT '',
      unit TEXT NOT NULL DEFAULT '',
      opening_stock REAL NOT NULL DEFAULT 0,
      low_stock_limit REAL NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )
  ''');

  await db.execute('''
    CREATE TABLE stock_movements (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      product_id INTEGER NOT NULL,
      movement_type TEXT NOT NULL,
      quantity_change REAL NOT NULL,
      movement_date TEXT NOT NULL,
      reference_type TEXT,
      reference_id INTEGER,
      notes TEXT,
      FOREIGN KEY (product_id)
        REFERENCES products(id)
        ON DELETE CASCADE
    )
  ''');
}

if (oldVersion < 7) {
  await db.execute('''
    ALTER TABLE purchase_items
    ADD COLUMN product_id INTEGER
  ''');
}

if (oldVersion < 9) {
  await db.execute('''
    CREATE TABLE suppliers (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      supplier_name TEXT NOT NULL,
      phone TEXT,
      email TEXT,
      address TEXT,
      gstin TEXT,
      created_at TEXT NOT NULL
    )
  ''');
}


if (oldVersion < 10) {
  // Link purchases to suppliers.
  await db.execute('''
    ALTER TABLE purchases
    ADD COLUMN supplier_id INTEGER REFERENCES suppliers(id)
  ''');

  // Supplier payment records.
  await db.execute('''
    CREATE TABLE supplier_payments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      supplier_id INTEGER NOT NULL,
      purchase_id INTEGER,
      amount REAL NOT NULL,
      payment_date TEXT NOT NULL,
      payment_mode TEXT NOT NULL,
      reference_no TEXT,
      notes TEXT,
      FOREIGN KEY (supplier_id)
        REFERENCES suppliers(id),
      FOREIGN KEY (purchase_id)
        REFERENCES purchases(id)
        ON DELETE CASCADE
    )
  ''');

  // Create supplier records for old purchases
  // that do not already have a matching supplier.
  final oldPurchases = await db.rawQuery('''
    SELECT DISTINCT TRIM(supplier_name) AS supplier_name
    FROM purchases
    WHERE TRIM(supplier_name) != ''
  ''');

  for (final row in oldPurchases) {
    final name = row['supplier_name'].toString();

    final existing = await db.query(
      'suppliers',
      columns: ['id'],
      where: 'LOWER(TRIM(supplier_name)) = LOWER(?)',
      whereArgs: [name],
      limit: 1,
    );

    if (existing.isEmpty) {
      await db.insert('suppliers', {
        'supplier_name': name,
        'phone': '',
        'email': '',
        'address': '',
        'gstin': '',
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  // Link old purchases to their matching suppliers.
  await db.execute('''
    UPDATE purchases
    SET supplier_id = (
      SELECT s.id
      FROM suppliers s
      WHERE LOWER(TRIM(s.supplier_name)) =
            LOWER(TRIM(purchases.supplier_name))
      LIMIT 1
    )
  ''');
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

await db.execute('''
  CREATE TABLE expenses (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    expense_date TEXT NOT NULL,
    category TEXT NOT NULL,
    description TEXT,
    amount REAL NOT NULL,
    payment_mode TEXT,
    reference_no TEXT,
    notes TEXT
  )
''');


await db.execute('''
  CREATE TABLE purchases (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    supplier_id INTEGER,
    purchase_date TEXT NOT NULL,
    supplier_name TEXT NOT NULL,
    supplier_invoice_no TEXT,
    subtotal REAL NOT NULL DEFAULT 0,
    cgst REAL NOT NULL DEFAULT 0,
    sgst REAL NOT NULL DEFAULT 0,
    grand_total REAL NOT NULL DEFAULT 0,
    payment_mode TEXT,
    notes TEXT
  )
''');

await db.execute('''
  CREATE TABLE purchase_items (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    purchase_id INTEGER NOT NULL,
    product_id INTEGER,
    product_name TEXT NOT NULL,
    hsn TEXT,
    quantity REAL NOT NULL DEFAULT 0,
    unit TEXT,
    rate REAL NOT NULL DEFAULT 0,
    taxable_amount REAL NOT NULL DEFAULT 0,
    cgst REAL NOT NULL DEFAULT 0,
    sgst REAL NOT NULL DEFAULT 0,
    total_amount REAL NOT NULL DEFAULT 0,
    FOREIGN KEY (purchase_id)
      REFERENCES purchases(id)
      ON DELETE CASCADE
  )
  ''');
   await db.execute('''
    CREATE TABLE products (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      product_name TEXT NOT NULL,
      hsn TEXT NOT NULL DEFAULT '',
      unit TEXT NOT NULL DEFAULT '',
      opening_stock REAL NOT NULL DEFAULT 0,
      low_stock_limit REAL NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL
    )
  ''');

  await db.execute('''
    CREATE TABLE stock_movements (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      product_id INTEGER NOT NULL,
      movement_type TEXT NOT NULL,
      quantity_change REAL NOT NULL,
      movement_date TEXT NOT NULL,
      reference_type TEXT,
      reference_id INTEGER,
      notes TEXT,
      FOREIGN KEY (product_id)
        REFERENCES products(id)
        ON DELETE CASCADE
    )
  ''');
    await db.execute('''
      CREATE TABLE suppliers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplier_name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        address TEXT,
        gstin TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
  CREATE TABLE supplier_payments (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    supplier_id INTEGER NOT NULL,
    purchase_id INTEGER,
    amount REAL NOT NULL,
    payment_date TEXT NOT NULL,
    payment_mode TEXT NOT NULL,
    reference_no TEXT,
    notes TEXT,
    FOREIGN KEY (supplier_id)
      REFERENCES suppliers(id),
    FOREIGN KEY (purchase_id)
      REFERENCES purchases(id)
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

Future<Map<String, dynamic>> getDashboardSummary() async {
  final db = await database;

  final result = await db.rawQuery('''
    SELECT
      COUNT(*) AS total_invoices,
      COALESCE(SUM(grand_total), 0) AS total_sales
    FROM invoices
  ''');

  final customerResult = await db.rawQuery('''
    SELECT COUNT(*) AS total_customers
    FROM customers
  ''');

  final paymentResult = await db.rawQuery('''
    SELECT COALESCE(SUM(amount), 0) AS total_paid
    FROM payments
  ''');

  final sales = (result.first['total_sales'] as num).toDouble();
  final paid = (paymentResult.first['total_paid'] as num).toDouble();

  return {
    'total_invoices': result.first['total_invoices'] ?? 0,
    'total_sales': sales,
    'total_customers':
        customerResult.first['total_customers'] ?? 0,
    'total_paid': paid,
    'pending_amount': sales - paid,
  };
}

Future<List<Map<String, dynamic>>> getRecentInvoices({
  int limit = 5,
}) async {
  final db = await database;

  return await db.query(
    'invoices',
    orderBy: 'id DESC',
    limit: limit,
  );
}

Future<List<Map<String, dynamic>>> getMonthlySales() async {
  final db = await database;

  final invoices = await db.query(
    'invoices',
    columns: ['invoice_date', 'grand_total'],
  );

  final now = DateTime.now();
  final monthlyTotals = <String, double>{};

  for (int i = 5; i >= 0; i--) {
    final month = DateTime(now.year, now.month - i, 1);
    final key =
        '${month.year}-${month.month.toString().padLeft(2, '0')}';

    monthlyTotals[key] = 0;
  }

  for (final invoice in invoices) {
    final date = DateTime.tryParse(
      invoice['invoice_date']?.toString() ?? '',
    );
    //debugPrint('Saved invoice date: ${invoice['invoice_date']}');

    if (date == null) continue;

    final key =
        '${date.year}-${date.month.toString().padLeft(2, '0')}';

    if (monthlyTotals.containsKey(key)) {
      monthlyTotals[key] =
          monthlyTotals[key]! +
          ((invoice['grand_total'] as num?)?.toDouble() ?? 0);
    }
  }

  return monthlyTotals.entries.map((entry) {
    return {
      'month': entry.key,
      'total': entry.value,
    };
  }).toList();
}


Future<Map<String, dynamic>> getSalesReport({
  required DateTime startDate,
  required DateTime endDate,
}) async {
  final db = await database;

  final start = DateTime(
    startDate.year,
    startDate.month,
    startDate.day,
  );

  final end = DateTime(
    endDate.year,
    endDate.month,
    endDate.day,
  ).add(const Duration(days: 1));

  final result = await db.rawQuery(
    '''
    SELECT
      COUNT(*) AS total_invoices,
      COALESCE(SUM(subtotal), 0) AS taxable_amount,
      COALESCE(SUM(cgst), 0) AS total_cgst,
      COALESCE(SUM(sgst), 0) AS total_sgst,
      COALESCE(SUM(grand_total), 0) AS total_sales
    FROM invoices
    WHERE invoice_date >= ?
      AND invoice_date < ?
    ''',
    [
      start.toIso8601String(),
      end.toIso8601String(),
    ],
  );

  final row = result.first;

  return {
    'total_invoices': row['total_invoices'] ?? 0,
    'taxable_amount': row['taxable_amount'] ?? 0,
    'total_cgst': row['total_cgst'] ?? 0,
    'total_sgst': row['total_sgst'] ?? 0,
    'total_gst':
        (row['total_cgst'] as num).toDouble() +
        (row['total_sgst'] as num).toDouble(),
    'total_sales': row['total_sales'] ?? 0,
  };
}

Future<int> addExpense({
  required DateTime expenseDate,
  required String category,
  String description = '',
  required double amount,
  String paymentMode = '',
  String referenceNo = '',
  String notes = '',
}) async {
  final db = await database;

  if (category.trim().isEmpty) {
    throw Exception('Please enter an expense category.');
  }

  if (amount <= 0) {
    throw Exception('Expense amount must be greater than zero.');
  }

  return await db.insert('expenses', {
    'expense_date': expenseDate.toIso8601String(),
    'category': category.trim(),
    'description': description.trim(),
    'amount': amount,
    'payment_mode': paymentMode.trim(),
    'reference_no': referenceNo.trim(),
    'notes': notes.trim(),
  });
}

Future<List<Map<String, dynamic>>> getAllExpenses() async {
  final db = await database;

  return await db.query(
    'expenses',
    orderBy: 'expense_date DESC, id DESC',
  );
}


Future<Map<String, dynamic>> getExpenseReport({
  required DateTime startDate,
  required DateTime endDate,
}) async {
  final db = await database;

  final start = DateTime(
    startDate.year,
    startDate.month,
    startDate.day,
  );

  final endExclusive = DateTime(
    endDate.year,
    endDate.month,
    endDate.day,
  ).add(const Duration(days: 1));

  final startString = start.toIso8601String();
  final endString = endExclusive.toIso8601String();

  final summary = await db.rawQuery('''
    SELECT
      COUNT(*) AS total_entries,
      COALESCE(SUM(amount), 0) AS total_expenses
    FROM expenses
    WHERE expense_date >= ?
      AND expense_date < ?
  ''', [startString, endString]);

  final categories = await db.rawQuery('''
    SELECT
      category,
      COUNT(*) AS entry_count,
      COALESCE(SUM(amount), 0) AS total_amount
    FROM expenses
    WHERE expense_date >= ?
      AND expense_date < ?
    GROUP BY category
    ORDER BY total_amount DESC
  ''', [startString, endString]);

  final transactions = await db.query(
    'expenses',
    where: 'expense_date >= ? AND expense_date < ?',
    whereArgs: [startString, endString],
    orderBy: 'expense_date DESC, id DESC',
  );

  return {
    'summary': summary.first,
    'categories': categories,
    'transactions': transactions,
  };
}

Future<int> deleteExpense(int expenseId) async {
  final db = await database;

  return await db.delete(
    'expenses',
    where: 'id = ?',
    whereArgs: [expenseId],
  );
}

Future<double> getTotalExpenses() async {
  final db = await database;

  final result = await db.rawQuery(
    'SELECT SUM(amount) AS total_expenses FROM expenses',
  );

  return (result.first['total_expenses'] as num?)?.toDouble() ?? 0.0;
}


Future<Map<String, double>> getProfitLossReport({
  required DateTime startDate,
  required DateTime endDate,
}) async {
  final db = await database;

  final start = DateTime(
    startDate.year,
    startDate.month,
    startDate.day,
  );

  final endExclusive = DateTime(
    endDate.year,
    endDate.month,
    endDate.day,
  ).add(const Duration(days: 1));

  final startString = start.toIso8601String();
  final endString = endExclusive.toIso8601String();

  final result = await db.rawQuery('''
    SELECT
      (
        SELECT COALESCE(SUM(subtotal), 0)
        FROM invoices
        WHERE invoice_date >= ? AND invoice_date < ?
      ) AS total_sales,

      (
        SELECT COALESCE(SUM(grand_total), 0)
        FROM invoices
        WHERE invoice_date >= ? AND invoice_date < ?
      ) AS invoice_total,

      (
        SELECT COALESCE(SUM(amount), 0)
        FROM expenses
        WHERE expense_date >= ? AND expense_date < ?
      ) AS total_expenses
  ''', [
    startString,
    endString,
    startString,
    endString,
    startString,
    endString,
  ]);

  final row = result.first;

  final totalSales =
      (row['total_sales'] as num).toDouble();

  final invoiceTotal =
      (row['invoice_total'] as num).toDouble();

  final totalExpenses =
      (row['total_expenses'] as num).toDouble();

  return {
    'total_sales': totalSales,
    'invoice_total': invoiceTotal,
    'total_expenses': totalExpenses,
    'profit_loss': totalSales - totalExpenses,
  };
}



Future<int> addPurchase({
  required DateTime purchaseDate,
  required int supplierId,
  required String supplierName,
  String supplierInvoiceNo = '',
  required double subtotal,
  required double cgst,
  required double sgst,
  required double grandTotal,
  required double amountPaid,
  String paymentMode = '',
  String notes = '',
  required List<Map<String, dynamic>> items,
}) async {
  final db = await database;

  if (supplierName.trim().isEmpty) {
    throw Exception('Please select a supplier.');
  }

  if (items.isEmpty) {
    throw Exception('Please add at least one purchase item.');
  }

  if (amountPaid < 0 || amountPaid > grandTotal + 0.001) {
    throw Exception('Invalid amount paid.');
  }

  return await db.transaction((txn) async {
    final supplier = await txn.query(
      'suppliers',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [supplierId],
    );

    if (supplier.isEmpty) {
      throw Exception('Selected supplier was not found.');
    }

    final purchaseId = await txn.insert('purchases', {
      'supplier_id': supplierId,
      'purchase_date': purchaseDate.toIso8601String(),
      'supplier_name': supplierName.trim(),
      'supplier_invoice_no': supplierInvoiceNo.trim(),
      'subtotal': subtotal,
      'cgst': cgst,
      'sgst': sgst,
      'grand_total': grandTotal,
      'payment_mode': paymentMode,
      'notes': notes,
    });

    for (final item in items) {
      final productId = item['product_id'] as int?;
      final quantity = (item['quantity'] as num).toDouble();

      if (productId == null) {
        throw Exception('Please select a valid Inventory product.');
      }

      await txn.insert('purchase_items', {
        'purchase_id': purchaseId,
        'product_id': productId,
        'product_name': item['product_name'],
        'hsn': item['hsn'] ?? '',
        'quantity': quantity,
        'unit': item['unit'] ?? '',
        'rate': item['rate'],
        'taxable_amount': item['taxable_amount'],
        'cgst': item['cgst'],
        'sgst': item['sgst'],
        'total_amount': item['total_amount'],
      });

      await txn.insert('stock_movements', {
        'product_id': productId,
        'movement_type': 'IN',
        'quantity_change': quantity,
        'movement_date': purchaseDate.toIso8601String(),
        'reference_type': 'PURCHASE',
        'reference_id': purchaseId,
        'notes': 'Purchase from $supplierName',
      });
    }

    // Record the amount actually paid during purchase.
    if (amountPaid > 0) {
      await txn.insert('supplier_payments', {
        'supplier_id': supplierId,
        'purchase_id': purchaseId,
        'amount': amountPaid,
        'payment_date': purchaseDate.toIso8601String(),
        'payment_mode': paymentMode,
        'reference_no': '',
        'notes': 'Payment recorded with purchase',
      });
    }

    return purchaseId;
  });
}


Future<List<Map<String, dynamic>>> getAllPurchases() async {
  final db = await database;

  return await db.query(
    'purchases',
    orderBy: 'purchase_date DESC, id DESC',
  );
}


Future<Map<String, dynamic>> getPurchaseReport({
  required DateTime startDate,
  required DateTime endDate,
}) async {
  final db = await database;

  final start = DateTime(
    startDate.year,
    startDate.month,
    startDate.day,
  );

  final endExclusive = DateTime(
    endDate.year,
    endDate.month,
    endDate.day,
  ).add(const Duration(days: 1));

  final startString = start.toIso8601String();
  final endString = endExclusive.toIso8601String();

  // Overall purchase totals.
  final summaryResult = await db.rawQuery('''
    SELECT
      COUNT(*) AS total_purchases,
      COALESCE(SUM(subtotal), 0) AS taxable_amount,
      COALESCE(SUM(cgst), 0) AS total_cgst,
      COALESCE(SUM(sgst), 0) AS total_sgst,
      COALESCE(SUM(grand_total), 0) AS grand_total
    FROM purchases
    WHERE purchase_date >= ?
      AND purchase_date < ?
  ''', [startString, endString]);

  // Supplier-wise purchase totals.
  final supplierResult = await db.rawQuery('''
    SELECT
      supplier_id,
      supplier_name,
      COUNT(*) AS purchase_count,
      COALESCE(SUM(grand_total), 0) AS total_purchases
    FROM purchases
    WHERE purchase_date >= ?
      AND purchase_date < ?
    GROUP BY supplier_id, supplier_name
    ORDER BY total_purchases DESC
  ''', [startString, endString]);

  // Individual purchase records.
  final purchases = await db.rawQuery('''
    SELECT *
    FROM purchases
    WHERE purchase_date >= ?
      AND purchase_date < ?
    ORDER BY purchase_date DESC, id DESC
  ''', [startString, endString]);

  return {
    'summary': summaryResult.first,
    'suppliers': supplierResult,
    'purchases': purchases,
  };
}


Future<Map<String, dynamic>> getPaymentReport({
  required DateTime startDate,
  required DateTime endDate,
}) async {
  final db = await database;

  final start = DateTime(
    startDate.year,
    startDate.month,
    startDate.day,
  );

  final endExclusive = DateTime(
    endDate.year,
    endDate.month,
    endDate.day,
  ).add(const Duration(days: 1));

 final startString = start.toIso8601String();

  // Customer payments received against invoices.
  final customerReceipts = await db.rawQuery('''
    SELECT
      p.id,
      p.invoice_id,
      p.amount,
      p.payment_date,
      p.payment_mode,
      p.reference_no,
      p.notes,
      i.invoice_sequence,
      i.buyer_name,
      i.customer_phone
    FROM payments p
    INNER JOIN invoices i ON i.id = p.invoice_id
    WHERE p.payment_date >= ?
      AND p.payment_date < ?
    ORDER BY p.payment_date DESC, p.id DESC
  ''', [startString, endExclusive.toIso8601String()]);

  // Payments made to suppliers.
  final supplierPayments = await db.rawQuery('''
    SELECT
      sp.id,
      sp.supplier_id,
      sp.purchase_id,
      sp.amount,
      sp.payment_date,
      sp.payment_mode,
      sp.reference_no,
      sp.notes,
      s.supplier_name,
      p.supplier_invoice_no
    FROM supplier_payments sp
    INNER JOIN suppliers s ON s.id = sp.supplier_id
    LEFT JOIN purchases p ON p.id = sp.purchase_id
    WHERE sp.payment_date >= ?
      AND sp.payment_date < ?
    ORDER BY sp.payment_date DESC, sp.id DESC
  ''', [startString, endExclusive.toIso8601String()]);

  final receivedResult = await db.rawQuery('''
    SELECT COALESCE(SUM(amount), 0) AS total_received
    FROM payments
    WHERE payment_date >= ?
      AND payment_date < ?
  ''', [startString, endExclusive.toIso8601String()]);

  final paidResult = await db.rawQuery('''
    SELECT COALESCE(SUM(amount), 0) AS total_paid
    FROM supplier_payments
    WHERE payment_date >= ?
      AND payment_date < ?
  ''', [startString, endExclusive.toIso8601String()]);

  final totalReceived =
      (receivedResult.first['total_received'] as num).toDouble();

  final totalPaid =
      (paidResult.first['total_paid'] as num).toDouble();

  return {
    'total_received': totalReceived,
    'total_paid': totalPaid,
    'net_cash_movement': totalReceived - totalPaid,
    'customer_receipts': customerReceipts,
    'supplier_payments': supplierPayments,
  };
}


Future<Map<String, dynamic>?> getPurchaseWithItems(
  int purchaseId,
) async {
  final db = await database;

  final purchases = await db.query(
    'purchases',
    where: 'id = ?',
    whereArgs: [purchaseId],
  );

  if (purchases.isEmpty) return null;

  final items = await db.query(
    'purchase_items',
    where: 'purchase_id = ?',
    whereArgs: [purchaseId],
  );

  return {
    'purchase': purchases.first,
    'items': items,
  };
}



Future<int> deletePurchase(int purchaseId) async {
  final db = await database;

  return await db.transaction((txn) async {

    // Find stock movements created by this purchase.
    final movements = await txn.rawQuery('''
      SELECT product_id, SUM(quantity_change) AS purchase_quantity
      FROM stock_movements
      WHERE reference_type = 'PURCHASE'
        AND reference_id = ?
      GROUP BY product_id
    ''', [purchaseId]);

    // Check whether deleting this purchase would make stock negative.
    for (final movement in movements) {
      final productId = movement['product_id'] as int;
      final purchaseQuantity =
          (movement['purchase_quantity'] as num).toDouble();

      final stockResult = await txn.rawQuery('''
        SELECT p.opening_stock +
          COALESCE(SUM(sm.quantity_change), 0) AS current_stock
        FROM products p
        LEFT JOIN stock_movements sm
          ON sm.product_id = p.id
        WHERE p.id = ?
        GROUP BY p.id
      ''', [productId]);

      if (stockResult.isEmpty) continue;

      final currentStock =
          (stockResult.first['current_stock'] as num).toDouble();

      final remainingStock = currentStock - purchaseQuantity;

      if (remainingStock < -0.000001) {
        throw Exception(
          'Cannot delete this purchase. Some purchased stock '
          'has already been used. Adjust stock before deleting.',
        );
      }
    }

    // Remove stock movements belonging to this purchase.
    await txn.delete(
      'stock_movements',
      where: 'reference_type = ? AND reference_id = ?',
      whereArgs: ['PURCHASE', purchaseId],
    );

    // Delete purchase items.
    await txn.delete(
      'purchase_items',
      where: 'purchase_id = ?',
      whereArgs: [purchaseId],
    );

    // Delete purchase record.
    return await txn.delete(
      'purchases',
      where: 'id = ?',
      whereArgs: [purchaseId],
    );
  });
}

  // Add a new product to Product Master
  Future<int> addProduct({
    required String productName,
    String hsn = '',
    required String unit,
    double openingStock = 0,
    double lowStockLimit = 0,
  }) async {
    final db = await database;

    if (productName.trim().isEmpty) {
      throw Exception('Please enter product name.');
    }

    if (unit.trim().isEmpty) {
      throw Exception('Please enter product unit.');
    }

    if (openingStock < 0 || lowStockLimit < 0) {
      throw Exception('Stock values cannot be negative.');
    }

    return await db.insert('products', {
      'product_name': productName.trim(),
      'hsn': hsn.trim(),
      'unit': unit.trim(),
      'opening_stock': openingStock,
      'low_stock_limit': lowStockLimit,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateProductUnit({
  required int productId,
  required String unit,
}) async {
  final db = await database;

  if (unit.trim().isEmpty) {
    throw Exception('Unit cannot be empty');
  }

  return await db.update(
    'products',
    {'unit': unit.trim()},
    where: 'id = ?',
    whereArgs: [productId],
  );
}

  // Get all products with their current stock
  Future<List<Map<String, dynamic>>> getAllProductsWithStock() async {
    final db = await database;

    return await db.rawQuery('''
      SELECT
        p.id,
        p.product_name,
        p.hsn,
        p.unit,
        p.opening_stock,
        p.low_stock_limit,
        p.created_at,
        (
          p.opening_stock +
          COALESCE(SUM(sm.quantity_change), 0)
        ) AS current_stock
      FROM products p
      LEFT JOIN stock_movements sm
        ON p.id = sm.product_id
      GROUP BY p.id
      ORDER BY p.product_name ASC
    ''');
  }
// debug code added
  Future<void> debugProductData() async {
  final db = await database;

  final result = await db.rawQuery('''
    SELECT id, product_name, hsn, unit
    FROM products
  ''');

  for (final product in result) {
    debugPrint('PRODUCT DATA: $product');
  }
}

  // Get current stock of one product
  Future<double> getCurrentStock(int productId) async {
    final db = await database;

    final result = await db.rawQuery('''
      SELECT
        p.opening_stock +
        COALESCE(SUM(sm.quantity_change), 0) AS current_stock
      FROM products p
      LEFT JOIN stock_movements sm
        ON p.id = sm.product_id
      WHERE p.id = ?
      GROUP BY p.id
    ''', [productId]);

    if (result.isEmpty) return 0;

    return (result.first['current_stock'] as num).toDouble();
  }

  // Add stock movement (IN, OUT or ADJUSTMENT)
  Future<int> addStockMovement({
    required int productId,
    required String movementType,
    required double quantityChange,
    DateTime? movementDate,
    String referenceType = 'MANUAL',
    int? referenceId,
    String notes = '',
  }) async {
    final db = await database;

    final type = movementType.trim().toUpperCase();

    if (!['IN', 'OUT', 'ADJUSTMENT'].contains(type)) {
      throw Exception('Invalid stock movement type.');
    }

    if (quantityChange == 0) {
      throw Exception('Quantity must be greater than zero.');
    }

    if (type == 'IN' && quantityChange < 0) {
      throw Exception('Stock IN quantity must be positive.');
    }

    if (type == 'OUT' && quantityChange > 0) {
      throw Exception('Stock OUT quantity must be negative.');
    }

    return await db.transaction((txn) async {
      final products = await txn.query(
        'products',
        columns: ['id', 'opening_stock'],
        where: 'id = ?',
        whereArgs: [productId],
      );

      if (products.isEmpty) {
        throw Exception('Product not found.');
      }

      final currentResult = await txn.rawQuery('''
        SELECT
          p.opening_stock +
          COALESCE(SUM(sm.quantity_change), 0) AS current_stock
        FROM products p
        LEFT JOIN stock_movements sm
          ON p.id = sm.product_id
        WHERE p.id = ?
        GROUP BY p.id
      ''', [productId]);

      final currentStock =
          (currentResult.first['current_stock'] as num).toDouble();

      if (currentStock + quantityChange < -0.001) {
        throw Exception(
          'Insufficient stock. Available stock: '
          '${currentStock.toStringAsFixed(2)}',
        );
      }

      return await txn.insert('stock_movements', {
        'product_id': productId,
        'movement_type': type,
        'quantity_change': quantityChange,
        'movement_date':
            (movementDate ?? DateTime.now()).toIso8601String(),
        'reference_type': referenceType,
        'reference_id': referenceId,
        'notes': notes.trim(),
      });
    });
  }

  // Get stock movement history for a product
  Future<List<Map<String, dynamic>>> getStockHistory(
    int productId,
  ) async {
    final db = await database;

    return await db.query(
      'stock_movements',
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'movement_date DESC, id DESC',
    );
  }

  // Add a new supplier
Future<int> addSupplier({
  required String supplierName,
  String phone = '',
  String email = '',
  String address = '',
  String gstin = '',
}) async {
  final db = await database;

  if (supplierName.trim().isEmpty) {
    throw Exception('Supplier name cannot be empty');
  }

  return await db.insert('suppliers', {
    'supplier_name': supplierName.trim(),
    'phone': phone.trim(),
    'email': email.trim(),
    'address': address.trim(),
    'gstin': gstin.trim(),
    'created_at': DateTime.now().toIso8601String(),
  });
}

// Get all suppliers
Future<List<Map<String, dynamic>>> getAllSuppliers() async {
  final db = await database;

  return await db.query(
    'suppliers',
    orderBy: 'supplier_name ASC',
  );
}


Future<int> updateSupplier({
  required int supplierId,
  required String supplierName,
  String phone = '',
  String email = '',
  String address = '',
  String gstin = '',
}) async {
  final db = await database;

  if (supplierName.trim().isEmpty) {
    throw Exception('Supplier name cannot be empty.');
  }

  return await db.update(
    'suppliers',
    {
      'supplier_name': supplierName.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'address': address.trim(),
      'gstin': gstin.trim(),
    },
    where: 'id = ?',
    whereArgs: [supplierId],
  );
}

Future<int> deleteSupplier(int supplierId) async {
  final db = await database;

  final purchases = await db.query(
    'purchases',
    columns: ['id'],
    where: 'supplier_id = ?',
    whereArgs: [supplierId],
    limit: 1,
  );

  final payments = await db.query(
    'supplier_payments',
    columns: ['id'],
    where: 'supplier_id = ?',
    whereArgs: [supplierId],
    limit: 1,
  );

  if (purchases.isNotEmpty || payments.isNotEmpty) {
    throw Exception(
      'Cannot delete this supplier because purchase or payment history exists.',
    );
  }

  return await db.delete(
    'suppliers',
    where: 'id = ?',
    whereArgs: [supplierId],
  );
}


Future<List<Map<String, dynamic>>> getSupplierSummaries() async {
  final db = await database;

  return await db.rawQuery('''
    SELECT
      s.*,

      COALESCE((
        SELECT SUM(p.grand_total)
        FROM purchases p
        WHERE p.supplier_id = s.id
      ), 0) AS total_purchases,

      COALESCE((
        SELECT SUM(sp.amount)
        FROM supplier_payments sp
        WHERE sp.supplier_id = s.id
      ), 0) AS total_paid,

      COALESCE((
        SELECT SUM(p.grand_total)
        FROM purchases p
        WHERE p.supplier_id = s.id
      ), 0)
      -
      COALESCE((
        SELECT SUM(sp.amount)
        FROM supplier_payments sp
        WHERE sp.supplier_id = s.id
      ), 0) AS outstanding_balance

    FROM suppliers s
    ORDER BY s.supplier_name ASC
  ''');
}

Future<List<Map<String, dynamic>>> getSupplierPurchases(
  int supplierId,
) async {
  final db = await database;

  return await db.query(
    'purchases',
    where: 'supplier_id = ?',
    whereArgs: [supplierId],
    orderBy: 'purchase_date DESC, id DESC',
  );
}

Future<List<Map<String, dynamic>>> getSupplierPayments(
  int supplierId,
) async {
  final db = await database;

  return await db.query(
    'supplier_payments',
    where: 'supplier_id = ?',
    whereArgs: [supplierId],
    orderBy: 'payment_date DESC, id DESC',
  );
}

Future<int> addSupplierPayment({
  required int supplierId,
  required double amount,
  required DateTime paymentDate,
  required String paymentMode,
  String referenceNo = '',
  String notes = '',
}) async {
  final db = await database;

  if (amount <= 0) {
    throw Exception('Payment must be greater than zero.');
  }

  return await db.transaction((txn) async {
    final supplier = await txn.query(
      'suppliers',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [supplierId],
    );

    if (supplier.isEmpty) {
      throw Exception('Supplier not found.');
    }

    final result = await txn.rawQuery('''
      SELECT
        COALESCE((
          SELECT SUM(grand_total)
          FROM purchases
          WHERE supplier_id = ?
        ), 0)
        -
        COALESCE((
          SELECT SUM(amount)
          FROM supplier_payments
          WHERE supplier_id = ?
        ), 0) AS outstanding
    ''', [supplierId, supplierId]);

    final outstanding =
        (result.first['outstanding'] as num).toDouble();

    if (amount > outstanding + 0.001) {
      throw Exception(
        'Payment exceeds outstanding balance of '
        '₹${outstanding.toStringAsFixed(2)}',
      );
    }

    return await txn.insert('supplier_payments', {
      'supplier_id': supplierId,
      'purchase_id': null,
      'amount': amount,
      'payment_date': paymentDate.toIso8601String(),
      'payment_mode': paymentMode,
      'reference_no': referenceNo.trim(),
      'notes': notes.trim(),
    });
  });
}

}