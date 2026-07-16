import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../state/chat_ia_state.dart';
import '../state/identidad_state.dart';

/// Chat con la IA sobre los datos reales. Pantalla completa: en el teléfono
/// una burbuja flotante compite con la barra inferior.
class ChatIaScreen extends StatefulWidget {
  const ChatIaScreen({super.key});

  @override
  State<ChatIaScreen> createState() => _ChatIaScreenState();
}

class _ChatIaScreenState extends State<ChatIaScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  // Dictado por voz: motor nativo del teléfono, sin costo ni servidor.
  final _voz = SpeechToText();
  bool _vozLista = false;
  bool _escuchando = false;

  static const _sugerencias = [
    '¿Cuánto llevo vendido este mes?',
    '¿Cómo voy contra mi meta?',
    '¿Qué clientes no me compran hace 60 días?',
    '¿Cuáles son mis 5 mejores clientes del año?',
  ];

  @override
  void initState() {
    super.initState();
    _initVoz();
  }

  Future<void> _initVoz() async {
    try {
      _vozLista = await _voz.initialize(
        onStatus: (estado) {
          // El motor avisa 'done'/'notListening' al terminar de escuchar.
          if ((estado == 'done' || estado == 'notListening') && mounted) {
            setState(() => _escuchando = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _escuchando = false);
        },
      );
    } catch (_) {
      _vozLista = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _alternarMic() async {
    // Reintenta inicializar si la primera vez falló (p. ej. permiso recién dado).
    if (!_vozLista) {
      await _initVoz();
      if (!_vozLista) return;
    }
    if (_escuchando) {
      await _voz.stop();
      if (mounted) setState(() => _escuchando = false);
      return;
    }
    setState(() => _escuchando = true);
    await _voz.listen(
      listenOptions: SpeechListenOptions(localeId: 'es_CL', partialResults: true),
      onResult: (r) {
        // Va llenando el campo con lo dictado (resultados parciales incluidos).
        _ctrl.text = r.recognizedWords;
        _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
      },
    );
  }

  @override
  void dispose() {
    _voz.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _alFinal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _enviar(String texto) async {
    if (texto.trim().isEmpty) return;
    final chat = context.read<ChatIaState>();
    final id = context.read<IdentidadState>();
    _ctrl.clear();
    _alFinal();
    // Admin ve todo; un vendedor sólo lo suyo.
    await chat.preguntar(texto, vendedor: id.esAdmin ? null : id.vendedor);
    _alFinal();
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatIaState>();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Asistente',
                style: TextStyle(
                    color: Color(0xFF0F172A), fontSize: 17, fontWeight: FontWeight.bold)),
            Text('Pregunta por tus datos',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
          ],
        ),
        actions: [
          if (chat.mensajes.isNotEmpty)
            IconButton(
              tooltip: 'Nueva conversación',
              icon: const Icon(Icons.refresh, color: Color(0xFF64748B)),
              onPressed: chat.limpiar,
            ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: chat.mensajes.isEmpty
                ? _vacio()
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    itemCount: chat.mensajes.length + (chat.pensando ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (i >= chat.mensajes.length) return _pensando();
                      return _burbuja(chat.mensajes[i]);
                    },
                  ),
          ),
          _entrada(chat.pensando),
        ],
      ),
    );
  }

  Widget _vacio() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
      children: [
        const Center(
          child: CircleAvatar(
            radius: 26,
            backgroundColor: Color(0xFF0F172A),
            child: Icon(Icons.auto_awesome, color: Colors.white, size: 24),
          ),
        ),
        const SizedBox(height: 20),
        const Text('Prueba con algo así:',
            style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
        const SizedBox(height: 10),
        for (final s in _sugerencias)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => _enviar(s),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(s,
                    style: const TextStyle(fontSize: 14, color: Color(0xFF334155))),
              ),
            ),
          ),
      ],
    );
  }

  Widget _burbuja(MensajeChat m) {
    final esUsuario = m.rol == 'user';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: esUsuario ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.85),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: esUsuario
                  ? const Color(0xFF0F172A)
                  : (m.error ? const Color(0xFFFFF1F2) : const Color(0xFFF1F5F9)),
              border: m.error ? Border.all(color: const Color(0xFFFECDD3)) : null,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(esUsuario ? 16 : 4),
                bottomRight: Radius.circular(esUsuario ? 4 : 16),
              ),
            ),
            child: SelectableText(
              m.texto,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: esUsuario
                    ? Colors.white
                    : (m.error ? const Color(0xFF9F1239) : const Color(0xFF1E293B)),
              ),
            ),
          ),
          // Transparencia: qué consultó para responder eso.
          if (m.consultas.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(left: 8, bottom: 8),
                dense: true,
                visualDensity: VisualDensity.compact,
                title: Text(
                  '${m.consultas.length} consulta${m.consultas.length > 1 ? 's' : ''} a la base',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
                children: [
                  for (final c in m.consultas)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.only(left: 10),
                      decoration: const BoxDecoration(
                        border: Border(left: BorderSide(color: Color(0xFFE2E8F0), width: 2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.motivo,
                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                          const SizedBox(height: 4),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Text(c.sql,
                                style: const TextStyle(
                                    fontSize: 10,
                                    fontFamily: 'monospace',
                                    color: Color(0xFF94A3B8))),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _pensando() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF94A3B8)),
      ),
    );
  }

  Widget _entrada(bool pensando) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _enviar,
                    decoration: InputDecoration(
                      hintText: 'Pregunta por cualquier dato…',
                      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                      isDense: true,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // Micrófono: dicta la pregunta con el reconocimiento del teléfono.
                GestureDetector(
                  onTap: pensando ? null : _alternarMic,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _escuchando ? const Color(0xFFFEE2E2) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _escuchando ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Icon(
                      _escuchando ? Icons.mic : Icons.mic_none,
                      color: _escuchando ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: pensando ? null : () => _enviar(_ctrl.text),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: pensando ? const Color(0xFFCBD5E1) : const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.arrow_upward, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _escuchando
                  ? 'Escuchando… habla tu pregunta'
                  : 'Sólo lectura · puede equivocarse, verifica lo importante',
              style: TextStyle(
                fontSize: 10,
                color: _escuchando ? const Color(0xFFDC2626) : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
