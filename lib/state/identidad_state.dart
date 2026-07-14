import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Modelo de roles: Admin ve todo el equipo; un vendedor ve solo lo suyo.
/// La identidad se vincula al usuario que inició sesión:
///  - Si el usuario de Supabase tiene `user_metadata.vendedor`, se usa ese.
///  - Si no, se recuerda localmente el vendedor elegido para ese correo.
class IdentidadState extends ChangeNotifier {
  String? _vendedor; // null => Admin
  String? _email;

  String? get vendedor => _vendedor;
  bool get esAdmin => _vendedor == null;
  String get etiqueta => esAdmin ? 'Administrador' : _vendedor!;

  String _clavePrefs(String email) => 'identidad_vendedor:${email.toLowerCase()}';

  /// Vincula la identidad al usuario logueado. Se ejecuta una vez por correo.
  Future<void> vincular(String email, String? metaVendedor) async {
    if (email.isEmpty || _email == email) return;
    _email = email;

    if (metaVendedor != null && metaVendedor.trim().isNotEmpty) {
      _vendedor = metaVendedor.trim();
      notifyListeners();
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    _vendedor = prefs.getString(_clavePrefs(email));
    notifyListeners();
  }

  Future<void> _persistir() async {
    if (_email == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (_vendedor == null) {
      await prefs.remove(_clavePrefs(_email!));
    } else {
      await prefs.setString(_clavePrefs(_email!), _vendedor!);
    }
  }

  void verComoAdmin() {
    if (_vendedor == null) return;
    _vendedor = null;
    _persistir();
    notifyListeners();
  }

  void verComoVendedor(String nombre) {
    if (_vendedor == nombre) return;
    _vendedor = nombre;
    _persistir();
    notifyListeners();
  }

  /// Si el vendedor activo ya no existe en el dataset, vuelve a admin.
  void reconciliar(List<String> vendedoresDisponibles) {
    if (_vendedor != null &&
        vendedoresDisponibles.isNotEmpty &&
        !vendedoresDisponibles.contains(_vendedor)) {
      _vendedor = null;
      notifyListeners();
    }
  }
}
