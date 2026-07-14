import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Días laborales por mes (tabla `dias_laborales`), cargados en la web desde
/// Datos. Se usan para proyectar venta y cumplimiento en la app.
class DiasLaboralesState extends ChangeNotifier {
  final SupabaseClient _sb = Supabase.instance.client;
  final Map<int, int> _porMes = {}; // mes(1-12) -> días
  int? anioCargado;

  Future<void> cargarAnio(int anio) async {
    try {
      final data = await _sb
          .from(SupabaseConfig.tablaDiasLaborales)
          .select('mes, dias')
          .eq('anio', anio);
      _porMes.clear();
      for (final row in data as List) {
        final m = Map<String, dynamic>.from(row as Map);
        final mes = (m['mes'] as num?)?.toInt() ?? 0;
        final dias = (m['dias'] as num?)?.toInt() ?? 0;
        if (mes >= 1 && mes <= 12) _porMes[mes] = dias;
      }
      anioCargado = anio;
      notifyListeners();
    } catch (e) {
      debugPrint('cargar dias_laborales: $e');
    }
  }

  /// Días laborales configurados del mes, o 0 si no hay dato.
  int diasDelMes(int mes) => _porMes[mes] ?? 0;
}
