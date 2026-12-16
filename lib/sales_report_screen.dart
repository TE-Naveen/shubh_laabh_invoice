
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'database/database_helper.dart';


class SalesReportScreen extends StatefulWidget {
  const SalesReportScreen({super.key});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  final NumberFormat _currency =
      NumberFormat.currency(locale: 'en_IN', symbol: '₹');

  DateTime _startDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );

  DateTime _endDate = DateTime.now();

  Map<String, dynamic> _report = {};
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  String _money(dynamic value) {
    return _currency.format((value as num?)?.toDouble() ?? 0);
  }

  Future<void> _loadReport() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await DatabaseHelper.instance.getSalesReport(
        startDate: _startDate,
        endDate: _endDate,
      );

      if (!mounted) return;

      setState(() {
        _report = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _selectDate({required bool isStart}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );

    if (selected == null || !mounted) return;

    if (isStart) {
      if (selected.isAfter(_endDate)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Start date cannot be after end date'),
          ),
        );
        return;
      }
      _startDate = selected;
    } else {
      if (selected.isBefore(_startDate)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('End date cannot be before start date'),
          ),
        );
        return;
      }
      _endDate = selected;
    }

    _loadReport();
  }

  void _setRange(String range) {
    final now = DateTime.now();

    setState(() {
      if (range == 'Today') {
        _startDate = DateTime(now.year, now.month, now.day);
        _endDate = now;
      } else if (range == 'This Month') {
        _startDate = DateTime(now.year, now.month, 1);
        _endDate = now;
      } else if (range == 'This Year') {
        _startDate = DateTime(now.year, 1, 1);
        _endDate = now;
      }
    });

    _loadReport();
  }

  Widget _reportCard(
    String title,
    dynamic value,
    IconData icon,
    Color color, {
    bool isCurrency = true,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isCurrency
                        ? _money(value)
                        : value.toString(),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateButton(String title, DateTime date, VoidCallback onTap) {
    return Expanded(
      child: OutlinedButton(
        onPressed: onTap,
        child: Column(
          children: [
            Text(title),
            const SizedBox(height: 5),
            Text(DateFormat('dd MMM yyyy').format(date)),
          ],
        ),
      ),
    );
  }


Future<void> _exportReportPdf() async {
  try {
    final pdf = pw.Document();

    final startDate =
        DateFormat('dd MMM yyyy').format(_startDate);

    final endDate =
        DateFormat('dd MMM yyyy').format(_endDate);

    String amount(dynamic value) {
      final number = (value as num?)?.toDouble() ?? 0;
      return 'Rs. ${number.toStringAsFixed(2)}';
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  'SALES REPORT',
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),

              pw.SizedBox(height: 10),

              pw.Center(
                child: pw.Text(
                  'Report Period: $startDate - $endDate',
                  style: const pw.TextStyle(fontSize: 11),
                ),
              ),

              pw.SizedBox(height: 25),

              pw.Table(
                border: pw.TableBorder.all(),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2),
                  1: const pw.FlexColumnWidth(2),
                },
                children: [
                  _pdfRow('Description', 'Amount', header: true),
                  _pdfRow(
                    'Total Invoices',
                    '${_report['total_invoices'] ?? 0}',
                  ),
                  _pdfRow(
                    'Taxable Amount',
                    amount(_report['taxable_amount']),
                  ),
                  _pdfRow(
                    'CGST (9%)',
                    amount(_report['total_cgst']),
                  ),
                  _pdfRow(
                    'SGST (9%)',
                    amount(_report['total_sgst']),
                  ),
                  _pdfRow(
                    'Total GST',
                    amount(_report['total_gst']),
                  ),
                  _pdfRow(
                    'Total Sales',
                    amount(_report['total_sales']),
                    header: true,
                  ),
                ],
              ),

              pw.SizedBox(height: 30),

              pw.Center(
                child: pw.Text(
                  'Generated by Sales Report Module',
                  style: const pw.TextStyle(
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    final bytes = await pdf.save();

    await Printing.sharePdf(
      bytes: bytes,
      filename:
          'Sales_Report_${DateFormat('yyyyMMdd').format(_startDate)}_${DateFormat('yyyyMMdd').format(_endDate)}.pdf',
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('PDF export failed: $e'),
      ),
    );
  }
}

pw.TableRow _pdfRow(
  String title,
  String value, {
  bool header = false,
}) {
  return pw.TableRow(
    decoration: header
        ? const pw.BoxDecoration(
            color: PdfColors.grey300,
          )
        : null,
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.all(10),
        child: pw.Text(
          title,
          style: pw.TextStyle(
            fontWeight: header
                ? pw.FontWeight.bold
                : pw.FontWeight.normal,
          ),
        ),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.all(10),
        child: pw.Text(
          value,
          style: pw.TextStyle(
            fontWeight: header
                ? pw.FontWeight.bold
                : pw.FontWeight.normal,
          ),
        ),
      ),
    ],
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Reports'),
        actions: [
          IconButton(
            onPressed: _exportReportPdf,
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export PDF',
          ),
          IconButton(
            onPressed: _loadReport,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadReport,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadReport,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Select Period',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      Wrap(
                        spacing: 8,
                        children: [
                          ActionChip(
                            label: const Text('Today'),
                            onPressed: () => _setRange('Today'),
                          ),
                          ActionChip(
                            label: const Text('This Month'),
                            onPressed: () => _setRange('This Month'),
                          ),
                          ActionChip(
                            label: const Text('This Year'),
                            onPressed: () => _setRange('This Year'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      Row(
                        children: [
                          _dateButton(
                            'From',
                            _startDate,
                            () => _selectDate(isStart: true),
                          ),
                          const SizedBox(width: 10),
                          _dateButton(
                            'To',
                            _endDate,
                            () => _selectDate(isStart: false),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      const Text(
                        'Sales Summary',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      _reportCard(
                        'Total Sales',
                        _report['total_sales'] ?? 0,
                        Icons.currency_rupee,
                        Colors.green,
                      ),

                      _reportCard(
                        'Total Invoices',
                        _report['total_invoices'] ?? 0,
                        Icons.receipt_long,
                        Colors.blue,
                        isCurrency: false,
                      ),

                      _reportCard(
                        'Taxable Amount',
                        _report['taxable_amount'] ?? 0,
                        Icons.inventory_2,
                        Colors.purple,
                      ),

                      _reportCard(
                        'CGST (9%)',
                        _report['total_cgst'] ?? 0,
                        Icons.account_balance,
                        Colors.orange,
                      ),

                      _reportCard(
                        'SGST (9%)',
                        _report['total_sgst'] ?? 0,
                        Icons.account_balance,
                        Colors.orange,
                      ),

                      _reportCard(
                        'Total GST',
                        _report['total_gst'] ?? 0,
                        Icons.receipt,
                        Colors.red,
                      ),

                      const SizedBox(height: 16),

                      Card(
                        color: Colors.blue.withValues(alpha: 0.08),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Report Period: '
                            '${DateFormat('dd MMM yyyy').format(_startDate)}'
                            ' - '
                            '${DateFormat('dd MMM yyyy').format(_endDate)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}