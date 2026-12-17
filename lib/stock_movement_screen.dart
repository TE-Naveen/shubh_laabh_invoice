
import 'package:flutter/material.dart';
import 'database/database_helper.dart';

class StockMovementScreen extends StatefulWidget {
  final int productId;
  final String productName;
  final String unit;
  final double currentStock;

  const StockMovementScreen({
    super.key,
    required this.productId,
    required this.productName,
    required this.unit,
    required this.currentStock,
  });

  @override
  State<StockMovementScreen> createState() =>
      _StockMovementScreenState();
}

class _StockMovementScreenState
    extends State<StockMovementScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _quantityController =
      TextEditingController();

  final TextEditingController _notesController =
      TextEditingController();

  String _movementType = 'IN';
  bool _isSaving = false;

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _saveMovement() async {
    if (!_formKey.currentState!.validate()) return;

    //final quantity =
      //  double.parse(_quantityController.text);
      double quantity =
    double.parse(_quantityController.text);

    if (_movementType == 'OUT') {
      quantity = -quantity;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await DatabaseHelper.instance.addStockMovement(
        productId: widget.productId,
        movementType: _movementType,
        quantityChange: quantity,
        notes: _notesController.text.trim(),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stock updated successfully.'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Stock'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.inventory_2),
                  title: Text(
                    widget.productName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text('Unit: ${widget.unit}'),
                  trailing: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.currentStock.toStringAsFixed(2),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text('Current Stock'),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Movement Type',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 10),

              DropdownButtonFormField<String>(
                value: _movementType,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'IN',
                    child: Text('Stock In – Add Quantity'),
                  ),
                  DropdownMenuItem(
                    value: 'OUT',
                    child: Text('Stock Out – Remove Quantity'),
                  ),
                  DropdownMenuItem(
                    value: 'ADJUSTMENT',
                    child: Text('Stock Adjustment'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _movementType = value;
                    });
                  }
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _quantityController,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Quantity',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final number = double.tryParse(value ?? '');

                  if (number == null || number == 0) {
                    return 'Enter a valid non-zero quantity';
                  }

                  if (_movementType != 'ADJUSTMENT' && number < 0) {
                    return 'Enter a positive quantity';
                  }

                  if (_movementType == 'OUT' &&
                      number > widget.currentStock) {
                    return 'Quantity exceeds current stock';
                  }

                  if (_movementType == 'ADJUSTMENT' &&
                      widget.currentStock + number < 0) {
                    return 'Adjustment cannot make stock negative';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      _isSaving ? null : _saveMovement,
                  icon: const Icon(Icons.save),
                  label: Text(
                    _isSaving ? 'Saving...' : 'Save Stock Movement',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}