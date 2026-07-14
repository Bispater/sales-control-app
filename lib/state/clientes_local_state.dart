import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

enum TipoCliente { razonSocial, personaNatural }

String tipoClienteLabel(TipoCliente t) =>
    t == TipoCliente.razonSocial ? 'Razón Social' : 'Persona Natural';

/// Cliente creado desde la app (formulario "Nuevo"). Persistido en la tabla
/// `clientes` de Supabase para que sea visible también en el dashboard web.
class ClienteManual {
  final String id;
  String nombre;
  String rut;
  TipoCliente tipo;
  String contacto;
  String email;
  String telefono;
  String direccion;
  double? lat;
  double? lng;
  double credito;
  String notas;
  String vendedor;

  ClienteManual({
    required this.id,
    required this.nombre,
    required this.rut,
    required this.tipo,
    required this.contacto,
    required this.email,
    required this.telefono,
    required this.direccion,
    required this.lat,
    required this.lng,
    required this.credito,
    required this.notas,
    required this.vendedor,
  });

  bool get tieneGeo => lat != null && lng != null;

  /// Filas de la tabla `clientes` (nombres de columna = claves).
  Map<String, dynamic> toMap() => {
        'id': id,
        'rut': rut,
        'nombre': nombre,
        'tipo': tipo.index,
        'contacto': contacto,
        'email': email,
        'telefono': telefono,
        'direccion': direccion,
        'lat': lat,
        'lng': lng,
        'credito': credito,
        'notas': notas,
        'vendedor': vendedor,
      };

  factory ClienteManual.fromMap(Map<String, dynamic> m) => ClienteManual(
        id: m['id'] as String,
        nombre: m['nombre'] ?? '',
        rut: m['rut'] ?? '',
        tipo: TipoCliente.values[(m['tipo'] ?? 0) as int],
        contacto: m['contacto'] ?? '',
        email: m['email'] ?? '',
        telefono: m['telefono'] ?? '',
        direccion: m['direccion'] ?? '',
        lat: (m['lat'] as num?)?.toDouble(),
        lng: (m['lng'] as num?)?.toDouble(),
        credito: (m['credito'] as num?)?.toDouble() ?? 0,
        notas: m['notas'] ?? '',
        vendedor: m['vendedor'] ?? '',
      );
}

/// Clientes maestros en Supabase (tabla `clientes`). Antes se guardaban solo
/// en SharedPreferences; ahora se sincronizan con la web.
class ClientesLocalState extends ChangeNotifier {
  final SupabaseClient _sb = Supabase.instance.client;

  List<ClienteManual> clientes = [];
  bool cargando = false;
  String? error;

  Future<void> cargar() async {
    cargando = true;
    notifyListeners();
    try {
      final data = await _sb
          .from(SupabaseConfig.tablaClientes)
          .select()
          .order('created_at', ascending: false);
      clientes = (data as List)
          .map((e) => ClienteManual.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      error = null;
    } catch (e) {
      debugPrint('cargar clientes: $e');
      error = e.toString();
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  String _nuevoId() =>
      'c${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Future<void> agregar(ClienteManual c) async {
    // Optimista en memoria; luego persiste en Supabase.
    clientes.insert(0, c);
    notifyListeners();
    try {
      await _sb.from(SupabaseConfig.tablaClientes).upsert(c.toMap());
    } catch (e) {
      debugPrint('agregar cliente: $e');
      error = e.toString();
      notifyListeners();
    }
  }

  ClienteManual nuevo({
    required String nombre,
    required String rut,
    required TipoCliente tipo,
    required String contacto,
    required String email,
    required String telefono,
    required String direccion,
    required double? lat,
    required double? lng,
    required double credito,
    required String notas,
    required String vendedor,
  }) =>
      ClienteManual(
        id: _nuevoId(),
        nombre: nombre,
        rut: rut,
        tipo: tipo,
        contacto: contacto,
        email: email,
        telefono: telefono,
        direccion: direccion,
        lat: lat,
        lng: lng,
        credito: credito,
        notas: notas,
        vendedor: vendedor,
      );

  Future<void> eliminar(String id) async {
    clientes.removeWhere((c) => c.id == id);
    notifyListeners();
    try {
      await _sb.from(SupabaseConfig.tablaClientes).delete().eq('id', id);
    } catch (e) {
      debugPrint('eliminar cliente: $e');
    }
  }
}
