/// Strict 3-decimal Jordanian Dinar (JOD / فلس) arithmetic and formatting.
class JodFormatter {
  /// Rounds any double strictly to 3 decimal places using integer fils math.
  static double round3(double value) {
    return (value * 1000).round() / 1000.0;
  }

  /// Exact 3-decimal string without currency suffix (e.g. "12.500").
  static String formatNumber(double value) {
    return round3(value).toStringAsFixed(3);
  }

  /// Formats in Jordanian Dinar Arabic format (e.g. "12.500 د.أ").
  static String format(double value) {
    return '${formatNumber(value)} د.أ';
  }

  /// Calculates 5% platform commission with exact 3-decimal rounding.
  static double calculateCommission(double subtotal, {double rate = 0.05}) {
    final subtotalFils = (subtotal * 1000).round();
    final commissionFils = (subtotalFils * rate).round();
    return commissionFils / 1000.0;
  }

  /// Calculates wholesaler net payout = subtotal - commission with exact fils math.
  static double calculateNetPayout(double subtotal, {double rate = 0.05}) {
    final subtotalFils = (subtotal * 1000).round();
    final commissionFils = (subtotalFils * rate).round();
    return (subtotalFils - commissionFils) / 1000.0;
  }

  /// Calculates price per single piece inside a pack.
  static double pricePerPiece(double packPrice, int unitsPerPack) {
    if (unitsPerPack <= 1) return round3(packPrice);
    return round3(packPrice / unitsPerPack);
  }
}
