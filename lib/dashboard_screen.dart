
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'database/database_helper.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _recentInvoices = [];
  List<Map<String, dynamic>> _monthlySales = [];

  bool _isLoading = true;
  String? _error;

  final NumberFormat _currencyFormat =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final summary =
          await DatabaseHelper.instance.getDashboardSummary();

      final invoices =
          await DatabaseHelper.instance.getRecentInvoices(limit: 5);

          final monthlySales =
    await DatabaseHelper.instance.getMonthlySales();

      if (!mounted) return;

      setState(() {
        _summary = summary;
        _recentInvoices = invoices;
        _isLoading = false;
        _monthlySales = monthlySales;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _formatCurrency(dynamic value) {
    final amount = (value as num?)?.toDouble() ?? 0;
    return _currencyFormat.format(amount);
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';

    try {
      final date = DateTime.parse(value.toString());
      return DateFormat('dd MMM yyyy').format(date);
    } catch (_) {
      return value.toString();
    }
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 6),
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
    );
  }

  Widget _buildRecentInvoices() {
    if (_recentInvoices.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: Text('No invoices found'),
        ),
      );
    }

    return Column(
      children: _recentInvoices.map((invoice) {
        final invoiceNumber =
            invoice['invoice_sequence'] ?? invoice['id'] ?? '';

        final buyerName =
            invoice['buyer_name']?.toString() ?? 'Unknown Customer';

        final amount = invoice['grand_total'] ?? 0;

        final date = _formatDate(invoice['invoice_date']);

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const CircleAvatar(
              child: Icon(Icons.receipt_long),
            ),
            title: Text(
              buyerName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text('Invoice #$invoiceNumber\n$date'),
            isThreeLine: true,
            trailing: Text(
              _formatCurrency(amount),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }


Widget _buildMonthlySalesChart() {
  final maxSales = _monthlySales.fold<double>(
    0,
    (max, item) {
      final total = (item['total'] as num).toDouble();
      return total > max ? total : max;
    },
  );

  return Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Monthly Sales',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),

          if (_monthlySales.isEmpty)
            const Center(child: Text('No sales data available'))
          else
            ..._monthlySales.map((item) {
              final month = item['month'].toString();
              final total = (item['total'] as num).toDouble();

              final date = DateTime(
                int.parse(month.substring(0, 4)),
                int.parse(month.substring(5, 7)),
              );

              final monthName = DateFormat('MMM yy').format(date);

              final progress = maxSales > 0
                  ? total / maxSales
                  : 0.0;

              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Text(monthName),
                        Text(
                          _formatCurrency(total),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 12,
                        backgroundColor: Colors.grey.shade200,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Business Dashboard'),
        actions: [
          IconButton(
            onPressed: _loadDashboard,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 45,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 12),
                        Text(_error!),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadDashboard,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadDashboard,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Business Overview',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),

                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.25,
                        children: [
                          _buildSummaryCard(
                            title: 'Total Sales',
                            value: _formatCurrency(
                              _summary['total_sales'],
                            ),
                            icon: Icons.currency_rupee,
                            color: Colors.green,
                          ),
                          _buildSummaryCard(
                            title: 'Total Invoices',
                            value: '${_summary['total_invoices'] ?? 0}',
                            icon: Icons.receipt_long,
                            color: Colors.blue,
                          ),
                          _buildSummaryCard(
                            title: 'Pending Payments',
                            value: _formatCurrency(
                              _summary['pending_amount'],
                            ),
                            icon: Icons.account_balance_wallet,
                            color: Colors.orange,
                          ),
                          _buildSummaryCard(
                            title: 'Total Customers',
                            value: '${_summary['total_customers'] ?? 0}',
                            icon: Icons.people,
                            color: Colors.purple,
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      const Text(
                        'Payment Overview',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              _paymentRow(
                                'Total Sales',
                                _formatCurrency(
                                  _summary['total_sales'],
                                ),
                              ),
                              const Divider(),
                              _paymentRow(
                                'Amount Received',
                                _formatCurrency(
                                  _summary['total_paid'],
                                ),
                                color: Colors.green,
                              ),
                              const Divider(),
                              _paymentRow(
                                'Outstanding Amount',
                                _formatCurrency(
                                  _summary['pending_amount'],
                                ),
                                color: Colors.orange,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                      const SizedBox(height: 24),

                      _buildMonthlySalesChart(),

                      const SizedBox(height: 24),
                      const Text(
                        'Recent Invoices',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      _buildRecentInvoices(),
                    ],
                  ),
                ),
    );
  }

  Widget _paymentRow(
    String title,
    String amount, {
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title),
          Text(
            amount,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}