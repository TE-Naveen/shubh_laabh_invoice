
class InvoiceItem {
  String description;
  String hsn;
  double? weight;
  double? qty;
  double? rateInclusive;

  InvoiceItem({
    this.description = '',
    this.hsn = '',
    this.weight,
    this.qty,
    this.rateInclusive,
  });

  // User enters rate including 18% GST
  double get rateExclusive {
    return (rateInclusive ?? 0.0) / 1.18;
  }

  // Taxable amount excluding GST
  double get taxableAmount {
    if (qty == null || rateInclusive == null) return 0.0;
    return rateExclusive * qty!;
  }

  // Total item amount including GST
  double get totalAmount {
    if (qty == null || rateInclusive == null) return 0.0;
    return rateInclusive! * qty!;
  }
}