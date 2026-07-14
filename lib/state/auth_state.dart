import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Autenticación con Supabase Auth (correo + contraseña).
class AuthState extends ChangeNotifier {
  final SupabaseClient _sb = Supabase.instance.client;

  AuthState() {
    _sb.auth.onAuthStateChange.listen((_) => notifyListeners());
  }

  Session? get session => _sb.auth.currentSession;
  User? get usuario => _sb.auth.currentUser;
  bool get autenticado => session != null;
  String get email => usuario?.email ?? '';

  /// Nombre del vendedor configurado en los metadatos del usuario (si existe).
  String? get vendedorMeta {
    final v = usuario?.userMetadata?['vendedor'];
    return v is String ? v : null;
  }

  Future<String?> iniciarSesion(String correo, String clave) async {
    try {
      await _sb.auth.signInWithPassword(
        email: correo.trim(),
        password: clave,
      );
      notifyListeners();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'No se pudo iniciar sesión. Revisa tu conexión.';
    }
  }

  Future<void> cerrarSesion() async {
    await _sb.auth.signOut();
    notifyListeners();
  }
}
