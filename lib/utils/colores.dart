import 'package:flutter/material.dart';

/// Port de `utils/colores.ts` del proyecto Angular: color e iniciales
/// deterministas a partir del nombre, para mantener la misma identidad visual.
const List<Color> _paleta = [
  Color(0xFF2563EB),
  Color(0xFFF97316),
  Color(0xFF10B981),
  Color(0xFF8B5CF6),
  Color(0xFFEF4444),
  Color(0xFF0891B2),
  Color(0xFFEC4899),
  Color(0xFF84CC16),
  Color(0xFFEAB308),
  Color(0xFF14B8A6),
  Color(0xFF6366F1),
  Color(0xFFF43F5E),
];

Color colorPorNombre(String? nombre) {
  if (nombre == null || nombre.isEmpty) return const Color(0xFF64748B);
  int h = 0;
  for (var i = 0; i < nombre.length; i++) {
    h = (h * 31 + nombre.codeUnitAt(i)) & 0xFFFFFFFF;
  }
  return _paleta[h % _paleta.length];
}

String iniciales(String? nombre) {
  if (nombre == null || nombre.trim().isEmpty) return '?';
  final partes =
      nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) {
    final p = partes[0];
    return (p.length >= 2 ? p.substring(0, 2) : p).toUpperCase();
  }
  return (partes.first[0] + partes.last[0]).toUpperCase();
}
