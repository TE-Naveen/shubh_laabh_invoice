
import 'package:flutter/material.dart';
import 'database/database_helper.dart';

class CustomerHistoryScreen extends StatefulWidget {
  const CustomerHistoryScreen({super.key});

  @override
  State<CustomerHistoryScreen> createState() =>
      _CustomerHistoryScreenState();
}

class _CustomerHistoryScreenState
    extends State<CustomerHistoryScreen> {
  final TextEditingController _phoneController =
      TextEditingController();

  Map<String, dynamic>? _customer;
  List<Map<String, dynamic>> _invoices = [];
  bool _searched = false;
  bool _loading = false;

  Future<void> _search() async {
    final phone = _phoneController.text.trim();

    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter phone number')),
      );
      return;
    }

    setState(() {
      _loading = true;
      _searched = false;
    });

    try {
      final customer = await DatabaseHelper.instance
          .findCustomerByPhone(phone);

      final invoices = await DatabaseHelper.instance
          .getInvoicesByPhone(phone);

      if (!mounted) return;

      setState(() {
        _customer = customer;
        _invoices = invoices;
        _searched = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Search failed: $e')),
      );
    }
  }

  Future<void> _viewInvoice(int id) async {
    final data = await DatabaseHelper.instance
        .getInvoiceWithItems(id);

    if (!mounted || data == null) return;

    final invoice = data['invoice'] as Map<String, dynamic>;
    final items = data['items'] as List<Map<String, dynamic>>;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            'Invoice ${invoice['invoice_sequence']}',
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Customer: ${invoice['buyer_name'] ?? ''}'),
                  Text('Phone: ${invoice['buyer_phone'] ?? ''}'),
                  Text('Date: ${invoice['invoice_date'] ?? ''}'),
                  const Divider(),
                  const Text(
                    'Items',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  ...items.map((item) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item['description'] ?? ''),
                          Text('HSN: ${item['hsn'] ?? ''}'),
                          Text('Quantity: ${item['qty'] ?? 0}'),
                          Text(
                            'Amount: Rs. ${((item['total_amount'] as num?) ?? 0).toStringAsFixed(2)}',
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(),
                  Text(
                    'Subtotal: Rs. ${((invoice['subtotal'] as num?) ?? 0).toStringAsFixed(2)}',
                  ),
                  Text(
                    'CGST: Rs. ${((invoice['cgst'] as num?) ?? 0).toStringAsFixed(2)}',
                  ),
                  Text(
                    'SGST: Rs. ${((invoice['sgst'] as num?) ?? 0).toStringAsFixed(2)}',
                  ),
                  Text(
                    'Grand Total: Rs. ${((invoice['grand_total'] as num?) ?? 0).toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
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

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Bill History'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Customer Phone Number',
                hintText: 'Enter registered phone number',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: _search,
                  icon: const Icon(Icons.search),
                ),
              ),
              onSubmitted: (_) => _search(),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _search,
                icon: const Icon(Icons.search),
                label: const Text('Search Customer'),
              ),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const CircularProgressIndicator(),

            if (_searched && _customer == null)
              const Text('Customer not found'),

            if (_searched && _customer != null) ...[
              Card(
                child: ListTile(
                  title: Text(_customer!['name'] ?? ''),
                  subtitle: Text(
                    'Phone: ${_customer!['phone']}\n'
                    'Address: ${_customer!['address'] ?? ''}',
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Previous Bills (${_invoices.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (_invoices.isEmpty)
                const Text('No invoices found for this customer'),

              Expanded(
                child: ListView.builder(
                  itemCount: _invoices.length,
                  itemBuilder: (context, index) {
                    final invoice = _invoices[index];

                    final amount =
                        (invoice['grand_total'] as num?) ?? 0;

                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.receipt_long),
                        title: Text(
                          'Invoice ${invoice['invoice_sequence']}',
                        ),
                        subtitle: Text(
                          'Date: ${invoice['invoice_date']}\n'
                          'Amount: Rs. ${amount.toStringAsFixed(2)}',
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios),
                        onTap: () => _viewInvoice(
                          invoice['id'] as int,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}