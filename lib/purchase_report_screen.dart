
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database/database_helper.dart';

class PurchaseReportScreen extends StatefulWidget {
  const PurchaseReportScreen({super.key});

  @override
  State<PurchaseReportScreen> createState() =>
      _PurchaseReportScreenState();
}

class _PurchaseReportScreenState extends State<PurchaseReportScreen> {
  DateTime _startDate =
      DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _endDate = DateTime.now();

  Map<String, dynamic>? _report;
  bool _isLoading = true;

  final _currencyFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  String _money(dynamic value) {
    return _currencyFormat.format(
      (value as num?)?.toDouble() ?? 0,
    );
  }

  String _date(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final result =
          await DatabaseHelper.instance.getPurchaseReport(
        startDate: _startDate,
        endDate: _endDate,
      );

      if (!mounted) return;

      setState(() {
        _report = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading report: $e')),
      );
    }
  }

  Future<void> _selectStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: _endDate,
    );

    if (picked == null) return;

    setState(() {
      _startDate = picked;
    });

    await _loadReport();
  }

  Future<void> _selectEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );

    if (picked == null) return;

    setState(() {
      _endDate = picked;
    });

    await _loadReport();
  }

  void _setThisMonth() {
    final now = DateTime.now();

    setState(() {
      _startDate = DateTime(now.year, now.month, 1);
      _endDate = now;
    });

    _loadReport();
  }

  void _setThisYear() {
    final now = DateTime.now();

    setState(() {
      _startDate = DateTime(now.year, 1, 1);
      _endDate = now;
    });

    _loadReport();
  }

  Future<void> _showPurchaseDetails(int purchaseId) async {
    try {
      final result = await DatabaseHelper.instance
          .getPurchaseWithItems(purchaseId);

      if (!mounted || result == null) return;

      final purchase =
          result['purchase'] as Map<String, dynamic>;
      final items =
          result['items'] as List<Map<String, dynamic>>;

      showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text('Purchase Details'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Supplier: ${purchase['supplier_name'] ?? ''}',
                    ),
                    Text(
                      'Invoice No: ${purchase['supplier_invoice_no'] ?? '-'}',
                    ),
                    Text(
                      'Date: ${purchase['purchase_date'] ?? ''}',
                    ),
                    const Divider(),
                    const Text(
                      'Purchased Items',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    ...items.map((item) {
                      final quantity =
                          (item['quantity'] as num?)?.toDouble() ?? 0;

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          item['product_name']?.toString() ?? '',
                        ),
                        subtitle: Text(
                          'Qty: ${quantity.toString()} '
                          '${item['unit'] ?? ''} | '
                          'Rate: ${_money(item['rate'])}',
                        ),
                        trailing: Text(
                          _money(item['total_amount']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    }),
                    const Divider(),
                    Text('Subtotal: ${_money(purchase['subtotal'])}'),
                    Text('CGST: ${_money(purchase['cgst'])}'),
                    Text('SGST: ${_money(purchase['sgst'])}'),
                    const SizedBox(height: 6),
                    Text(
                      'Grand Total: ${_money(purchase['grand_total'])}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading purchase: $e')),
      );
    }
  }

  Widget _summaryCard(String title, dynamic amount, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: Colors.blue, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _money(amount),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary =
        _report?['summary'] as Map<String, dynamic>? ?? {};

    final suppliers =
        _report?['suppliers'] as List<Map<String, dynamic>>? ?? [];

    final purchases =
        _report?['purchases'] as List<Map<String, dynamic>>? ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchase Report'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadReport,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Date Filter',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: _setThisMonth,
                        child: const Text('This Month'),
                      ),
                      OutlinedButton(
                        onPressed: _setThisYear,
                        child: const Text('This Year'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _selectStartDate,
                          icon: const Icon(Icons.calendar_today),
                          label: Text('From: ${_date(_startDate)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _selectEndDate,
                          icon: const Icon(Icons.calendar_today),
                          label: Text('To: ${_date(_endDate)}'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Purchase Summary',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  _summaryCard(
                    'Taxable Amount',
                    summary['taxable_amount'],
                    Icons.receipt_long,
                  ),
                  _summaryCard(
                    'CGST',
                    summary['total_cgst'],
                    Icons.account_balance,
                  ),
                  _summaryCard(
                    'SGST',
                    summary['total_sgst'],
                    Icons.account_balance,
                  ),
                  _summaryCard(
                    'Grand Total',
                    summary['grand_total'],
                    Icons.currency_rupee,
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.shopping_bag),
                      title: const Text('Number of Purchases'),
                      trailing: Text(
                        '${summary['total_purchases'] ?? 0}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Supplier-wise Summary',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  if (suppliers.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No supplier purchases in this period.'),
                      ),
                    ),
                  ...suppliers.map((supplier) {
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.business),
                        title: Text(
                          supplier['supplier_name']?.toString() ?? '',
                        ),
                        subtitle: Text(
                          'Purchases: ${supplier['purchase_count'] ?? 0}',
                        ),
                        trailing: Text(
                          _money(supplier['total_purchases']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 20),
                  const Text(
                    'Purchase Transactions',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  if (purchases.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No purchases found for this period.'),
                      ),
                    ),
                  ...purchases.map((purchase) {
                    final date = DateTime.tryParse(
                      purchase['purchase_date']?.toString() ?? '',
                    );

                    return Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.shopping_cart,
                          color: Colors.green,
                        ),
                        title: Text(
                          purchase['supplier_name']?.toString() ?? '',
                        ),
                        subtitle: Text(
                          'Invoice: ${purchase['supplier_invoice_no'] ?? '-'}\n'
                          'Date: ${date == null ? '-' : _date(date)}',
                        ),
                        isThreeLine: true,
                        trailing: Text(
                          _money(purchase['grand_total']),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: () => _showPurchaseDetails(
                          purchase['id'] as int,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}