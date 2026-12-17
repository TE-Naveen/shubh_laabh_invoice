
import 'package:flutter/material.dart';
import 'database/database_helper.dart';
import 'package:intl/intl.dart';

class SupplierScreen extends StatefulWidget {
  const SupplierScreen({super.key});

  @override
  State<SupplierScreen> createState() => _SupplierScreenState();
}

class _SupplierScreenState extends State<SupplierScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _gstinController = TextEditingController();

  List<Map<String, dynamic>> _suppliers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _gstinController.dispose();
    super.dispose();
  }

  Future<void> _loadSuppliers() async {
    try {
      final suppliers =
          await DatabaseHelper.instance.getSupplierSummaries();

      if (!mounted) return;

      setState(() {
        _suppliers = suppliers;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load suppliers: $e')),
      );
    }
  }

  Future<void> _addSupplier() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      await DatabaseHelper.instance.addSupplier(
        supplierName: _nameController.text,
        phone: _phoneController.text,
        email: _emailController.text,
        address: _addressController.text,
        gstin: _gstinController.text,
      );

      _clearForm();
      await _loadSuppliers();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Supplier added successfully.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _clearForm() {
    _nameController.clear();
    _phoneController.clear();
    _emailController.clear();
    _addressController.clear();
    _gstinController.clear();
  }

  Future<void> _editSupplier(
    Map<String, dynamic> supplier,
  ) async {
    final name = TextEditingController(
      text: supplier['supplier_name']?.toString() ?? '',
    );
    final phone = TextEditingController(
      text: supplier['phone']?.toString() ?? '',
    );
    final email = TextEditingController(
      text: supplier['email']?.toString() ?? '',
    );
    final address = TextEditingController(
      text: supplier['address']?.toString() ?? '',
    );
    final gstin = TextEditingController(
      text: supplier['gstin']?.toString() ?? '',
    );

    final formKey = GlobalKey<FormState>();

    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit Supplier'),
          content: SizedBox(
            width: double.maxFinite,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _dialogField(name, 'Supplier Name', required: true),
                    _dialogField(phone, 'Phone'),
                    _dialogField(email, 'Email'),
                    _dialogField(address, 'Address'),
                    _dialogField(gstin, 'GSTIN'),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (save == true) {
      try {
        await DatabaseHelper.instance.updateSupplier(
          supplierId: supplier['id'] as int,
          supplierName: name.text,
          phone: phone.text,
          email: email.text,
          address: address.text,
          gstin: gstin.text,
        );

        await _loadSuppliers();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Supplier updated.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }

    name.dispose();
    phone.dispose();
    email.dispose();
    address.dispose();
    gstin.dispose();
  }

  Widget _dialogField(
    TextEditingController controller,
    String label, {
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: required
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter $label';
                }
                return null;
              }
            : null,
      ),
    );
  }

  Future<void> _deleteSupplier(
    Map<String, dynamic> supplier,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Supplier'),
        content: Text(
          'Delete ${supplier['supplier_name']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await DatabaseHelper.instance.deleteSupplier(
        supplier['id'] as int,
      );

      await _loadSuppliers();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supplier deleted.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _recordPayment(
    Map<String, dynamic> supplier,
  ) async {
    final amountController = TextEditingController();

    String paymentMode = 'Bank Transfer';
    final formKey = GlobalKey<FormState>();

    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                'Payment - ${supplier['supplier_name']}',
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Outstanding: ₹${(supplier['outstanding_balance'] as num).toStringAsFixed(2)}',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Payment Amount',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final entered =
                            double.tryParse(value ?? '');

                        final balance =
                            (supplier['outstanding_balance'] as num)
                                .toDouble();

                        if (entered == null ||
                            entered <= 0 ||
                            entered > balance + 0.001) {
                          return 'Enter a valid amount';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: paymentMode,
                      decoration: const InputDecoration(
                        labelText: 'Payment Mode',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Cash',
                          child: Text('Cash'),
                        ),
                        DropdownMenuItem(
                          value: 'UPI',
                          child: Text('UPI'),
                        ),
                        DropdownMenuItem(
                          value: 'Bank Transfer',
                          child: Text('Bank Transfer'),
                        ),
                        DropdownMenuItem(
                          value: 'Cheque',
                          child: Text('Cheque'),
                        ),
                        DropdownMenuItem(
                          value: 'Other',
                          child: Text('Other'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            paymentMode = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(
                        dialogContext,
                        double.parse(amountController.text),
                      );
                    }
                  },
                  child: const Text('Record Payment'),
                ),
              ],
            );
          },
        );
      },
    );

    amountController.dispose();

    if (amount == null) return;

    try {
      await DatabaseHelper.instance.addSupplierPayment(
        supplierId: supplier['id'] as int,
        amount: amount,
        paymentDate: DateTime.now(),
        paymentMode: paymentMode,
      );

      await _loadSuppliers();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Supplier payment recorded.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Payment error: $e')),
      );
    }
  }

  Future<void> _showSupplierHistory(
    Map<String, dynamic> supplier,
  ) async {
    final supplierId = supplier['id'] as int;

    try {
      final purchases =
          await DatabaseHelper.instance.getSupplierPurchases(
        supplierId,
      );

      final payments =
          await DatabaseHelper.instance.getSupplierPayments(
        supplierId,
      );

      if (!mounted) return;

      showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(
              '${supplier['supplier_name']} - History',
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: ListView(
                children: [
                  const Text(
                    'PURCHASES',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (purchases.isEmpty)
                    const Text('No purchases recorded.')
                  else
                    ...purchases.map((purchase) {
                      final date = DateTime.tryParse(
                        purchase['purchase_date'].toString(),
                      );

                      final total =
                          (purchase['grand_total'] as num)
                              .toDouble();

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '₹${total.toStringAsFixed(2)}',
                        ),
                        subtitle: Text(
                          '${date == null ? '' : DateFormat('dd-MM-yyyy').format(date)}'
                          '\nInvoice: ${purchase['supplier_invoice_no'] ?? '-'}',
                        ),
                        isThreeLine: true,
                      );
                    }),
                  const Divider(),
                  const Text(
                    'PAYMENTS',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (payments.isEmpty)
                    const Text('No payments recorded.')
                  else
                    ...payments.map((payment) {
                      final date = DateTime.tryParse(
                        payment['payment_date'].toString(),
                      );

                      final amount =
                          (payment['amount'] as num).toDouble();

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.payments,
                          color: Colors.green,
                        ),
                        title: Text(
                          '₹${amount.toStringAsFixed(2)}',
                        ),
                        subtitle: Text(
                          '${payment['payment_mode']}'
                          '${date == null ? '' : ' • ${DateFormat('dd-MM-yyyy').format(date)}'}',
                        ),
                      );
                    }),
                ],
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
        SnackBar(content: Text('History error: $e')),
      );
    }
  }

  Widget _formField(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: required
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter $label';
                }
                return null;
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supplier Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadSuppliers,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadSuppliers,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Add New Supplier',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _formField(
                        _nameController,
                        'Supplier Name',
                        required: true,
                      ),
                      _formField(
                        _phoneController,
                        'Phone',
                        keyboardType: TextInputType.phone,
                      ),
                      _formField(
                        _emailController,
                        'Email',
                        keyboardType: TextInputType.emailAddress,
                      ),
                      _formField(_addressController, 'Address'),
                      _formField(_gstinController, 'GSTIN'),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _addSupplier,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Supplier'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Supplier Accounts',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_suppliers.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text('No suppliers added yet.'),
                  ),
                ),
              )
            else
              ..._suppliers.map((supplier) {
                final totalPurchases =
                    (supplier['total_purchases'] as num).toDouble();

                final totalPaid =
                    (supplier['total_paid'] as num).toDouble();

                final outstanding =
                    (supplier['outstanding_balance'] as num).toDouble();

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              child: Icon(Icons.business),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                supplier['supplier_name'].toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _editSupplier(supplier);
                                } else if (value == 'history') {
                                  _showSupplierHistory(supplier);
                                } else if (value == 'delete') {
                                  _deleteSupplier(supplier);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Edit Supplier'),
                                ),
                                PopupMenuItem(
                                  value: 'history',
                                  child: Text('Purchase & Payment History'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete Supplier'),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text('Phone: ${supplier['phone'] ?? '-'}'),
                        Text('GSTIN: ${supplier['gstin'] ?? '-'}'),
                        const Divider(),
                        _summaryRow('Total Purchases', totalPurchases),
                        _summaryRow('Total Paid', totalPaid),
                        _summaryRow(
                          'Outstanding Balance',
                          outstanding,
                          bold: true,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: outstanding > 0
                                ? () => _recordPayment(supplier)
                                : null,
                            icon: const Icon(Icons.payment),
                            label: const Text('Record Supplier Payment'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    String label,
    double amount, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            '₹${amount.toStringAsFixed(2)}',
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}