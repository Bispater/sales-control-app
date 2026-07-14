import 'package:intl/intl.dart';

final NumberFormat _clp = NumberFormat.decimalPattern('es_CL');

/// Equivalente a `formatoCLP` de Angular: "$" + miles con separador es-CL.
String formatoCLP(num? n) {
  final v = (n ?? 0).round();
  return '\$${_clp.format(v)}';
}

/// Entero con separador de miles, sin signo de peso.
String formatoEntero(num? n) => _clp.format((n ?? 0).round());

/// Porcentaje con un decimal: 12.34 -> "12,3%".
String formatoPct(num? n, {int decimales = 1}) {
  final f = NumberFormat.decimalPatternDigits(
    locale: 'es_CL',
    decimalDigits: decimales,
  );
  return '${f.format(n ?? 0)}%';
}
