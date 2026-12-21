// Utilidades de formato para mostrar precios en pesos colombianos ($XX.XXX COP),
// tiempos de impresión (Xh Ym Zs) y fechas en formato 12 horas AM/PM.

/// Convierte un número a formato de pesos colombianos con separador de miles (ej: $3.550 COP).
String fmtCop(num valor) {
  final rounded = valor.round();
  final negative = rounded < 0;
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buffer.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buffer.write('.');
    }
  }
  return '${negative ? '-' : ''}\$${buffer.toString()} COP';
}

String fmtCopShort(num valor) {
  final rounded = valor.round();
  final negative = rounded < 0;
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buffer.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buffer.write('.');
    }
  }
  return '${negative ? '-' : ''}\$${buffer.toString()}';
}

String fmtDecimal(num valor, {int maxDecimals = 2}) {
  if (valor == valor.roundToDouble()) {
    return valor.round().toString();
  }
  String s = valor.toStringAsFixed(maxDecimals);
  while (s.contains('.') && (s.endsWith('0') || s.endsWith('.'))) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// Convierte texto numérico con coma, punto o símbolo $ a double sin lanzar errores.
double parseDoubleSafe(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  final clean = value
      .toString()
      .trim()
      .replaceAll('\$', '')
      .replaceAll('COP', '')
      .replaceAll(' ', '')
      .replaceAll(',', '.');
  if (clean.isEmpty) return fallback;
  return double.tryParse(clean) ?? fallback;
}

int parseIntSafe(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.round();
  return parseDoubleSafe(value, fallback.toDouble()).round();
}

/// Convierte horas decimales en texto legible (ej: 1.5 -> "1h 30m 0s").
String fmtTiempo(double horasTotales) {
  final totalSeg = (horasTotales * 3600).round().clamp(0, 99999999);
  final h = totalSeg ~/ 3600;
  final m = (totalSeg % 3600) ~/ 60;
  final s = totalSeg % 60;
  return '${h}h ${m}m ${s}s';
}

({int horas, int minutos, int segundos}) splitHoras(double horasTotales) {
  final totalSeg = (horasTotales * 3600).round().clamp(0, 99999999);
  return (
    horas: totalSeg ~/ 3600,
    minutos: (totalSeg % 3600) ~/ 60,
    segundos: totalSeg % 60,
  );
}

String fmtFechaAhora12h([DateTime? dt]) {
  final now = dt ?? DateTime.now();
  final y = now.year.toString().padLeft(4, '0');
  final mo = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  final ampm = now.hour >= 12 ? 'PM' : 'AM';
  int h = now.hour % 12;
  if (h == 0) h = 12;
  final mi = now.minute.toString().padLeft(2, '0');
  return '$y-$mo-$d ${h.toString().padLeft(2, '0')}:$mi $ampm';
}

String fmtTodayIso([DateTime? dt]) {
  final now = dt ?? DateTime.now();
  final y = now.year.toString().padLeft(4, '0');
  final mo = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  return '$y-$mo-$d';
}
