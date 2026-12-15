
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

class PaymentReceiptPdfApi {
  static Future<void> generateAndShare({
    required Map<String, dynamic> payment,
    Uint8List? logoBytes,
  }) async {
    final pdf = pw.Document();

    double amount = _toDouble(payment['payment_amount']);
    double previousBalance = _toDouble(payment['previous_balance']);
    double balanceAfter = _toDouble(payment['balance_after']);
    double invoiceTotal = _toDouble(payment['grand_total']);

    final date = DateTime.tryParse(
          payment['payment_date']?.toString() ?? '',
        ) ??
        DateTime.now();

    final receiptNumber =
        'PR-${payment['payment_id']}';

    final invoiceNumber =
        payment['invoice_sequence']?.toString() ?? '';

    final dateText = DateFormat('dd-MMM-yyyy').format(date);

    final font = pw.Font.helvetica();
    final boldFont = pw.Font.helveticaBold();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(30),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
        ),
        build: (context) {
          return pw.Center(
            child: pw.Container(
              width: 500,
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(width: 1),
              ),
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Row(
                    children: [
                      if (logoBytes != null)
                        pw.SizedBox(
                          width: 80,
                          height: 60,
                          child: pw.Image(
                            pw.MemoryImage(logoBytes),
                            fit: pw.BoxFit.contain,
                          ),
                        ),
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text(
                              'NMK Traders',
                              style: pw.TextStyle(
                                fontSize: 18,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.red800,
                              ),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Text(
                              '2/159/2, Pirappanvalasai, Nochiyurani, '
                              'Ramanathapuram - 623516.',
                              textAlign: pw.TextAlign.center,
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                            pw.Text(
                              'GSTIN/UIN: 33GABPM2127R1ZG',
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                            pw.Text(
                              'Contact: +91 81244 60427',
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  pw.SizedBox(height: 18),

                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    color: PdfColors.grey200,
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      'PAYMENT RECEIPT',
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),

                  pw.SizedBox(height: 16),

                  _row('Receipt No.', receiptNumber),
                  _row('Receipt Date', dateText),
                  _row('Invoice No.', invoiceNumber),

                  pw.Divider(),

                  pw.Text(
                    'Received From',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),

                  pw.SizedBox(height: 5),

                  pw.Text(
                    payment['buyer_name']?.toString() ?? '',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),

                  pw.Text(
                    payment['buyer_address']?.toString() ?? '',
                    style: const pw.TextStyle(fontSize: 9),
                  ),

                  pw.Text(
                    'Phone: ${payment['buyer_phone'] ?? ''}',
                    style: const pw.TextStyle(fontSize: 9),
                  ),

                  pw.SizedBox(height: 16),
                  pw.Divider(),

                  pw.Text(
                    'Payment Details',
                    style: pw.TextStyle(
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),

                  pw.SizedBox(height: 8),

                  _row(
                    'Payment Mode',
                    payment['payment_mode']?.toString() ?? '',
                  ),

                  _row(
                    'Reference Number',
                    payment['reference_no']?.toString().isNotEmpty == true
                        ? payment['reference_no'].toString()
                        : '-',
                  ),

                  _row(
                    'Payment Amount',
                    'Rs. ${amount.toStringAsFixed(2)}',
                  ),

                  if (payment['notes']?.toString().isNotEmpty == true)
                    _row('Notes', payment['notes'].toString()),

                  pw.SizedBox(height: 12),
                  pw.Divider(),

                  _row(
                    'Invoice Total',
                    'Rs. ${invoiceTotal.toStringAsFixed(2)}',
                  ),

                  _row(
                    'Previous Balance',
                    'Rs. ${previousBalance.toStringAsFixed(2)}',
                  ),

                  pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    color: PdfColors.grey200,
                    child: _row(
                      'Balance After Payment',
                      'Rs. ${balanceAfter.toStringAsFixed(2)}',
                      bold: true,
                    ),
                  ),

                  pw.SizedBox(height: 24),

                  pw.Text(
                    'Received with thanks.',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),

                  pw.SizedBox(height: 30),

                  pw.Align(
                    alignment: pw.Alignment.centerRight,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text(
                          'For NMK Traders',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.red800,
                          ),
                        ),
                        pw.SizedBox(height: 30),
                        pw.Text(
                          'Authorised Signatory',
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    final bytes = await pdf.save();

    await Printing.sharePdf(
      bytes: bytes,
      filename: 'Payment_Receipt_$receiptNumber.pdf',
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static pw.Widget _row(
    String label,
    String value, {
    bool bold = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight:
                    bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight:
                  bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}