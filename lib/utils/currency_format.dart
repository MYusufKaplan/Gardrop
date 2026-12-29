/// Formats Turkish Lira amounts with `.` thousands separator and `,` decimals.
/// Pure Dart implementation so no locale initialization is required.
String formatTry(num amount, {int decimals = 0}) {
  final isNegative = amount < 0;
  final fixed = amount.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0];

  final buffer = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(intPart[i]);
  }

  if (decimals > 0 && parts.length > 1) {
    buffer.write(',');
    buffer.write(parts[1]);
  }

  return isNegative ? '-₺$buffer' : '₺$buffer';
}
