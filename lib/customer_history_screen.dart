
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'database/database_helper.dart';
import 'item_model.dart';
import 'pdf_invoice_api.dart';
import 'payment_receipt_pdf.dart';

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

  int? _downloadingInvoiceId;

  // Safely convert database values
  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  String _toText(dynamic value) {
    return value?.toString() ?? '';
  }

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
    try {
      final data = await DatabaseHelper.instance
          .getInvoiceWithItems(id);

      if (!mounted || data == null) return;

      final invoice =
          data['invoice'] as Map<String, dynamic>;

      final items =
          data['items'] as List<Map<String, dynamic>>;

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
                    Text(
                      'Customer: ${invoice['buyer_name'] ?? ''}',
                    ),
                    Text(
                      'Phone: ${invoice['buyer_phone'] ?? ''}',
                    ),
                    Text(
                      'Date: ${invoice['invoice_date'] ?? ''}',
                    ),
                    const Divider(),
                    const Text(
                      'Items',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ...items.map((item) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 5,
                        ),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(item['description'] ?? ''),
                            Text('HSN: ${item['hsn'] ?? ''}'),
                            Text(
                              'Quantity: ${item['qty'] ?? 0}',
                            ),
                            Text(
                              'Amount: Rs. ${_toDouble(item['total_amount']).toStringAsFixed(2)}',
                            ),
                          ],
                        ),
                      );
                    }),
                    const Divider(),
                    Text(
                      'Subtotal: Rs. ${_toDouble(invoice['subtotal']).toStringAsFixed(2)}',
                    ),
                    Text(
                      'CGST: Rs. ${_toDouble(invoice['cgst']).toStringAsFixed(2)}',
                    ),
                    Text(
                      'SGST: Rs. ${_toDouble(invoice['sgst']).toStringAsFixed(2)}',
                    ),
                    Text(
                      'Grand Total: Rs. ${_toDouble(invoice['grand_total']).toStringAsFixed(2)}',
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
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to view invoice: $e')),
      );
    }
  }

  // Download/share an existing invoice PDF
  Future<void> _downloadInvoice(int invoiceId) async {
    if (_downloadingInvoiceId != null) return;

    setState(() {
      _downloadingInvoiceId = invoiceId;
    });

    try {
      final data = await DatabaseHelper.instance
          .getInvoiceWithItems(invoiceId);

      if (data == null) {
        throw Exception('Invoice not found');
      }

      final invoice =
          data['invoice'] as Map<String, dynamic>;

      final savedItems =
          data['items'] as List<Map<String, dynamic>>;

      // Reconstruct original invoice items
      final List<InvoiceItem> items = savedItems.map((item) {
        return InvoiceItem(
          description: _toText(item['description']),
          hsn: _toText(item['hsn']),
          qty: item['qty'] == null
              ? null
              : _toDouble(item['qty']),
          rateInclusive: item['rate_inclusive'] == null
              ? null
              : _toDouble(item['rate_inclusive']),
        );
      }).toList();

      // Load the same logo used by the original invoice
      Uint8List? logoBytes;

      try {
        final ByteData logoData =
            await rootBundle.load('assets/images/LOGO.jpg');

        logoBytes = logoData.buffer.asUint8List();
      } catch (e) {
        debugPrint('Logo loading failed: $e');
      }

      // Use the original invoice date
      final invoiceDate = DateTime.tryParse(
            _toText(invoice['invoice_date']),
          ) ??
          DateTime.now();

      final invoiceSequence =
          int.tryParse(
            _toText(invoice['invoice_sequence']),
          ) ??
          0;

      // Generate the old invoice using saved information
      await PdfInvoiceApi.generateAndPrint(
        items,
        _toDouble(invoice['subtotal']),
        _toDouble(invoice['cgst']),
        _toDouble(invoice['sgst']),
        _toDouble(invoice['round_off']),
        _toDouble(invoice['grand_total']),
        invoiceSequence: invoiceSequence,
        invoiceDate: invoiceDate,

        dispatchDocNo:
            _toText(invoice['dispatch_doc_no']),

        eWayBillNo:
            _toText(invoice['eway_bill_no']),

        buyersOrderNo:
            _toText(invoice['buyers_order_no']),

        vehicleNo:
            _toText(invoice['vehicle_no']),

        destination:
            _toText(invoice['destination']),

        dispatchedThrough:
            _toText(invoice['dispatched_through']),

        lorryName:
            _toText(invoice['lorry_name']),

        otherReferences:
            _toText(invoice['other_references']),

        creditDays:
            _toText(invoice['credit_days']),

        logoBytes: logoBytes,

        // Same UPI ID used in main.dart
        upiId: 'mahakalidossm@oksbi',

        buyerName:
            _toText(invoice['buyer_name']),

        buyerAddress:
            _toText(invoice['buyer_address']),

        buyerState:
            _toText(invoice['buyer_state']),

        buyerStateCode:
            _toText(invoice['buyer_state_code']),

        buyerPhone:
            _toText(invoice['buyer_phone']),

        placeOfSupply:
            _toText(invoice['place_of_supply']),

        // Open Android sharing interface
        share: true,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invoice PDF is ready to share or save'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF generation failed: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _downloadingInvoiceId = null;
        });
      }
    }
  }

  Future<void> _sharePaymentReceipt(int paymentId) async {
  try {
    final payment = await DatabaseHelper.instance
        .getPaymentWithInvoice(paymentId);

    if (payment == null) {
      throw Exception('Payment record not found');
    }

    Uint8List? logoBytes;

    try {
      final logoData =
          await rootBundle.load('assets/images/LOGO.jpg');

      logoBytes = logoData.buffer.asUint8List();
    } catch (e) {
      debugPrint('Receipt logo loading failed: $e');
    }

    await PaymentReceiptPdfApi.generateAndShare(
      payment: payment,
      logoBytes: logoBytes,
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Receipt generation failed: $e'),
      ),
    );
  }
}

Future<void> _managePayments(int invoiceId) async {
  final amountController = TextEditingController();
  final referenceController = TextEditingController();
  final notesController = TextEditingController();

  String paymentMode = 'UPI';
  bool saving = false;

  try {
    // Load current balance and payment history
    double balance = await DatabaseHelper.instance
        .getBalanceForInvoice(invoiceId);

    List<Map<String, dynamic>> payments =
        await DatabaseHelper.instance.getPaymentsForInvoice(invoiceId);

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Manage Payments'),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Outstanding Balance: Rs. ${balance.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),

                      const SizedBox(height: 12),
                      const Divider(),

                      const Text(
                        'Payment History',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      if (payments.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('No payments recorded yet'),
                        ),

                      ...payments.map((payment) {
                        final date = DateTime.tryParse(
                          _toText(payment['payment_date']),
                        );

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.payments_outlined),

                        title: Text(
                          'Rs. ${_toDouble(payment['amount']).toStringAsFixed(2)}',
                        ),

                        subtitle: Text(
                          '${_toText(payment['payment_mode'])}'
                          '${date == null ? '' : ' • ${date.toLocal().toString().split(' ')[0]}'}'
                          '${_toText(payment['reference_no']).isEmpty ? '' : '\nRef: ${payment['reference_no']}'}',
                        ),

                        trailing: IconButton(
                          tooltip: 'Share Payment Receipt',
                          icon: const Icon(
                            Icons.receipt_long,
                            color: Colors.green,
                          ),
                          onPressed: () {
                            final paymentId = payment['id'];

                            if (paymentId != null) {
                              _sharePaymentReceipt(
                                paymentId is int
                                    ? paymentId
                                    : int.parse(paymentId.toString()),
                              );
                            }
                          },
                        ),
                      );
                      }),

                      const Divider(),

                      const Text(
                        'Record New Payment',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      TextField(
                        controller: amountController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Payment Amount',
                          prefixText: 'Rs. ',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      const SizedBox(height: 10),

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
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() {
                              paymentMode = value;
                            });
                          }
                        },
                      ),

                      const SizedBox(height: 10),

                      TextField(
                        controller: referenceController,
                        decoration: const InputDecoration(
                          labelText: 'Reference Number (Optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),

                      const SizedBox(height: 10),

                      TextField(
                        controller: notesController,
                        decoration: const InputDecoration(
                          labelText: 'Notes (Optional)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              actions: [
                TextButton(
                  onPressed: saving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Close'),
                ),

                ElevatedButton.icon(
                  onPressed: saving || balance <= 0.001
                      ? null
                      : () async {
                          final amount = double.tryParse(
                            amountController.text.trim(),
                          );

                          if (amount == null || amount <= 0) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Enter a valid payment amount',
                                ),
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            saving = true;
                          });

                          try {
                            await DatabaseHelper.instance.addPayment(
                              invoiceId: invoiceId,
                              amount: amount,
                              paymentDate: DateTime.now(),
                              paymentMode: paymentMode,
                              referenceNo:
                                  referenceController.text.trim(),
                              notes: notesController.text.trim(),
                            );

                            // Refresh balance and payment history
                            balance = await DatabaseHelper.instance
                                .getBalanceForInvoice(invoiceId);

                            payments = await DatabaseHelper.instance
                                .getPaymentsForInvoice(invoiceId);

                            amountController.clear();
                            referenceController.clear();
                            notesController.clear();

                            if (!mounted) return;

                            setDialogState(() {
                              saving = false;
                            });

                            // Refresh customer invoice list
                            await _search();

                            if (!mounted) return;

                            ScaffoldMessenger.of(this.context)
                                .showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Payment saved successfully',
                                ),
                              ),
                            );
                          } catch (e) {
                            setDialogState(() {
                              saving = false;
                            });

                            ScaffoldMessenger.of(this.context)
                                .showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Payment failed: $e',
                                ),
                              ),
                            );
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.save),
                  label: Text(
                    saving ? 'Saving...' : 'Save Payment',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  } finally {
    amountController.dispose();
    referenceController.dispose();
    notesController.dispose();
  }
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
                const Text(
                  'No invoices found for this customer',
                ),

              Expanded(
                child: ListView.builder(
                  itemCount: _invoices.length,
                  itemBuilder: (context, index) {
                    final invoice = _invoices[index];

                    final amount = _toDouble(
                      invoice['grand_total'],
                    );

                    final invoiceId =
                        invoice['id'] as int;

                    final isDownloading =
                        _downloadingInvoiceId == invoiceId;

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        vertical: 5,
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(
                              Icons.receipt_long,
                            ),
                            title: Text(
                              'Invoice ${invoice['invoice_sequence']}',
                            ),
                            subtitle: Text(
                              'Date: ${invoice['invoice_date']}\n'
                              'Amount: Rs. ${amount.toStringAsFixed(2)}',
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                            ),
                            onTap: () => _viewInvoice(invoiceId),
                          ),

                          const Divider(height: 1),

// Payment balance and status
FutureBuilder<double>(
  future: DatabaseHelper.instance
      .getBalanceForInvoice(invoiceId),
  builder: (context, snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: LinearProgressIndicator(),
      );
    }

    if (snapshot.hasError) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text('Unable to load payment balance'),
      );
    }

    final balance = snapshot.data ?? amount;

    final paid = (amount - balance).clamp(0.0, amount);

    final status = balance <= 0.001
        ? 'Paid'
        : paid > 0
            ? 'Partially Paid'
            : 'Pending';

    final statusColor = balance <= 0.001
        ? Colors.green
        : paid > 0
            ? Colors.orange
            : Colors.red;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Payment Status'),
              Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Paid: Rs. ${paid.toStringAsFixed(2)}',
          ),
          Text(
            'Balance: Rs. ${balance.toStringAsFixed(2)}',
          ),
        ],
      ),
    );
  },
),

Align(
  alignment: Alignment.centerRight,
  child: Wrap(
    alignment: WrapAlignment.end,
    children: [
      TextButton.icon(
        onPressed: () => _managePayments(invoiceId),
        icon: const Icon(Icons.payments),
        label: const Text('Manage Payments'),
      ),

      TextButton.icon(
        onPressed: isDownloading
            ? null
            : () => _downloadInvoice(invoiceId),
        icon: isDownloading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
            : const Icon(Icons.download),
        label: Text(
          isDownloading
              ? 'Preparing PDF...'
              : 'Download Bill PDF',
        ),
      ),
    ],
  ),
),
                        ],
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