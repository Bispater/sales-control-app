import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Clave única de cliente para visitas: RUT normalizado o, si no hay, el
/// nombre en mayúsculas. Igual criterio que el resumen por cliente.
String clienteKey(String rut, String nombre) {
  final r = rut.trim().toUpperCase().replaceAll('.', '');
  if (r.isNotEmpty) return r;
  return nombre.trim().toUpperCase();
}

/// Visitas a clientes marcadas desde la app y compartidas con la web.
class VisitasState extends ChangeNotifier {
  final SupabaseClient _sb = Supabase.instance.client;

  // cliente_key -> última fecha de visita (YYYY-MM-DD)
  final Map<String, String> _ultima = {};
  // cliente_key visitados en el mes/año en curso
  final Set<String> _visitadosMes = {};
  bool cargando = false;

  String _hoyIso() {
    final d = DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String _nuevoId() =>
      'v${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Future<void> cargar() async {
    cargando = true;
    notifyListeners();
    try {
      final data = await _sb
          .from(SupabaseConfig.tablaVisitas)
          .select('cliente_key, fecha')
          .order('fecha', ascending: false);
      _ultima.clear();
      _visitadosMes.clear();
      final hoy = DateTime.now();
      final prefMes =
          '${hoy.year.toString().padLeft(4, '0')}-${hoy.month.toString().padLeft(2, '0')}';
      for (final row in data as List) {
        final m = Map<String, dynamic>.from(row as Map);
        final key = (m['cliente_key'] ?? '').toString();
        final fecha = (m['fecha'] ?? '').toString();
        if (key.isEmpty) continue;
        // Como viene ordenado desc, la primera aparición es la última visita.
        _ultima.putIfAbsent(key, () => fecha);
        if (fecha.startsWith(prefMes)) _visitadosMes.add(key);
      }
    } catch (e) {
      debugPrint('cargar visitas: $e');
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  bool visitadoHoy(String key) => _ultima[key] == _hoyIso();

  String? ultimaVisita(String key) => _ultima[key];

  int get clientesVisitadosMes => _visitadosMes.length;

  /// Alterna la visita de hoy: si ya está visitado hoy la quita, si no la marca.
  Future<void> alternarVisitaHoy(String key, String nombre, String vendedor) async {
    final hoy = _hoyIso();
    final estaHoy = _ultima[key] == hoy;
    if (estaHoy) {
      _ultima.remove(key);
      _visitadosMes.remove(key);
      notifyListeners();
      try {
        await _sb
            .from(SupabaseConfig.tablaVisitas)
            .delete()
            .eq('cliente_key', key)
            .eq('fecha', hoy);
      } catch (e) {
        debugPrint('quitar visita: $e');
      }
    } else {
      _ultima[key] = hoy;
      _visitadosMes.add(key);
      notifyListeners();
      try {
        await _sb.from(SupabaseConfig.tablaVisitas).upsert({
          'id': _nuevoId(),
          'cliente_key': key,
          'cliente_nombre': nombre,
          'vendedor': vendedor,
          'fecha': hoy,
        }, onConflict: 'cliente_key,fecha');
      } catch (e) {
        debugPrint('marcar visita: $e');
      }
    }
  }
}
