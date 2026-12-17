
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database/database_helper.dart';

class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({super.key});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  final _formKey = GlobalKey<FormState>();

  //final _supplierController = TextEditingController();
  final _amountPaidController =
    TextEditingController(text: '0');

List<Map<String, dynamic>> _suppliers = [];

int? _selectedSupplierId;
  final _invoiceNoController = TextEditingController();
  final _productController = TextEditingController();
  final _hsnController = TextEditingController();
  final _quantityController = TextEditingController();
  final _rateController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _purchaseDate = DateTime.now();
  String _unit = 'Kg';
  String _paymentMode = 'Cash';

  final List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _purchases = [];
  List<Map<String, dynamic>> _products = [];

  int? _selectedProductId;

  bool _isSaving = false;
  bool _isLoading = true;

  double get _subtotal => _items.fold(
        0,
        (sum, item) => sum + (item['taxable_amount'] as double),
      );

  double get _cgst => _subtotal * 0.09;

  double get _sgst => _subtotal * 0.09;

  double get _grandTotal => _subtotal + _cgst + _sgst;

  @override
  void initState() {
    super.initState();
    _loadPurchases();
    _loadProducts();
    _loadSuppliers();
  }

  @override
  void dispose() {
   // _supplierController.dispose();
   _amountPaidController.dispose();
    _invoiceNoController.dispose();
    _productController.dispose();
    _hsnController.dispose();
    _quantityController.dispose();
    _rateController.dispose();
    _notesController.dispose();
    super.dispose();
  }
  Future<void> _loadProducts() async {
    await DatabaseHelper.instance.debugProductData();
  final products =
      await DatabaseHelper.instance.getAllProductsWithStock();

  if (!mounted) return;

  setState(() {
    _products = products;
  });
}

Future<void> _loadSuppliers() async {
  final suppliers =
      await DatabaseHelper.instance.getAllSuppliers();

  if (!mounted) return;

  setState(() {
    _suppliers = suppliers;
  });
}

  Future<void> _loadPurchases() async {
    final purchases =
        await DatabaseHelper.instance.getAllPurchases();

    if (!mounted) return;

    setState(() {
      _purchases = purchases;
      _isLoading = false;
    });
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (picked != null) {
      setState(() {
        _purchaseDate = picked;
      });
    }
  }

  void _addItem() {
    final product = _productController.text.trim();
    final quantity =
        double.tryParse(_quantityController.text.trim());
    final rate = double.tryParse(_rateController.text.trim());

    if (_selectedProductId == null) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Please select a product from Inventory'),
    ),
  );
  return;
}

if (_unit.trim().isEmpty) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Please select a valid product unit.'),
    ),
  );
  return;
}

final selectedProduct = _products.firstWhere(
  (p) => p['id'] == _selectedProductId,
  orElse: () => <String, dynamic>{},
);

if (selectedProduct.isEmpty) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Selected product was not found in Inventory.'),
    ),
  );
  return;
}

    if (product.isEmpty || quantity == null ||
        rate == null || quantity <= 0 || rate < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter valid product, quantity and rate.'),
        ),
      );
      return;
    }

    // Rate is entered excluding GST.
    final taxableAmount = quantity * rate;
    final itemCgst = taxableAmount * 0.09;
    final itemSgst = taxableAmount * 0.09;

    setState(() {
      _items.add({
        'product_id': _selectedProductId,
        'product_name': product,
        'hsn': _hsnController.text.trim(),
        'quantity': quantity,
        'unit': _unit,
        'rate': rate,
        'taxable_amount': taxableAmount,
        'cgst': itemCgst,
        'sgst': itemSgst,
        'total_amount': taxableAmount + itemCgst + itemSgst,
      });

      _productController.clear();
      _hsnController.clear();
      _quantityController.clear();
      _rateController.clear();
      _selectedProductId = null;
      _unit = '';
    });
  }

  void _removeItem(int index) {
    setState(() {
      _items.removeAt(index);
    });
  }

 
Future<void> _savePurchase() async {
  if (!_formKey.currentState!.validate()) return;

  if (_items.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please add at least one purchase item.'),
      ),
    );
    return;
  }

  // Validate selected supplier.
  if (_selectedSupplierId == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please select a supplier.'),
      ),
    );
    return;
  }

  final selectedSupplier = _suppliers.firstWhere(
    (supplier) => supplier['id'] == _selectedSupplierId,
    orElse: () => <String, dynamic>{},
  );

  if (selectedSupplier.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Selected supplier was not found.'),
      ),
    );
    return;
  }

  // Validate amount paid.
  final amountPaid =
      double.tryParse(_amountPaidController.text.trim());

  if (amountPaid == null ||
      amountPaid < 0 ||
      amountPaid > _grandTotal + 0.001) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Enter a valid amount paid.'),
      ),
    );
    return;
  }

  if (!mounted) return;

  setState(() {
    _isSaving = true;
  });

  try {
    await DatabaseHelper.instance.addPurchase(
      purchaseDate: _purchaseDate,
      supplierId: _selectedSupplierId!,
      supplierName:
          selectedSupplier['supplier_name'].toString(),
      supplierInvoiceNo: _invoiceNoController.text,
      subtotal: _subtotal,
      cgst: _cgst,
      sgst: _sgst,
      grandTotal: _grandTotal,
      amountPaid: amountPaid,
      paymentMode: _paymentMode,
      notes: _notesController.text,
      items: _items,
    );

    await _loadProducts();
    await _loadSuppliers();

    if (!mounted) return;

    setState(() {
      _selectedSupplierId = null;
      _amountPaidController.text = '0';
      _invoiceNoController.clear();
      _notesController.clear();

      _items.clear();
      _purchaseDate = DateTime.now();
      _paymentMode = 'Cash';
    });

    await _loadPurchases();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Purchase saved successfully'),
        backgroundColor: Colors.green,
      ),
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error saving purchase: $e'),
      ),
    );
  } finally {
    if (mounted) {
      setState(() {
        _isSaving = false;
      });
    }
  }
}

  Future<void> _deletePurchase(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Purchase'),
        content: const Text(
          'Are you sure you want to delete this purchase?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await DatabaseHelper.instance.deletePurchase(id);
    await _loadPurchases();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Purchase deleted')),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool requiredField = false,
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
        validator: requiredField
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter $label';
                }
                return null;
              }
            : null,
      ),
    );
  }

  Widget _buildPurchaseForm() {
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'New Purchase',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              InkWell(
                onTap: _selectDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Purchase Date',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.calendar_today),
                  ),
                  child: Text(
                    DateFormat('dd-MM-yyyy').format(_purchaseDate),
                  ),
                ),
              ),

              const SizedBox(height: 12),

                          DropdownButtonFormField<int>(
              value: _selectedSupplierId,
              decoration: const InputDecoration(
                labelText: 'Select Supplier',
                border: OutlineInputBorder(),
              ),
              isExpanded: true,
              items: _suppliers.map((supplier) {
                return DropdownMenuItem<int>(
                  value: supplier['id'] as int,
                  child: Text(
                    supplier['supplier_name'].toString(),
                  ),
                );
              }).toList(),
              validator: (value) {
                if (value == null) {
                  return 'Please select a supplier';
                }
                return null;
              },
              onChanged: (value) {
                setState(() {
                  _selectedSupplierId = value;
                });
              },
            ),

              _field(
                _invoiceNoController,
                'Supplier Invoice Number',
              ),

              const Divider(height: 28),

              const Text(
                'Purchase Items',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),

              
DropdownButtonFormField<int>(
  value: _selectedProductId,
  decoration: const InputDecoration(
    labelText: 'Select Product from Inventory',
    border: OutlineInputBorder(),
  ),
  isExpanded: true,
  items: _products.map((product) {
    return DropdownMenuItem<int>(
      value: product['id'] as int,
      child: Text(
        '${product['product_name']} (${product['unit']})',
      ),
    );
  }).toList(),
  onChanged: (productId) {
    if (productId == null) return;

    final product = _products.firstWhere(
      (p) => p['id'] == productId,
    );

    setState(() {
      _selectedProductId = productId;

      _productController.text =
          product['product_name']?.toString() ?? '';

      _hsnController.text =
          product['hsn']?.toString() ?? '';

      _unit = product['unit']?.toString() ?? '';
    });
  },
),

              _field(
                _hsnController,
                'HSN Code',
              ),

              Row(
                children: [
                  Expanded(
                    child: _field(
                      _quantityController,
                      'Quantity',
                      keyboardType:
                          const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  
                  Expanded(
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Unit',
                        border: OutlineInputBorder(),
                      ),
                      child: Text(
                        _unit.isEmpty ? 'Select a product first' : _unit,
                      ),
                    ),
                  ),
                ],
              ),

              _field(
                _rateController,
                'Rate (Excluding GST)',
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _addItem,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Purchase Item'),
                ),
              ),

              if (_items.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Added Items',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                ...List.generate(_items.length, (index) {
                  final item = _items[index];

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item['product_name']),
                    subtitle: Text(
                      '${item['quantity']} ${item['unit']} × '
                      '₹${item['rate'].toStringAsFixed(2)}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '₹${item['total_amount'].toStringAsFixed(2)}',
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete,
                            color: Colors.red,
                          ),
                          onPressed: () => _removeItem(index),
                        ),
                      ],
                    ),
                  );
                }),
              ],

              const Divider(height: 28),

              _summaryRow('Taxable Amount', _subtotal),
              _summaryRow('CGST 9%', _cgst),
              _summaryRow('SGST 9%', _sgst),
              _summaryRow('Grand Total', _grandTotal, bold: true),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                value: _paymentMode,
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
                    value: 'Credit',
                    child: Text('Credit'),
                  ),
                  DropdownMenuItem(
                    value: 'Other',
                    child: Text('Other'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _paymentMode = value;
                    });
                  }
                },
              ),

                  _field(
                _amountPaidController,
                'Amount Paid Now',
                requiredField: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),

              const SizedBox(height: 12),

              _field(_notesController, 'Notes'),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _savePurchase,
                  icon: const Icon(Icons.save),
                  label: Text(
                    _isSaving ? 'Saving...' : 'Save Purchase',
                  ),
                ),
              ),
            ],
          ),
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
      padding: const EdgeInsets.symmetric(vertical: 5),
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

  Widget _buildPurchaseHistory() {
    if (_purchases.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text('No purchases recorded yet'),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _purchases.length,
      itemBuilder: (context, index) {
        final purchase = _purchases[index];

        final date = DateTime.tryParse(
          purchase['purchase_date']?.toString() ?? '',
        );

        final formattedDate = date == null
            ? ''
            : DateFormat('dd-MM-yyyy').format(date);

        final amount =
            (purchase['grand_total'] as num).toDouble();

        return Card(
          margin: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 5,
          ),
          child: ListTile(
            title: Text(
              purchase['supplier_name']?.toString() ?? '',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '$formattedDate\n'
              'Invoice: ${purchase['supplier_invoice_no'] ?? '-'}',
            ),
            isThreeLine: true,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '₹${amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete,
                    color: Colors.red,
                  ),
                  onPressed: () => _deletePurchase(
                    purchase['id'] as int,
                  ),
                ),
              ],
            ),
            onTap: () async {
              final details = await DatabaseHelper.instance
                  .getPurchaseWithItems(purchase['id'] as int);

              if (!mounted || details == null) return;

              showDialog(
                context: context,
                builder: (context) {
                  final items =
                      details['items'] as List<Map<String, dynamic>>;
                  final purchaseData =
                      details['purchase'] as Map<String, dynamic>;

                  return AlertDialog(
                    title: Text(
                      purchaseData['supplier_name'].toString(),
                    ),
                    content: SizedBox(
                      width: double.maxFinite,
                      child: ListView(
                        shrinkWrap: true,
                        children: items.map((item) {
                          return ListTile(
                            title: Text(item['product_name'].toString()),
                            subtitle: Text(
                              '${item['quantity']} ${item['unit']}',
                            ),
                            trailing: Text(
                              '₹${(item['total_amount'] as num).toStringAsFixed(2)}',
                            ),
                          );
                        }).toList(),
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
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Purchase Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadPurchases,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                children: [
                  _buildPurchaseForm(),

                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Purchase History',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  _buildPurchaseHistory(),
                ],
              ),
            ),
    );
  }
}