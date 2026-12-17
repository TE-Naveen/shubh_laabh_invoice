
import 'package:flutter/material.dart';

import 'main.dart';
import 'dashboard_screen.dart';
import 'purchase_screen.dart';
import 'expense_screen.dart';
import 'profit_loss_screen.dart';
import 'sales_report_screen.dart';
import 'customer_history_screen.dart';
import 'backup_restore_screen.dart';
import 'inventory_screen.dart';
import 'supplier_screen.dart';
import 'reports_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openScreen(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SHUBH LAABH'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Business Management',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Manage your business activities',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),

            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                _menuCard(
                  context,
                  'Create Invoice',
                  Icons.receipt_long,
                  Colors.blue,
                  () => _openScreen(
                    context,
                    const InvoiceFormScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Purchase Management',
                  Icons.shopping_cart,
                  Colors.green,
                  () => _openScreen(
                    context,
                    const PurchaseScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Supplier Management',
                  Icons.business,
                  Colors.cyan,
                  () => _openScreen(
                    context,
                    const SupplierScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Inventory Management',
                  Icons.inventory_2,
                  Colors.brown,
                  () => _openScreen(
                    context,
                    const InventoryScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Expense Management',
                  Icons.money_off,
                  Colors.orange,
                  () => _openScreen(
                    context,
                    const ExpenseScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Profit & Loss',
                  Icons.account_balance_wallet,
                  Colors.purple,
                  () => _openScreen(
                    context,
                    const ProfitLossScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Business Dashboard',
                  Icons.dashboard,
                  Colors.teal,
                  () => _openScreen(
                    context,
                    const DashboardScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Sales Reports',
                  Icons.bar_chart,
                  Colors.indigo,
                  () => _openScreen(
                    context,
                    const SalesReportScreen(),
                  ),
                ),
                _menuCard(
                context,
                'Business Reports',
                Icons.assessment,
                Colors.deepPurple,
                () => _openScreen(
                  context,
                  const ReportsScreen(),
                ),
              ),
                _menuCard(
                  context,
                  'Customer History',
                  Icons.people,
                  Colors.deepOrange,
                  () => _openScreen(
                    context,
                    const CustomerHistoryScreen(),
                  ),
                ),
                _menuCard(
                  context,
                  'Backup & Restore',
                  Icons.backup,
                  Colors.blueGrey,
                  () => _openScreen(
                    context,
                    const BackupRestoreScreen(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuCard(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return Card(
      elevation: 3,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 38, color: color),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}