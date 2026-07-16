import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ConsultaEjecutada {
  final String motivo;
  final String sql;
  const ConsultaEjecutada(this.motivo, this.sql);
}

class MensajeChat {
  final String rol; // 'user' | 'assistant'
  final String texto;
  final List<ConsultaEjecutada> consultas;
  final bool error;

  const MensajeChat({
    required this.rol,
    required this.texto,
    this.consultas = const [],
    this.error = false,
  });
}

/// Habla con el Edge Function `chat-ia`, el mismo que usa el dashboard web.
/// La API key y el acceso a la base viven allá; la app sólo manda texto.
class ChatIaState extends ChangeNotifier {
  final List<MensajeChat> _mensajes = [];
  bool _pensando = false;

  List<MensajeChat> get mensajes => List.unmodifiable(_mensajes);
  bool get pensando => _pensando;

  void limpiar() {
    _mensajes.clear();
    notifyListeners();
  }

  Future<void> preguntar(String texto, {String? vendedor}) async {
    final pregunta = texto.trim();
    if (pregunta.isEmpty || _pensando) return;

    _mensajes.add(MensajeChat(rol: 'user', texto: pregunta));
    _pensando = true;
    notifyListeners();

    try {
      // La API no guarda estado: se manda el historial completo cada vez.
      final historial = _mensajes
          .map((m) => {'role': m.rol, 'content': m.texto})
          .toList();

      final res = await Supabase.instance.client.functions.invoke(
        'chat-ia',
        body: {
          'mensajes': historial,
          'hoy': _hoyISO(),
          'vendedor': vendedor,
        },
      );

      final data = res.data as Map<String, dynamic>?;
      if (data == null) {
        _agregarError('Respuesta vacía del asistente.');
        return;
      }
      if (data['error'] != null) {
        _agregarError(data['error'].toString());
        return;
      }

      _mensajes.add(MensajeChat(
        rol: 'assistant',
        texto: (data['respuesta'] ?? '').toString(),
        consultas: ((data['consultas'] as List?) ?? [])
            .map((c) => ConsultaEjecutada(
                  (c['motivo'] ?? '').toString(),
                  (c['sql'] ?? '').toString(),
                ))
            .toList(),
      ));
    } catch (e) {
      debugPrint('chat-ia: $e');
      _agregarError('No pude conectar con el asistente. Revisa tu conexión.');
    } finally {
      _pensando = false;
      notifyListeners();
    }
  }

  void _agregarError(String texto) {
    _mensajes.add(MensajeChat(rol: 'assistant', texto: texto, error: true));
  }

  /// Fecha local del teléfono: el servidor corre en UTC y en Chile eso se corre un día.
  String _hoyISO() {
    final d = DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
