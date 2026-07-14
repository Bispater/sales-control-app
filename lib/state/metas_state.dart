import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Carga las metas mensuales por vendedor (tabla `metas_vendedor`), igual que
/// la web. Se usa para el cumplimiento en Métricas.
class MetasState extends ChangeNotifier {
  final SupabaseClient _sb = Supabase.instance.client;

  int? anioCargado;
  // vendedor(normalizado) -> [12 metas mensuales]
  final Map<String, List<double>> _porVendedor = {};

  String _norm(String s) => s.trim().toUpperCase();

  Future<void> cargarAnio(int anio) async {
    try {
      final data = await _sb
          .from('metas_vendedor')
          .select('vendedor, mes, meta_clp')
          .eq('anio', anio);
      _porVendedor.clear();
      for (final row in data as List) {
        final m = Map<String, dynamic>.from(row as Map);
        final v = _norm((m['vendedor'] ?? '').toString());
        final mes = (m['mes'] ?? 0) as int;
        final meta = (m['meta_clp'] as num?)?.toDouble() ?? 0;
        if (v.isEmpty || mes < 1 || mes > 12) continue;
        final lista = _porVendedor.putIfAbsent(v, () => List<double>.filled(12, 0));
        lista[mes - 1] += meta;
      }
      anioCargado = anio;
    } catch (e) {
      debugPrint('metas_vendedor: $e');
      _porVendedor.clear();
    }
    notifyListeners();
  }

  /// Meta de un vendedor para un mes (1-12).
  double metaMes(String vendedor, int mes) {
    final lista = _porVendedor[_norm(vendedor)];
    if (lista == null || mes < 1 || mes > 12) return 0;
    return lista[mes - 1];
  }

  /// Meta anual del vendedor (suma de los 12 meses).
  double metaAnual(String vendedor) {
    final lista = _porVendedor[_norm(vendedor)];
    if (lista == null) return 0;
    return lista.fold(0, (a, b) => a + b);
  }
}
