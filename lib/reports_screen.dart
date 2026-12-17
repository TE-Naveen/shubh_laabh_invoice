
import 'package:flutter/material.dart';
import 'purchase_report_screen.dart';
import 'payment_report_screen.dart';
import 'expense_report_screen.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  final List<Map<String, dynamic>> reports = const [
    {
      'title': 'Sales Report',
      'subtitle': 'View invoice-wise sales and GST details',
      'icon': Icons.point_of_sale,
    },
    {
      'title': 'Purchase Report',
      'subtitle': 'View supplier-wise purchase details',
      'icon': Icons.shopping_cart,
    },
    {
      'title': 'Payment Report',
      'subtitle': 'View customer receipts and supplier payments',
      'icon': Icons.payments,
    },
    {
      'title': 'Expense Report',
      'subtitle': 'View expenses and category-wise totals',
      'icon': Icons.money_off,
    },
    {
      'title': 'Profit & Loss Report',
      'subtitle': 'View sales, purchases, expenses and profit',
      'icon': Icons.analytics,
    },
    {
      'title': 'Stock Report',
      'subtitle': 'View available inventory and stock value',
      'icon': Icons.inventory,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: reports.length,
        itemBuilder: (context, index) {
          final report = reports[index];

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            elevation: 2,
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: CircleAvatar(
                backgroundColor: Colors.blue.shade50,
                child: Icon(
                  report['icon'] as IconData,
                  color: Colors.blue,
                ),
              ),
              title: Text(
                report['title'] as String,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(report['subtitle'] as String),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                if (report['title'] == 'Purchase Report') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PurchaseReportScreen(),
                    ),
                  );
                } else if (report['title'] == 'Payment Report') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PaymentReportScreen(),
                    ),
                  );
                } else if (report['title'] == 'Expense Report') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ExpenseReportScreen(),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${report['title']} will be implemented next.',
                      ),
                    ),
                  );
                }
              },
            ),
          );
        },
      ),
    );
  }
}