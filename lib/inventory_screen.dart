
import 'package:flutter/material.dart';
import 'database/database_helper.dart';
import 'stock_movement_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController =
      TextEditingController();
  final TextEditingController _hsnController =
      TextEditingController();
  final TextEditingController _unitController =
      TextEditingController(text: 'Nos');
  final TextEditingController _openingStockController =
      TextEditingController(text: '0');
  final TextEditingController _lowStockController =
      TextEditingController(text: '0');

  List<Map<String, dynamic>> _products = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _hsnController.dispose();
    _unitController.dispose();
    _openingStockController.dispose();
    _lowStockController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    try {
      final products =
          await DatabaseHelper.instance.getAllProductsWithStock();

      if (!mounted) return;

      setState(() {
        _products = products;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load products: $e')),
      );
    }
  }

  Future<void> _addProduct() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      await DatabaseHelper.instance.addProduct(
        productName: _nameController.text,
        hsn: _hsnController.text,
        unit: _unitController.text,
        openingStock:
            double.parse(_openingStockController.text),
        lowStockLimit:
            double.parse(_lowStockController.text),
      );

      _nameController.clear();
      _hsnController.clear();
      _unitController.text = 'Nos';
      _openingStockController.text = '0';
      _lowStockController.text = '0';

      await _loadProducts();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Product added successfully.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
    
  }


Future<void> _editProductUnit(
  int productId,
  String productName,
  String currentUnit,
) async {
  final controller = TextEditingController(text: currentUnit);

  final newUnit = await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text('Edit Unit - $productName'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Unit (Kg, Nos, Meter, etc.)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, controller.text.trim());
            },
            child: const Text('Save'),
          ),
        ],
      );
    },
  );

  controller.dispose();

  if (newUnit == null || newUnit.trim().isEmpty) return;

  try {
    await DatabaseHelper.instance.updateProductUnit(
      productId: productId,
      unit: newUnit,
    );

    await _loadProducts();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Product unit updated successfully.'),
      ),
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to update unit: $e')),
    );
  }
}
   
 Future<void> _showStockHistory(
  int productId,
  String productName,
) async {
  try {
    final history = await DatabaseHelper.instance
        .getStockHistory(productId);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('$productName - Stock History'),
          content: SizedBox(
            width: double.maxFinite,
            child: history.isEmpty
                ? const Text('No stock movements found.')
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: history.length,
                    itemBuilder: (context, index) {
                      final movement = history[index];

                      final type =
                          movement['movement_type'].toString();

                      final quantity =
                          (movement['quantity_change'] as num)
                              .toDouble();

                      final date = DateTime.tryParse(
                        movement['movement_date'].toString(),
                      );

                      final notes =
                          movement['notes']?.toString() ?? '';

                      return ListTile(
                        leading: Icon(
                          type == 'IN'
                              ? Icons.add_circle
                              : type == 'OUT'
                                  ? Icons.remove_circle
                                  : Icons.edit,
                          color: type == 'IN'
                              ? Colors.green
                              : type == 'OUT'
                                  ? Colors.red
                                  : Colors.orange,
                        ),
                        title: Text(
                          '$type: ${quantity.toStringAsFixed(2)}',
                        ),
                        subtitle: Text(
                          '${date?.toLocal().toString().substring(0, 16) ?? 'Unknown date'}'
                          '${notes.isNotEmpty ? '\n$notes' : ''}',
                        ),
                        isThreeLine: notes.isNotEmpty,
                      );
                    },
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
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Failed to load stock history: $e'),
      ),
    );
  }
}

  Widget _numberField({
    required TextEditingController controller,
    required String label,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
      ),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        final number = double.tryParse(value ?? '');

        if (number == null || number < 0) {
          return 'Enter a valid number';
        }

        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory Management'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadProducts,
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
                        'Add New Product',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),

                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Product Name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'Enter product name';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _hsnController,
                        decoration: const InputDecoration(
                          labelText: 'HSN Code',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      const SizedBox(height: 12),

                      TextFormField(
                        controller: _unitController,
                        decoration: const InputDecoration(
                          labelText: 'Unit (Kg, Nos, Meter, etc.)',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null ||
                              value.trim().isEmpty) {
                            return 'Enter unit';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      _numberField(
                        controller: _openingStockController,
                        label: 'Opening Stock',
                      ),

                      const SizedBox(height: 12),

                      _numberField(
                        controller: _lowStockController,
                        label: 'Low Stock Warning Limit',
                      ),

                      const SizedBox(height: 16),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _addProduct,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Product'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            const Text(
              'Product Stock List',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            if (_isLoading)
              const Center(
                child: CircularProgressIndicator(),
              )
            else if (_products.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(
                    child: Text('No products added yet.'),
                  ),
                ),
              )
            else
              ..._products.map((product) {
                final stock =
                    (product['current_stock'] as num).toDouble();

                final lowLimit =
                    (product['low_stock_limit'] as num).toDouble();

                final isLowStock =
                    lowLimit > 0 && stock <= lowLimit;

                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(
                        isLowStock
                            ? Icons.warning_amber
                            : Icons.inventory_2,
                      ),
                    ),
                    title: Text(
                      product['product_name'].toString(),
                    ),
                    subtitle: Text(
                      'HSN: ${product['hsn']}'
                      '\nUnit: ${product['unit']}'
                      '\nLow stock limit: ${lowLimit.toStringAsFixed(2)}',
                    ),
                    isThreeLine: true,
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit),
                          tooltip: 'Edit Unit',
                          onPressed: () {
                            _editProductUnit(
                              product['id'] as int,
                              product['product_name'].toString(),
                              product['unit'].toString(),
                            );
                          },
                        ),
                        Text(
                          stock.toStringAsFixed(2),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isLowStock
                                ? Colors.red
                                : Colors.green,
                          ),
                        ),
                        const Text(
                          'Stock',
                          style: TextStyle(fontSize: 12),
                        ),
                      IconButton(
                  icon: const Icon(Icons.edit_note),
                  tooltip: 'Manage Stock',
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                  builder: (context) => StockMovementScreen(
                    productId: product['id'] as int,
                    productName: product['product_name'].toString(),
                    unit: product['unit'].toString(),
                    currentStock: stock,
                  ),
                ),
              );

              if (result == true) {
                await _loadProducts();
              }
            },
        ),
                    IconButton(
              icon: const Icon(Icons.history),
              tooltip: 'Stock History',
              onPressed: () {
                _showStockHistory(
                  product['id'] as int,
                  product['product_name'].toString(),
                );
              },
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
}