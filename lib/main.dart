import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'item_model.dart';
import 'pdf_invoice_api.dart';
import 'database/database_helper.dart';
import 'customer_history_screen.dart';
import 'backup_restore_screen.dart';
import 'dashboard_screen.dart';
import 'sales_report_screen.dart';
import 'expense_screen.dart';
import 'profit_loss_screen.dart';
import 'purchase_screen.dart';
import 'home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
     // home: const InvoiceFormScreen(),
      home: const HomeScreen(),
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
  final TextEditingController _invoiceSeqController = TextEditingController(text: '1');
  final TextEditingController _dispatchDocNoController = TextEditingController();
  final TextEditingController _eWayBillNoController = TextEditingController();
  final TextEditingController _buyersOrderNoController = TextEditingController();
  final TextEditingController _vehicleNoController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _dispatchedThroughController = TextEditingController();
  final TextEditingController _lorryNameController = TextEditingController();
  final TextEditingController _otherReferencesController = TextEditingController();
  final TextEditingController _creditDaysController = TextEditingController();
  // Buyer Details Controllers
final TextEditingController _buyerNameController =
    TextEditingController();
final TextEditingController _buyerAddressController =
    TextEditingController();
final TextEditingController _buyerStateController =
    TextEditingController(text: 'Tamil Nadu');
final TextEditingController _buyerStateCodeController =
    TextEditingController(text: '33');
final TextEditingController _buyerPhoneController =
    TextEditingController();
final TextEditingController _placeOfSupplyController =
    TextEditingController(text: 'Tamil Nadu');
static const int _initialInvoiceNumber = 1;
static const String _invoiceSequenceKey = 'next_invoice_number';

  DateTime _selectedDate = DateTime.now();
  Uint8List? _logoBytes;

  final List<InvoiceItem> _items = [
    InvoiceItem(description: '', hsn: ''),
  ];

@override
void initState() {
  super.initState();

  _loadDefaultLogo();
  _loadInvoiceNumber();
}

  //Future<void> _loadDefaultLogo() async {
  //  try {
    //  final ByteData data = await rootBundle.load('LOGO.jpg');
    //  setState(() {
      //  _logoBytes = data.buffer.asUint8List();
      //});
    //} catch (e) {
    //  debugPrint("Logo image not found in assets, proceeding without logo.");
   // }
  //}

Future<void> _loadInvoiceNumber() async {
  final prefs = await SharedPreferences.getInstance();

  final savedNumber =
      prefs.getInt(_invoiceSequenceKey) ?? _initialInvoiceNumber;

  if (!mounted) return;

  setState(() {
    _invoiceSeqController.text = savedNumber.toString();
  });
}

Future<void> _loadDefaultLogo() async {
  try {
    final ByteData data =
        await rootBundle.load('assets/images/LOGO.jpg');

    final Uint8List bytes = data.buffer.asUint8List();

    if (!mounted) return;

    setState(() {
      _logoBytes = bytes;
    });

    debugPrint("Logo loaded successfully");
  } catch (e) {
    debugPrint("Logo loading failed: $e");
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

//double get _subtotal {
//  return _items.fold(0.0, (sum, item) => sum + item.taxableAmount);
//}

 // double get _cgst => _subtotal * 0.09;
 // double get _sgst => _subtotal * 0.09;

  //double get _rawGrandTotal => _subtotal + _cgst + _sgst;

  //double get _grandTotal => _rawGrandTotal.roundToDouble();

double get _subtotal =>
    _items.fold(0.0, (sum, item) => sum + item.taxableAmount);

double get _cgst => _subtotal * 0.09;

double get _sgst => _subtotal * 0.09;

double get _rawGrandTotal {
  return _subtotal + _cgst + _sgst;
}

double get _roundOff {
  return _rawGrandTotal.roundToDouble() - _rawGrandTotal;
}

double get _grandTotal {
  return _rawGrandTotal + _roundOff;
}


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
Future<void> _searchCustomer() async {
  final phone = _buyerPhoneController.text.trim();

  if (phone.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Enter customer phone number first'),
      ),
    );
    return;
  }

  try {
    final customer =
        await DatabaseHelper.instance.findCustomerByPhone(phone);

    if (!mounted) return;

    if (customer == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New customer. Enter their details.'),
        ),
      );
      return;
    }

    setState(() {
      _buyerNameController.text = customer['name'] ?? '';
      _buyerAddressController.text = customer['address'] ?? '';
      _buyerStateController.text = customer['state'] ?? '';
      _buyerStateCodeController.text = customer['state_code'] ?? '';
      _placeOfSupplyController.text =
          customer['place_of_supply'] ?? '';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Customer details loaded successfully'),
      ),
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Customer search failed: $e')),
    );
  }
}

  
Future<void> _generateAndPrintPdf() async {
  if (!_formKey.currentState!.validate()) {
    return;
  }

  _formKey.currentState!.save();

  final invoiceSeq =
      int.tryParse(_invoiceSeqController.text.trim());

  if (invoiceSeq == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Enter a valid invoice number')),
    );
    return;
  }

  final phone = _buyerPhoneController.text.trim();

  if (phone.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Customer phone number is required'),
      ),
    );
    return;
  }

  try {
    // Prevent duplicate invoice numbers
    final alreadyExists =
        await DatabaseHelper.instance.invoiceNumberExists(invoiceSeq);

    if (alreadyExists) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This invoice number already exists'),
        ),
      );
      return;
    }

    // Generate PDF
    await PdfInvoiceApi.generateAndPrint(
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
      upiId: 'mahakalidossm@oksbi',
      buyerName: _buyerNameController.text,
      buyerAddress: _buyerAddressController.text,
      buyerState: _buyerStateController.text,
      buyerStateCode: _buyerStateCodeController.text,
      buyerPhone: phone,
      placeOfSupply: _placeOfSupplyController.text,
    );

    // Prepare invoice information
    final invoiceData = {
      'invoice_sequence': invoiceSeq,
      'invoice_date': _selectedDate.toIso8601String(),
      'customer_phone': phone,
      'buyer_name': _buyerNameController.text,
      'buyer_address': _buyerAddressController.text,
      'buyer_state': _buyerStateController.text,
      'buyer_state_code': _buyerStateCodeController.text,
      'buyer_phone': phone,
      'place_of_supply': _placeOfSupplyController.text,
      'dispatch_doc_no': _dispatchDocNoController.text,
      'eway_bill_no': _eWayBillNoController.text,
      'buyers_order_no': _buyersOrderNoController.text,
      'vehicle_no': _vehicleNoController.text,
      'destination': _destinationController.text,
      'dispatched_through': _dispatchedThroughController.text,
      'lorry_name': _lorryNameController.text,
      'other_references': _otherReferencesController.text,
      'credit_days': _creditDaysController.text,
      'subtotal': _subtotal,
      'cgst': _cgst,
      'sgst': _sgst,
      'round_off': _roundOff,
      'grand_total': _grandTotal,
    };

    // Prepare invoice line items
    final itemData = _items.map((item) {
      return {
        'description': item.description,
        'hsn': item.hsn,
        'qty': item.qty,
        'rate_inclusive': item.rateInclusive,
        'taxable_amount': item.taxableAmount,
        'total_amount': item.totalAmount,
      };
    }).toList();

    // Save invoice and customer together
    await DatabaseHelper.instance.saveInvoice(
      invoice: invoiceData,
      items: itemData,
    );

    // Save next invoice number
    final nextNumber = invoiceSeq + 1;
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(_invoiceSequenceKey, nextNumber);

    if (!mounted) return;

    setState(() {
      _invoiceSeqController.text = nextNumber.toString();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Invoice generated and saved successfully'),
      ),
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Invoice operation failed: $e')),
    );
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
appBar: AppBar(
  title: const Text('Generate Tax Invoice'),
  actions: [
    // EXPENSE MANAGEMENT
        IconButton(
      icon: const Icon(Icons.money_off),
      tooltip: 'Expense Management',
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const ExpenseScreen(),
          ),
        );
      },
    ),
        IconButton(
      icon: const Icon(Icons.account_balance_wallet),
      tooltip: 'Profit & Loss Report',
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const ProfitLossScreen(),
          ),
        );
      },
    ),

        IconButton(
      icon: const Icon(Icons.shopping_cart),
      tooltip: 'Purchase Management',
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const PurchaseScreen(),
          ),
        );
      },
    ),
    IconButton(
    icon: const Icon(Icons.bar_chart),
    tooltip: 'Sales Reports',
    onPressed: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const SalesReportScreen(),
        ),
      );
      },
   ),
    IconButton(
      icon: const Icon(Icons.history),
      tooltip: 'Customer Bill History',
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                const CustomerHistoryScreen(),
          ),
        );
      },
    ),
    IconButton(
    icon: const Icon(Icons.dashboard),
    tooltip: 'Business Dashboard',
    onPressed: () {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const DashboardScreen(),
        ),
      );
    },
  ),
    IconButton(
  icon: const Icon(Icons.backup),
  tooltip: 'Backup & Restore',
  onPressed: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const BackupRestoreScreen(),
      ),
    );
  },
),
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
                                hintText: '1',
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

              // BUYER DETAILS SECTION
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Buyer Details",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Divider(),

                      TextFormField(
                        controller: _buyerNameController,
                        decoration: const InputDecoration(
                          labelText: 'Buyer Name',
                        ),
                      ),

                      TextFormField(
                        controller: _buyerAddressController,
                        decoration: const InputDecoration(
                          labelText: 'Buyer Address',
                        ),
                        maxLines: 2,
                      ),

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _buyerStateController,
                              decoration: const InputDecoration(
                                labelText: 'State Name',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _buyerStateCodeController,
                              decoration: const InputDecoration(
                                labelText: 'State Code',
                              ),
                            ),
                          ),
                        ],
                      ),

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _buyerPhoneController,
                              decoration: const InputDecoration(
                                labelText: 'Phone Number',
                              ),
                              keyboardType: TextInputType.phone,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _placeOfSupplyController,
                              decoration: const InputDecoration(
                                labelText: 'Place of Supply',
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),

                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: _searchCustomer,
                              icon: const Icon(Icons.search),
                              label: const Text('Find Customer'),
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
                             // Expanded(
                             //   child: TextFormField(
                             //     initialValue: item.weight?.toString() ?? '',
                             //     decoration: const InputDecoration(labelText: 'Weight/Pipe'),
                             //     keyboardType: TextInputType.number,
                             //     onChanged: (val) => item.weight = double.tryParse(val),
                             //     onSaved: (val) => item.weight = double.tryParse(val ?? ''),
                             //   ),
                            //  ),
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
                                  decoration: const InputDecoration(labelText: 'Rate (Incl. GST)'),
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
  @override
void dispose() {
  // Buyer controllers
  _buyerNameController.dispose();
  _buyerAddressController.dispose();
  _buyerStateController.dispose();
  _buyerStateCodeController.dispose();
  _buyerPhoneController.dispose();
  _placeOfSupplyController.dispose();

  super.dispose();
}
}