
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'database/database_helper.dart';

class PaymentReportScreen extends StatefulWidget {
  const PaymentReportScreen({super.key});

  @override
  State<PaymentReportScreen> createState() =>
      _PaymentReportScreenState();
}

class _PaymentReportScreenState extends State<PaymentReportScreen> {
  DateTime _startDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );

  DateTime _endDate = DateTime.now();

  Map<String, dynamic>? _report;
  bool _isLoading = true;

  final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  final DateFormat _dateFormat = DateFormat('dd-MM-yyyy');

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
      final result = await DatabaseHelper.instance.getPaymentReport(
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
        SnackBar(content: Text('Could not load payment report: $e')),
      );
    }
  }

  Future<void> _selectStartDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: _endDate,
    );

    if (selected != null) {
      setState(() {
        _startDate = selected;
      });
      _loadReport();
    }
  }

  Future<void> _selectEndDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2100),
    );

    if (selected != null) {
      setState(() {
        _endDate = selected;
      });
      _loadReport();
    }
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

  String _money(dynamic value) {
    return _currency.format(
      value is num ? value : double.tryParse('$value') ?? 0,
    );
  }

  String _formatDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null ? '-' : _dateFormat.format(date);
  }

  List<Map<String, dynamic>> _maps(dynamic value) {
    if (value is! List) return [];

    return value
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Widget _summaryCard(
    String title,
    dynamic amount,
    IconData icon,
    Color color,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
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
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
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

  Widget _sectionTitle(String title, int count) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Chip(label: Text('$count')),
        ],
      ),
    );
  }

  Widget _transactionCard({
    required String title,
    required String subtitle,
    required String date,
    required String mode,
    required dynamic amount,
    required Color color,
  }) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(Icons.currency_rupee, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('$subtitle\n$date • $mode'),
        isThreeLine: true,
        trailing: Text(
          _money(amount),
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customerReceipts = _maps(_report?['customer_receipts']);
    final supplierPayments = _maps(_report?['supplier_payments']);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Payment Report'),
        actions: [
          IconButton(
            onPressed: _loadReport,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadReport,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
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
                          icon: const Icon(Icons.calendar_month),
                          label: Text(_dateFormat.format(_startDate)),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text('to'),
                      ),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _selectEndDate,
                          icon: const Icon(Icons.calendar_month),
                          label: Text(_dateFormat.format(_endDate)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  _summaryCard(
                    'Customer Receipts',
                    _report?['total_received'] ?? 0,
                    Icons.call_received,
                    Colors.green,
                  ),
                  _summaryCard(
                    'Supplier Payments',
                    _report?['total_paid'] ?? 0,
                    Icons.call_made,
                    Colors.red,
                  ),
                  _summaryCard(
                    'Net Cash Movement',
                    _report?['net_cash_movement'] ?? 0,
                    Icons.account_balance_wallet,
                    Colors.blue,
                  ),

                  _sectionTitle(
                    'Customer Receipts',
                    customerReceipts.length,
                  ),

                  if (customerReceipts.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No customer receipts in this period.'),
                      ),
                    ),

                  ...customerReceipts.map((payment) {
                    final invoiceNo =
                        payment['invoice_sequence']?.toString() ?? '-';
                    final customer =
                        payment['buyer_name']?.toString().trim();

                    return _transactionCard(
                      title: (customer == null || customer.isEmpty)
                          ? 'Customer'
                          : customer,
                      subtitle: 'Invoice #$invoiceNo',
                      date: _formatDate(payment['payment_date']),
                      mode: payment['payment_mode']?.toString() ?? '-',
                      amount: payment['amount'],
                      color: Colors.green,
                    );
                  }),

                  _sectionTitle(
                    'Supplier Payments',
                    supplierPayments.length,
                  ),

                  if (supplierPayments.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No supplier payments in this period.'),
                      ),
                    ),

                  ...supplierPayments.map((payment) {
                    final supplier =
                        payment['supplier_name']?.toString() ?? 'Supplier';
                    final supplierInvoice =
                        payment['supplier_invoice_no']?.toString();

                    return _transactionCard(
                      title: supplier,
                      subtitle: (supplierInvoice == null ||
                              supplierInvoice.isEmpty)
                          ? 'Supplier payment'
                          : 'Supplier Invoice: $supplierInvoice',
                      date: _formatDate(payment['payment_date']),
                      mode: payment['payment_mode']?.toString() ?? '-',
                      amount: payment['amount'],
                      color: Colors.red,
                    );
                  }),

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }
}