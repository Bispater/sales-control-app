import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/registro_venta.dart';

/// Port de `services/dataset.service.ts`.
/// Lista años vía RPC y carga un año completo paginando de a [_pageSize]
/// filas, igual que el servicio Angular. Las agregaciones se hacen en las
/// vistas a partir de [registros].
class DatasetState extends ChangeNotifier {
  static const int _pageSize = 1000;
  static const int _batchSize = 1000;

  final SupabaseClient _sb = Supabase.instance.client;

  List<DatasetInfo> aniosDisponibles = [];
  int? anioActivo;
  List<RegistroVenta> registros = [];
  bool cargando = false;
  String? error;

  int get totalRegistros => registros.length;

  /// RPC `listar_anios_dataset`: años cargados con totales.
  Future<List<DatasetInfo>> listarAnios() async {
    try {
      final data = await _sb.rpc(SupabaseConfig.rpcListarAnios);
      final lista = (data as List)
          .map((e) => DatasetInfo.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      aniosDisponibles = lista;
      notifyListeners();
      return lista;
    } catch (e) {
      debugPrint('listar_anios_dataset: $e');
      aniosDisponibles = [];
      notifyListeners();
      return [];
    }
  }

  /// Carga todas las filas de un año, paginando por rango.
  Future<void> cargarAnio(int anio) async {
    cargando = true;
    error = null;
    anioActivo = anio;
    notifyListeners();
    try {
      final todos = <RegistroVenta>[];
      var desde = 0;
      while (true) {
        final data = await _sb
            .from(SupabaseConfig.tablaVentas)
            .select()
            .eq('anio', anio)
            .order('id', ascending: true)
            .range(desde, desde + _pageSize - 1);
        final filas = data as List;
        if (filas.isEmpty) break;
        for (final row in filas) {
          todos.add(RegistroVenta.fromMap(Map<String, dynamic>.from(row as Map)));
        }
        if (filas.length < _pageSize) break;
        desde += _pageSize;
      }
      registros = todos;
    } catch (e) {
      error = e.toString();
      registros = [];
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  /// Carga inicial: lista años y abre el más reciente.
  Future<void> inicializar() async {
    final lista = await listarAnios();
    if (lista.isNotEmpty) {
      await cargarAnio(lista.first.anio);
    } else {
      cargando = false;
      notifyListeners();
    }
  }

  /// Inserta filas en la misma tabla `ventas` (misma fuente de datos que
  /// la web). Reutilizable para una futura carga desde la app.
  Future<void> insertarVentas(List<RegistroVenta> filas) async {
    for (var i = 0; i < filas.length; i += _batchSize) {
      final fin = (i + _batchSize < filas.length) ? i + _batchSize : filas.length;
      final lote = filas.sublist(i, fin).map((r) => r.toMap()).toList();
      await _sb.from(SupabaseConfig.tablaVentas).insert(lote);
    }
    if (filas.isNotEmpty && anioActivo == filas.first.anio) {
      await cargarAnio(anioActivo!);
    }
    await listarAnios();
  }

  /// Inserta una venta (una fila por línea de producto) en la tabla `ventas`
  /// para que sume a los reportes reales, y la agrega en memoria al instante.
  Future<void> registrarVenta(List<RegistroVenta> filas) async {
    if (filas.isEmpty) return;
    await _sb.from(SupabaseConfig.tablaVentas).insert(filas.map((r) => r.toMap()).toList());
    anioActivo ??= filas.first.anio;
    registros = [...registros, ...filas.where((f) => f.anio == anioActivo)];
    notifyListeners();
    await listarAnios();
  }

  /// Aprueba una venta pendiente: cambia su tipo de movimiento a "Venta" en
  /// todas las líneas del documento (en Supabase y en memoria).
  Future<void> aprobarVenta(String numeroDocumento, int anio) async {
    await _sb
        .from(SupabaseConfig.tablaVentas)
        .update({'tipo_movimiento': 'Venta'})
        .eq('numero_documento', numeroDocumento)
        .eq('anio', anio);
    registros = [
      for (final r in registros)
        (r.numeroDocumento == numeroDocumento && r.anio == anio)
            ? RegistroVenta.fromMap({...r.toMap(), 'tipo_movimiento': 'Venta'})
            : r,
    ];
    notifyListeners();
  }

  /// Precio unitario de referencia por producto (promedio histórico) para
  /// autocompletar el formulario de venta desde la base.
  Map<String, double> precioPorProducto() {
    final monto = <String, double>{};
    final unidades = <String, double>{};
    for (final r in registros) {
      final p = r.producto.trim();
      if (p.isEmpty || r.cantidad <= 0) continue;
      monto[p] = (monto[p] ?? 0) + r.ventaTotalBruta;
      unidades[p] = (unidades[p] ?? 0) + r.cantidad;
    }
    final out = <String, double>{};
    for (final p in monto.keys) {
      final u = unidades[p] ?? 0;
      if (u > 0) out[p] = monto[p]! / u;
    }
    return out;
  }

  /// Lista de vendedores presentes en los datos cargados (ordenada).
  List<String> get vendedores {
    final s = <String>{};
    for (final r in registros) {
      final v = r.vendedor.trim();
      if (v.isNotEmpty) s.add(v);
    }
    final lista = s.toList()..sort();
    return lista;
  }
}
