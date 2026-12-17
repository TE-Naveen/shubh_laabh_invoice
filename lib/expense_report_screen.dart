
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'database/database_helper.dart';

class ExpenseReportScreen extends StatefulWidget {
  const ExpenseReportScreen({super.key});

  @override
  State<ExpenseReportScreen> createState() =>
      _ExpenseReportScreenState();
}

class _ExpenseReportScreenState extends State<ExpenseReportScreen> {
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
      final result = await DatabaseHelper.instance.getExpenseReport(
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
        SnackBar(content: Text('Could not load expense report: $e')),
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
    final amount = value is num
        ? value.toDouble()
        : double.tryParse('$value') ?? 0;

    return _currency.format(amount);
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

  Widget _summaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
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
                    value,
                    style: const TextStyle(
                      fontSize: 19,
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

  void _showExpenseDetails(Map<String, dynamic> expense) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            expense['category']?.toString() ?? 'Expense Details',
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _detailRow(
                  'Date',
                  _formatDate(expense['expense_date']),
                ),
                _detailRow(
                  'Amount',
                  _money(expense['amount']),
                ),
                _detailRow(
                  'Payment Mode',
                  expense['payment_mode']?.toString() ?? '-',
                ),
                _detailRow(
                  'Reference No.',
                  expense['reference_no']?.toString() ?? '-',
                ),
                _detailRow(
                  'Description',
                  expense['description']?.toString() ?? '-',
                ),
                _detailRow(
                  'Notes',
                  expense['notes']?.toString() ?? '-',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(value),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _report?['summary'] as Map? ?? {};
    final categories = _maps(_report?['categories']);
    final transactions = _maps(_report?['transactions']);

    final totalExpenses = summary['total_expenses'] ?? 0;
    final totalEntries = summary['total_entries'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Report'),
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
                    title: 'Total Expenses',
                    value: _money(totalExpenses),
                    icon: Icons.money_off,
                    color: Colors.red,
                  ),
                  _summaryCard(
                    title: 'Number of Entries',
                    value: '$totalEntries',
                    icon: Icons.receipt_long,
                    color: Colors.blue,
                  ),

                  _sectionTitle(
                    'Category-wise Expenses',
                    categories.length,
                  ),

                  if (categories.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'No expenses found in this period.',
                        ),
                      ),
                    ),

                  ...categories.map((category) {
                    final name =
                        category['category']?.toString() ?? 'Other';
                    final amount = category['total_amount'] ?? 0;
                    final count = category['entry_count'] ?? 0;

                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.category),
                        ),
                        title: Text(name),
                        subtitle: Text('$count entries'),
                        trailing: Text(
                          _money(amount),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red,
                          ),
                        ),
                      ),
                    );
                  }),

                  _sectionTitle(
                    'Expense Transactions',
                    transactions.length,
                  ),

                  if (transactions.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No expense transactions found.'),
                      ),
                    ),

                  ...transactions.map((expense) {
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.receipt),
                        ),
                        title: Text(
                          expense['category']?.toString() ?? 'Expense',
                        ),
                        subtitle: Text(
                          '${_formatDate(expense['expense_date'])}\n'
                          '${expense['description'] ?? ''}\n'
                          'Mode: ${expense['payment_mode'] ?? '-'}',
                        ),
                        isThreeLine: true,
                        trailing: Text(
                          _money(expense['amount']),
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        onTap: () => _showExpenseDetails(expense),
                      ),
                    );
                  }),

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }
}