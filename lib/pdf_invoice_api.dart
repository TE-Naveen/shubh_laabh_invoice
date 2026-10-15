import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'item_model.dart';
import 'package:number_to_words_english/number_to_words_english.dart';

class PdfInvoiceApi {
  static Future<void> generateAndPrint(
    List<InvoiceItem> items,
    double subtotal,
    double cgst,
    double sgst,
    double roundOff,
    double grandTotal, {
    required int invoiceSequence, // e.g., 1317
    required DateTime invoiceDate, // e.g., DateTime.now()
    String dispatchDocNo = '',
    Uint8List? logoBytes,
    required String eWayBillNo,
    required String buyersOrderNo,
    required String vehicleNo,
    required String destination,
    required String dispatchedThrough,
    required String lorryName,
    required String otherReferences,
    required String creditDays,
  }) async {
    final pdf = pw.Document();

    final ttfFont = pw.Font.helvetica();
    final ttfBoldFont = pw.Font.helveticaBold();

    final customTheme = pw.ThemeData.withFont(
      base: ttfFont,
      bold: ttfBoldFont,
    );

    // Load QR Image from assets
    pw.MemoryImage? qrImage;
    try {
      final ByteData imageData = await rootBundle.load('QR.jpg');
      qrImage = pw.MemoryImage(imageData.buffer.asUint8List());
    } catch (e) {
      // Asset missing fallback
    }

    double totalQty = items.fold(0.0, (sum, item) => sum + (item.qty ?? 0.0));
    String sysDate = DateFormat('dd-MMM-yy').format(invoiceDate);

    // Dynamic Invoice Number Generation
    String invoiceNumber = _generateInvoiceNumber(invoiceSequence, invoiceDate);

    final Map<String, double> hsnTaxableMap = {};
    for (var item in items) {
      final hsnKey = item.hsn.isNotEmpty ? item.hsn : 'N/A';
      hsnTaxableMap[hsnKey] = (hsnTaxableMap[hsnKey] ?? 0.0) + item.totalAmount;
    }

    int amountInt = grandTotal.toInt();
    String amountInWords = amountInt > 0
        ? NumberToWordsEnglish.convert(amountInt).toUpperCase()
        : "ZERO";

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(15),
        theme: customTheme,
        build: (pw.Context context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 1),
            ),
            child: pw.Column(
              children: [
                // 1. HEADER SECTION
                pw.Container(
                  padding: const pw.EdgeInsets.all(6),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(width: 1)),
                  ),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.SizedBox(
                        width: 110,
                        height: 60,
                        child: logoBytes != null
                            ? pw.Image(
                                pw.MemoryImage(logoBytes),
                                fit: pw.BoxFit.contain,
                              )
                            : pw.SizedBox(),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Text(
                              "SHUBH LAABH PLASTIC INDUSTRIES",
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                                color: PdfColors.red800,
                              ),
                            ),
                            pw.Text(
                              "30/4C1, CHINTHAMANI MAIN ROAD, RAAJMAAN NAGAR, MADURAI - 625001",
                              style: const pw.TextStyle(fontSize: 6.5),
                            ),
                            pw.Text(
                              "MSME No : UDYAM-TN-12-0074754 | GSTIN/UIN: 33AEYFS2200Q1ZI",
                              style: const pw.TextStyle(fontSize: 6.5),
                            ),
                            pw.Text(
                              "State Name : Tamil Nadu, Code : 33 | Contact : 0452-2911043, +91-9385361125",
                              style: const pw.TextStyle(fontSize: 6.5),
                            ),
                            pw.Text(
                              "E-Mail : shublaabhplastic@gmail.com",
                              style: const pw.TextStyle(fontSize: 6.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // TITLE
                pw.Container(
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.grey200,
                    border: pw.Border(bottom: pw.BorderSide(width: 0.5)),
                  ),
                  child: pw.Text(
                    "Tax Invoice",
                    style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                  ),
                ),

                // 2. INVOICE META DETAILS GRID (DYNAMIC PARAMETERS)
                pw.Container(
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(width: 0.5)),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Container(
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(bottom: pw.BorderSide(width: 0.5)),
                        ),
                        child: pw.Row(
                          children: [
                            _buildFlexGridCell("Invoice No.\n$invoiceNumber", flex: 2, isBold: true),
                           // _buildFlexGridCell("Dated\n$sysDate", flex: 2, isBold: true),
                            _buildFlexGridCell("E-Way Bill No\n$eWayBillNo", flex: 2),
                            _buildFlexGridCell("Other References\n$otherReferences", flex: 2),
                            _buildFlexGridCell("Vehicle No\n$vehicleNo", flex: 2, isLast: true),
                          ],
                        ),
                      ),
                      pw.Container(
                        decoration: const pw.BoxDecoration(
                          border: pw.Border(bottom: pw.BorderSide(width: 0.5)),
                        ),
                        child: pw.Row(
                          children: [
                            _buildFlexGridCell("Buyer's Order No.\n$buyersOrderNo", flex: 2),
                            _buildFlexGridCell("Dated\n$sysDate", flex: 2),
                            _buildFlexGridCell("Dispatch Doc No.\n$dispatchDocNo", flex: 2),
                            _buildFlexGridCell("Destination\n$destination", flex: 2),
                            _buildFlexGridCell("Dispatched through\n$dispatchedThrough", flex: 2, isLast: true),
                          ],
                        ),
                      ),
                      pw.Row(
                        children: [
                          _buildFlexGridCell(
                              "Mode/Terms of Payment\n* Only Cheque / RTGS / NEFT / G-PAY - No Cash",
                              flex: 4,
                              isBold: true),
                          _buildFlexGridCell("Credit Days\n$creditDays", flex: 2),
                          _buildFlexGridCell("Lorry Name\n$lorryName", flex: 4, isLast: true),
                        ],
                      ),
                    ],
                  ),
                ),

                // 3. CONSIGNEE & BUYER SECTION
                pw.Table(
                  border: pw.TableBorder.all(width: 0.5),
                  children: [
                    pw.TableRow(
                      children: [
                        _buildPartyBox(
                          "Consignee (Ship to)",
                          "Maha Kalidoss-Ramanathapuram",
                          "2/175, North Street, Nochiyurani, Ramanathapuram -623516\nState Name : Tamil Nadu, Code : 33",
                        ),
                        _buildPartyBox(
                          "Buyer (Bill to)",
                          "Maha Kalidoss-Ramanathapuram",
                          "2/175, North Street, Nochiyurani, Ramanathapuram -623516\nState Name : Tamil Nadu, Code : 33\nPh. No : 8124460427\nPlace of Supply : Tamil Nadu",
                        ),
                      ],
                    ),
                  ],
                ),

                // 4. MAIN ITEMS TABLE
                pw.Expanded(
                  child: pw.Table(
                    border: pw.TableBorder.all(width: 0.5),
                    columnWidths: const {
                      0: pw.FixedColumnWidth(20),
                      1: pw.FixedColumnWidth(35),
                      2: pw.FlexColumnWidth(3),
                      3: pw.FixedColumnWidth(40),
                      4: pw.FixedColumnWidth(45),
                      5: pw.FixedColumnWidth(40),
                      6: pw.FixedColumnWidth(40),
                      7: pw.FixedColumnWidth(25),
                      8: pw.FixedColumnWidth(25),
                      9: pw.FixedColumnWidth(50),
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                        children: [
                          _buildTableCell("Sl", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("Wgt-kg\nper pipe", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("Description of Goods", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("HSN/SAC", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("Quantity", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("Rate\n(Incl. Tax)", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("Rate", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("per", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("Disc. %", isHeader: true, align: pw.Alignment.center),
                          _buildTableCell("Amount", isHeader: true, align: pw.Alignment.center),
                        ],
                      ),
                      ...items.asMap().entries.map((entry) {
                        int index = entry.key;
                        InvoiceItem item = entry.value;
                        return pw.TableRow(
                          children: [
                            _buildTableCell('${index + 1}', align: pw.Alignment.center),
                            _buildTableCell(
                              item.weight != null ? item.weight!.toStringAsFixed(3) : "",
                              align: pw.Alignment.centerRight,
                            ),
                            _buildTableCell(item.description, isBold: true),
                            _buildTableCell(item.hsn, align: pw.Alignment.center),
                            _buildTableCell(
                              item.qty != null ? '${item.qty!.toStringAsFixed(2)} NOS' : "",
                              align: pw.Alignment.centerRight,
                              isBold: true,
                            ),
                            _buildTableCell(
                              item.rateInclusive != null ? item.rateInclusive!.toStringAsFixed(2) : "",
                              align: pw.Alignment.centerRight,
                            ),
                            _buildTableCell(
                              item.rateInclusive != null ? item.rateExclusive.toStringAsFixed(2) : "",
                              align: pw.Alignment.centerRight,
                            ),
                            _buildTableCell("NOS", align: pw.Alignment.center),
                            _buildTableCell("", align: pw.Alignment.center),
                            _buildTableCell(
                              (item.qty != null && item.rateInclusive != null)
                                  ? item.totalAmount.toStringAsFixed(2)
                                  : "",
                              align: pw.Alignment.centerRight,
                              isBold: true,
                            ),
                          ],
                        );
                      }),
                      _buildInlineTaxRow("CGST 9%", "9%", cgst.toStringAsFixed(2)),
                      _buildInlineTaxRow("SGST 9%", "9%", sgst.toStringAsFixed(2)),
                      _buildInlineTaxRow("ROUND OFF", "", roundOff.toStringAsFixed(2)),
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                        children: [
                          _buildTableCell(""),
                          _buildTableCell(""),
                          _buildTableCell("Total", align: pw.Alignment.centerRight, isBold: true),
                          _buildTableCell(""),
                          _buildTableCell('${totalQty.toStringAsFixed(2)} NOS', align: pw.Alignment.centerRight, isBold: true),
                          _buildTableCell(""),
                          _buildTableCell(""),
                          _buildTableCell(""),
                          _buildTableCell(""),
                          _buildTableCell('Rs. ${grandTotal.toStringAsFixed(2)}', align: pw.Alignment.centerRight, isBold: true),
                        ],
                      ),
                    ],
                  ),
                ),

                // 5. AMOUNT IN WORDS & BALANCE
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(top: pw.BorderSide(width: 0.5)),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text("Amount Chargeable (in words)", style: const pw.TextStyle(fontSize: 6)),
                          pw.Text(
                            "INR $amountInWords ONLY",
                            style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                          ),
                        ],
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text("E. & O.E", style: const pw.TextStyle(fontSize: 5.5)),
                          pw.Text("Previous Balance : Rs. 0.00", style: const pw.TextStyle(fontSize: 6.5)),
                          pw.Text("Current Balance  : Rs. 0.00", style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),

                // 6. BOTTOM TAX BREAKDOWN TABLE WITH QR CODE IMAGE
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 65,
                      height: 65,
                      padding: const pw.EdgeInsets.all(3),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(width: 0.5),
                      ),
                      child: pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          pw.Text("Scan to Pay", style: pw.TextStyle(fontSize: 5, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 2),
                          qrImage != null
                              ? pw.Image(
                                  qrImage,
                                  height: 45,
                                  width: 45,
                                  fit: pw.BoxFit.contain,
                                )
                              : pw.Container(
                                  height: 45,
                                  width: 45,
                                  decoration: pw.BoxDecoration(
                                    border: pw.Border.all(color: PdfColors.grey400),
                                  ),
                                  child: pw.Center(
                                    child: pw.Text("QR Missing", style: const pw.TextStyle(fontSize: 5)),
                                  ),
                                ),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Table(
                        border: pw.TableBorder.all(width: 0.5),
                        columnWidths: const {
                          0: pw.FixedColumnWidth(50),
                          1: pw.FlexColumnWidth(1),
                          2: pw.FixedColumnWidth(30),
                          3: pw.FixedColumnWidth(45),
                          4: pw.FixedColumnWidth(30),
                          5: pw.FixedColumnWidth(45),
                          6: pw.FixedColumnWidth(55),
                        },
                        children: [
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                            children: [
                              _buildTableCell("HSN/SAC", isHeader: true, align: pw.Alignment.center),
                              _buildTableCell("Taxable Value", isHeader: true, align: pw.Alignment.center),
                              _buildTableCell("CGST Rate", isHeader: true, align: pw.Alignment.center),
                              _buildTableCell("CGST Amount", isHeader: true, align: pw.Alignment.center),
                              _buildTableCell("SGST Rate", isHeader: true, align: pw.Alignment.center),
                              _buildTableCell("SGST Amount", isHeader: true, align: pw.Alignment.center),
                              _buildTableCell("Total Tax Amount", isHeader: true, align: pw.Alignment.center),
                            ],
                          ),
                          ...hsnTaxableMap.entries.map((entry) {
                            double taxableVal = entry.value;
                            double cgstVal = taxableVal * 0.09;
                            double sgstVal = taxableVal * 0.09;
                            return pw.TableRow(
                              children: [
                                _buildTableCell(entry.key, align: pw.Alignment.center),
                                _buildTableCell(taxableVal.toStringAsFixed(2), align: pw.Alignment.centerRight),
                                _buildTableCell("9%", align: pw.Alignment.center),
                                _buildTableCell(cgstVal.toStringAsFixed(2), align: pw.Alignment.centerRight),
                                _buildTableCell("9%", align: pw.Alignment.center),
                                _buildTableCell(sgstVal.toStringAsFixed(2), align: pw.Alignment.centerRight),
                                _buildTableCell((cgstVal + sgstVal).toStringAsFixed(2), align: pw.Alignment.centerRight),
                              ],
                            );
                          }),
                          pw.TableRow(
                            decoration: const pw.BoxDecoration(color: PdfColors.grey100),
                            children: [
                              _buildTableCell("Total", isBold: true, align: pw.Alignment.center),
                              _buildTableCell(subtotal.toStringAsFixed(2), align: pw.Alignment.centerRight, isBold: true),
                              _buildTableCell(""),
                              _buildTableCell(cgst.toStringAsFixed(2), align: pw.Alignment.centerRight, isBold: true),
                              _buildTableCell(""),
                              _buildTableCell(sgst.toStringAsFixed(2), align: pw.Alignment.centerRight, isBold: true),
                              _buildTableCell((cgst + sgst).toStringAsFixed(2), align: pw.Alignment.centerRight, isBold: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // 7. FOOTER DECLARATION & SIGNATURE
                pw.Container(
                  padding: const pw.EdgeInsets.all(4),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text("Company's PAN : AEYFS2200Q", style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold)),
                          pw.SizedBox(height: 2),
                          pw.Text("Declaration:", style: const pw.TextStyle(fontSize: 5.5)),
                          pw.Text("We declare that this invoice shows the actual price of the\ngoods described and that all particulars are true and correct.", style: const pw.TextStyle(fontSize: 5.5)),
                        ],
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text("for SHUBH LAABH PLASTIC INDUSTRIES", style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
                          pw.SizedBox(height: 20),
                          pw.Text("Authorised Signatory", style: const pw.TextStyle(fontSize: 6.5)),
                        ],
                      ),
                    ],
                  ),
                ),

                // JURISDICTION FOOTER
                pw.Container(
                  width: double.infinity,
                  alignment: pw.Alignment.center,
                  padding: const pw.EdgeInsets.symmetric(vertical: 1),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(top: pw.BorderSide(width: 0.5)),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Text("SUBJECT TO MADURAI TAMILNADU JURISDICTION", style: pw.TextStyle(fontSize: 5.5, fontWeight: pw.FontWeight.bold)),
                      pw.Text("This is a Computer Generated Invoice", style: const pw.TextStyle(fontSize: 5)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  // HELPER METHOD FOR INVOICE NUMBER FORMATTING
  static String _generateInvoiceNumber(int sequenceNumber, DateTime date) {
    int startYear = date.month >= 4 ? date.year : date.year - 1;
    int endYear = startYear + 1;

    String startYearShort = (startYear % 100).toString().padLeft(2, '0');
    String endYearShort = (endYear % 100).toString().padLeft(2, '0');
    String formattedSequence = sequenceNumber.toString().padLeft(4, '0');

    return "SLPI-$formattedSequence/$startYearShort-$endYearShort";
  }

  // WIDGET HELPERS
  static pw.Widget _buildFlexGridCell(String text, {int flex = 1, bool isBold = false, bool isLast = false}) {
    return pw.Expanded(
      flex: flex,
      child: pw.Container(
        padding: const pw.EdgeInsets.all(3),
        decoration: pw.BoxDecoration(
          border: pw.Border(
            right: isLast ? pw.BorderSide.none : const pw.BorderSide(width: 0.5),
          ),
        ),
        child: pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 6,
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
      ),
    );
  }

  static pw.Widget _buildPartyBox(String title, String name, String details) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(3),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title, style: const pw.TextStyle(fontSize: 5, color: PdfColors.grey700)),
          pw.Text(name, style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold, color: PdfColors.blue800)),
          pw.Text(details, style: const pw.TextStyle(fontSize: 5.5)),
        ],
      ),
    );
  }

  static pw.Widget _buildTableCell(
    String text, {
    bool isHeader = false,
    bool isBold = false,
    pw.Alignment align = pw.Alignment.centerLeft,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(2),
      alignment: align,
      child: pw.Text(
        text,
        textAlign: align == pw.Alignment.centerRight
            ? pw.TextAlign.right
            : (align == pw.Alignment.center ? pw.TextAlign.center : pw.TextAlign.left),
        style: pw.TextStyle(
          fontSize: 6,
          fontWeight: (isHeader || isBold) ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static pw.TableRow _buildInlineTaxRow(String label, String rate, String amount) {
    return pw.TableRow(
      children: [
        _buildTableCell(""),
        _buildTableCell(""),
        _buildTableCell(label, align: pw.Alignment.centerRight, isBold: true),
        _buildTableCell(""),
        _buildTableCell(""),
        _buildTableCell(""),
        _buildTableCell(rate, align: pw.Alignment.centerRight),
        _buildTableCell(""),
        _buildTableCell(""),
        _buildTableCell(amount, align: pw.Alignment.centerRight, isBold: true),
      ],
    );
  }
}