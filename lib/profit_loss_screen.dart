
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'database/database_helper.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ProfitLossScreen extends StatefulWidget {
  const ProfitLossScreen({super.key});

  @override
  State<ProfitLossScreen> createState() => _ProfitLossScreenState();
}

class _ProfitLossScreenState extends State<ProfitLossScreen> {
  DateTime _startDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );

  DateTime _endDate = DateTime.now();

  Map<String, double> _report = {
    'total_sales': 0,
    'invoice_total': 0,
    'total_expenses': 0,
    'profit_loss': 0,
  };

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final report =
          await DatabaseHelper.instance.getProfitLossReport(
        startDate: _startDate,
        endDate: _endDate,
      );

      if (!mounted) return;

      setState(() {
        _report = report;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading report: $e')),
      );
    }
  }

  Future<void> _selectStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: _endDate,
    );

    if (picked != null) {
      setState(() {
        _startDate = picked;
      });
      await _loadReport();
    }
  }

  Future<void> _selectEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: _startDate,
      lastDate: DateTime.now(),
    );

    if (picked != null) {
      setState(() {
        _endDate = picked;
      });
      await _loadReport();
    }
  }

  Widget _buildAmountCard({
    required String title,
    required double amount,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color, size: 32),
        title: Text(title),
        subtitle: Text(
          '₹${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ),
    );
  }


Future<void> _exportReportPdf() async {
  try {
    final pdf = pw.Document();

    final totalSales = _report['total_sales'] ?? 0;
    final invoiceTotal = _report['invoice_total'] ?? 0;
    final totalExpenses = _report['total_expenses'] ?? 0;
    final profitLoss = _report['profit_loss'] ?? 0;

    final isProfit = profitLoss >= 0;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(30),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  'PROFIT & LOSS REPORT',
                  style: pw.TextStyle(
                    fontSize: 20,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),

              pw.SizedBox(height: 20),

              pw.Text(
                'Period: ${DateFormat('dd-MM-yyyy').format(_startDate)} '
                'to ${DateFormat('dd-MM-yyyy').format(_endDate)}',
                style: const pw.TextStyle(fontSize: 12),
              ),

              pw.SizedBox(height: 25),

              pw.Table(
                border: pw.TableBorder.all(),
                columnWidths: {
                  0: const pw.FlexColumnWidth(3),
                  1: const pw.FlexColumnWidth(2),
                },
                children: [
                  _pdfRow('Description', 'Amount'),
                  _pdfRow(
                    'Total Sales (Excluding GST)',
                    'Rs. ${totalSales.toStringAsFixed(2)}',
                  ),
                  _pdfRow(
                    'Invoice Total (Including GST)',
                    'Rs. ${invoiceTotal.toStringAsFixed(2)}',
                  ),
                  _pdfRow(
                    'Total Expenses',
                    'Rs. ${totalExpenses.toStringAsFixed(2)}',
                  ),
                  _pdfRow(
                    isProfit ? 'Net Difference' : 'Net Loss',
                    'Rs. ${profitLoss.abs().toStringAsFixed(2)}',
                  ),
                ],
              ),

              pw.SizedBox(height: 25),

              pw.Text(
                'Calculation: Sales excluding GST - Expenses',
                style: const pw.TextStyle(fontSize: 11),
              ),

              pw.Spacer(),

              pw.Center(
                child: pw.Text(
                  'Generated by Shubh Laabh Invoice App',
                  style: const pw.TextStyle(
                    fontSize: 10,
                    color: PdfColors.grey,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.sharePdf(
      bytes: await pdf.save(),
      filename: 'profit_loss_report.pdf',
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error exporting PDF: $e'),
      ),
    );
  }
}

pw.TableRow _pdfRow(String title, String amount) {
  return pw.TableRow(
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.all(10),
        child: pw.Text(title),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.all(10),
        child: pw.Text(amount),
      ),
    ],
  );
}

  @override
  Widget build(BuildContext context) {
    final profitLoss = _report['profit_loss'] ?? 0;
    final isProfit = profitLoss >= 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profit & Loss Report'),
        actions: [
                    IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'Export PDF',
            onPressed: _exportReportPdf,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Report',
            onPressed: _loadReport,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadReport,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Date Range',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _selectStartDate,
                            child: Text(
                              'From\n${DateFormat('dd-MM-yyyy').format(_startDate)}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _selectEndDate,
                            child: Text(
                              'To\n${DateFormat('dd-MM-yyyy').format(_endDate)}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    const Text(
                      'Business Summary',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    _buildAmountCard(
                      title: 'Total Sales (Excluding GST)',
                      amount: _report['total_sales'] ?? 0,
                      icon: Icons.trending_up,
                      color: Colors.blue,
                    ),

                    _buildAmountCard(
                      title: 'Invoice Total (Including GST)',
                      amount: _report['invoice_total'] ?? 0,
                      icon: Icons.receipt_long,
                      color: Colors.indigo,
                    ),

                    _buildAmountCard(
                      title: 'Total Expenses',
                      amount: _report['total_expenses'] ?? 0,
                      icon: Icons.money_off,
                      color: Colors.red,
                    ),

                    const SizedBox(height: 12),

                    Card(
                      color: isProfit
                          ? Colors.green.shade50
                          : Colors.red.shade50,
                      child: ListTile(
                        leading: Icon(
                          isProfit
                              ? Icons.trending_up
                              : Icons.trending_down,
                          color: isProfit
                              ? Colors.green
                              : Colors.red,
                          size: 36,
                        ),
                        title: Text(
                          isProfit ? 'Net Difference' : 'Net Loss',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '₹${profitLoss.abs().toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: isProfit
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Calculation: Sales excluding GST − Expenses',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}