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

  double get rateExclusive {
    if (rateInclusive == null) return 0.0;
    return rateInclusive! / 1.18;
  }

  double get totalAmount {
    if (qty == null || rateInclusive == null) return 0.0;
    return rateExclusive * qty!;
  }
}