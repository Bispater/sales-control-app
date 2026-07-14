import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

enum TareaTipo { productoFoco, ruta, ventaEspecifica, otro }

enum TareaPrioridad { alta, media, baja }

enum TareaEstado { pendiente, enProgreso, completada }

String tipoLabel(TareaTipo t) => switch (t) {
      TareaTipo.productoFoco => 'Producto Foco',
      TareaTipo.ruta => 'Ruta',
      TareaTipo.ventaEspecifica => 'Venta Específica',
      TareaTipo.otro => 'Otro',
    };

String prioridadLabel(TareaPrioridad p) => switch (p) {
      TareaPrioridad.alta => 'Alta',
      TareaPrioridad.media => 'Media',
      TareaPrioridad.baja => 'Baja',
    };

String estadoLabel(TareaEstado e) => switch (e) {
      TareaEstado.pendiente => 'Pendiente',
      TareaEstado.enProgreso => 'En Progreso',
      TareaEstado.completada => 'Completada',
    };

// ----- Conversión enum <-> texto canónico (compartido con el dashboard) -----
TareaTipo _tipoDesde(String? s) => switch ((s ?? '').toLowerCase()) {
      'producto foco' => TareaTipo.productoFoco,
      'ruta' => TareaTipo.ruta,
      'venta específica' || 'venta especifica' => TareaTipo.ventaEspecifica,
      _ => TareaTipo.otro,
    };

TareaPrioridad _prioridadDesde(String? s) => switch ((s ?? '').toLowerCase()) {
      'alta' => TareaPrioridad.alta,
      'baja' => TareaPrioridad.baja,
      _ => TareaPrioridad.media,
    };

TareaEstado _estadoDesde(String? s) => switch ((s ?? '').toLowerCase()) {
      'en progreso' => TareaEstado.enProgreso,
      'completada' => TareaEstado.completada,
      _ => TareaEstado.pendiente,
    };

class Tarea {
  final String id;
  String titulo;
  String descripcion;
  TareaTipo tipo;
  TareaPrioridad prioridad;
  String vendedor;
  String cliente;
  String fechaVencimiento; // YYYY-MM-DD
  TareaEstado estado;
  String? fechaCompletada;

  Tarea({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.tipo,
    required this.prioridad,
    required this.vendedor,
    required this.cliente,
    required this.fechaVencimiento,
    required this.estado,
    this.fechaCompletada,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'titulo': titulo,
        'descripcion': descripcion,
        'tipo': tipoLabel(tipo),
        'prioridad': prioridadLabel(prioridad),
        'estado': estadoLabel(estado),
        'vendedor': vendedor,
        'cliente': cliente.isEmpty ? null : cliente,
        'fecha_vencimiento': fechaVencimiento.isEmpty ? null : fechaVencimiento,
        'fecha_completada': fechaCompletada,
      };

  factory Tarea.fromMap(Map<String, dynamic> m) => Tarea(
        id: m['id'] as String,
        titulo: m['titulo'] ?? '',
        descripcion: m['descripcion'] ?? '',
        tipo: _tipoDesde(m['tipo'] as String?),
        prioridad: _prioridadDesde(m['prioridad'] as String?),
        vendedor: m['vendedor'] ?? '',
        cliente: m['cliente'] ?? '',
        fechaVencimiento: m['fecha_vencimiento'] ?? '',
        estado: _estadoDesde(m['estado'] as String?),
        fechaCompletada: m['fecha_completada'],
      );
}

/// Tareas compartidas con el dashboard vía la tabla `tareas` de Supabase.
class TareasState extends ChangeNotifier {
  final SupabaseClient _sb = Supabase.instance.client;
  List<Tarea> tareas = [];
  bool cargando = false;

  Future<void> cargar() async {
    cargando = true;
    notifyListeners();
    try {
      final data = await _sb
          .from(SupabaseConfig.tablaTareas)
          .select()
          .order('created_at', ascending: false);
      tareas = (data as List)
          .map((e) => Tarea.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      debugPrint('cargar tareas: $e');
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  String _nuevoId() =>
      't${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  String _hoyIso() {
    final d = DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> agregar({
    required String titulo,
    required String descripcion,
    required TareaTipo tipo,
    required TareaPrioridad prioridad,
    required String vendedor,
    required String cliente,
    required String fechaVencimiento,
  }) async {
    final t = Tarea(
      id: _nuevoId(),
      titulo: titulo,
      descripcion: descripcion,
      tipo: tipo,
      prioridad: prioridad,
      vendedor: vendedor,
      cliente: cliente,
      fechaVencimiento: fechaVencimiento,
      estado: TareaEstado.pendiente,
    );
    tareas.insert(0, t); // optimista
    notifyListeners();
    try {
      await _sb.from(SupabaseConfig.tablaTareas).insert(t.toMap());
    } catch (e) {
      debugPrint('agregar tarea: $e');
    }
  }

  Future<void> ciclarEstado(String id) async {
    final t = tareas.where((x) => x.id == id).firstOrNull;
    if (t == null) return;
    const orden = TareaEstado.values;
    t.estado = orden[(t.estado.index + 1) % orden.length];
    t.fechaCompletada = t.estado == TareaEstado.completada ? _hoyIso() : null;
    notifyListeners();
    try {
      await _sb.from(SupabaseConfig.tablaTareas).update({
        'estado': estadoLabel(t.estado),
        'fecha_completada': t.fechaCompletada,
      }).eq('id', id);
    } catch (e) {
      debugPrint('ciclar estado tarea: $e');
    }
  }

  Future<void> eliminar(String id) async {
    tareas.removeWhere((t) => t.id == id);
    notifyListeners();
    try {
      await _sb.from(SupabaseConfig.tablaTareas).delete().eq('id', id);
    } catch (e) {
      debugPrint('eliminar tarea: $e');
    }
  }

  // Conteos para el panel de métricas.
  int contar(TareaEstado e, {String? vendedor}) => tareas
      .where((t) => t.estado == e && (vendedor == null || t.vendedor == vendedor))
      .length;

  int total({String? vendedor}) =>
      tareas.where((t) => vendedor == null || t.vendedor == vendedor).length;
}
