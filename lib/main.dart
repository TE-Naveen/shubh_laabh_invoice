import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'item_model.dart';
import 'pdf_invoice_api.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Invoice Generator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const InvoiceFormScreen(),
    );
  }
}

class InvoiceFormScreen extends StatefulWidget {
  const InvoiceFormScreen({super.key});

  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Meta details controllers
  final TextEditingController _invoiceSeqController = TextEditingController(text: '1317');
  final TextEditingController _dispatchDocNoController = TextEditingController();
  final TextEditingController _eWayBillNoController = TextEditingController();
  final TextEditingController _buyersOrderNoController = TextEditingController();
  final TextEditingController _vehicleNoController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _dispatchedThroughController = TextEditingController();
  final TextEditingController _lorryNameController = TextEditingController();
  final TextEditingController _otherReferencesController = TextEditingController();
  final TextEditingController _creditDaysController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  Uint8List? _logoBytes;

  final List<InvoiceItem> _items = [
    InvoiceItem(description: '', hsn: ''),
  ];

  @override
  void initState() {
    super.initState();
    _loadDefaultLogo();
  }

  Future<void> _loadDefaultLogo() async {
    try {
      final ByteData data = await rootBundle.load('LOGO.jpg');
      setState(() {
        _logoBytes = data.buffer.asUint8List();
      });
    } catch (e) {
      debugPrint("Logo image not found in assets, proceeding without logo.");
    }
  }

  void _addItem() {
    setState(() {
      _items.add(InvoiceItem(description: '', hsn: ''));
    });
  }

  void _removeItem(int index) {
    if (_items.length > 1) {
      setState(() {
        _items.removeAt(index);
      });
    }
  }

  double get _subtotal {
    return _items.fold(0.0, (sum, item) => sum + item.totalAmount);
  }

  double get _cgst => _subtotal * 0.09;
  double get _sgst => _subtotal * 0.09;

  double get _rawGrandTotal => _subtotal + _cgst + _sgst;

  double get _grandTotal => _rawGrandTotal.roundToDouble();

  double get _roundOff => _grandTotal - _rawGrandTotal;

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _generateAndPrintPdf() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      int invoiceSeq = int.tryParse(_invoiceSeqController.text) ?? 1000;

      PdfInvoiceApi.generateAndPrint(
        _items,
        _subtotal,
        _cgst,
        _sgst,
        _roundOff,
        _grandTotal,
        invoiceSequence: invoiceSeq,
        invoiceDate: _selectedDate,
        dispatchDocNo: _dispatchDocNoController.text,
        eWayBillNo: _eWayBillNoController.text,
        buyersOrderNo: _buyersOrderNoController.text,
        vehicleNo: _vehicleNoController.text,
        destination: _destinationController.text,
        dispatchedThrough: _dispatchedThroughController.text,
        lorryName: _lorryNameController.text,
        otherReferences: _otherReferencesController.text,
        creditDays: _creditDaysController.text,
        logoBytes: _logoBytes,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Generate Tax Invoice'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            onPressed: _generateAndPrintPdf,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // INVOICE META DATA CARD
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Invoice Metadata Details",
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const Divider(),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _invoiceSeqController,
                              decoration: const InputDecoration(
                                labelText: 'Invoice Sequence Number',
                                hintText: '1317',
                              ),
                              keyboardType: TextInputType.number,
                              validator: (val) => val == null || val.isEmpty ? 'Required' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              onTap: () => _selectDate(context),
                              child: InputDecorator(
                                decoration: const InputDecoration(labelText: 'Invoice Date'),
                                child: Text("${_selectedDate.toLocal()}".split(' ')[0]),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _eWayBillNoController,
                              decoration: const InputDecoration(labelText: 'E-Way Bill No'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _vehicleNoController,
                              decoration: const InputDecoration(labelText: 'Vehicle No'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _buyersOrderNoController,
                              decoration: const InputDecoration(labelText: "Buyer's Order No"),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _dispatchDocNoController,
                              decoration: const InputDecoration(labelText: 'Dispatch Doc No'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _destinationController,
                              decoration: const InputDecoration(labelText: 'Destination'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _dispatchedThroughController,
                              decoration: const InputDecoration(labelText: 'Dispatched Through'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _lorryNameController,
                              decoration: const InputDecoration(labelText: 'Lorry Name'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _otherReferencesController,
                              decoration: const InputDecoration(labelText: 'Other References'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _creditDaysController,
                              decoration: const InputDecoration(labelText: 'Credit Days'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ITEMS SECTION
              const Text(
                "Line Items",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final item = _items[index];
                  return Card(
                    key: ValueKey(item), // Added ValueKey to track state per item
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text("#${index + 1}", style: const TextStyle(fontWeight: FontWeight.bold)),
                              const Spacer(),
                              if (_items.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _removeItem(index),
                                ),
                            ],
                          ),
                          TextFormField(
                            initialValue: item.description,
                            decoration: const InputDecoration(labelText: 'Description of Goods'),
                            onChanged: (val) => item.description = val,
                            onSaved: (val) => item.description = val ?? '',
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  initialValue: item.hsn,
                                  decoration: const InputDecoration(labelText: 'HSN/SAC'),
                                  onChanged: (val) => item.hsn = val,
                                  onSaved: (val) => item.hsn = val ?? '',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  initialValue: item.weight?.toString() ?? '',
                                  decoration: const InputDecoration(labelText: 'Weight/Pipe'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) => item.weight = double.tryParse(val),
                                  onSaved: (val) => item.weight = double.tryParse(val ?? ''),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  initialValue: item.qty?.toString() ?? '',
                                  decoration: const InputDecoration(labelText: 'Quantity (NOS)'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    setState(() {
                                      item.qty = double.tryParse(val);
                                    });
                                  },
                                  onSaved: (val) => item.qty = double.tryParse(val ?? ''),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  initialValue: item.rateInclusive?.toString() ?? '',
                                  decoration: const InputDecoration(labelText: 'Rate (Incl. Tax)'),
                                  keyboardType: TextInputType.number,
                                  onChanged: (val) {
                                    setState(() {
                                      item.rateInclusive = double.tryParse(val);
                                    });
                                  },
                                  onSaved: (val) => item.rateInclusive = double.tryParse(val ?? ''),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              "Item Amount: Rs. ${item.totalAmount.toStringAsFixed(2)}",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.blueGrey,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _addItem,
                icon: const Icon(Icons.add),
                label: const Text("Add Item"),
              ),
              const SizedBox(height: 20),

              // TOTALS PREVIEW
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Subtotal:"),
                          Text("Rs. ${_subtotal.toStringAsFixed(2)}"),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("CGST (9%):"),
                          Text("Rs. ${_cgst.toStringAsFixed(2)}"),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("SGST (9%):"),
                          Text("Rs. ${_sgst.toStringAsFixed(2)}"),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Round Off:"),
                          Text("Rs. ${_roundOff.toStringAsFixed(2)}"),
                        ],
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Grand Total:", style: TextStyle(fontWeight: FontWeight.bold)),
                          Text("Rs. ${_grandTotal.toStringAsFixed(2)}",
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _generateAndPrintPdf,
                  child: const Text("Print / Download PDF", style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}