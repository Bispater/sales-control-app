import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/identidad_state.dart';
import '../state/tareas_state.dart';
import '../widgets/comunes.dart';

const _mesesCorto = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

class TareasScreen extends StatefulWidget {
  const TareasScreen({super.key});

  @override
  State<TareasScreen> createState() => _TareasScreenState();
}

class _TareasScreenState extends State<TareasScreen> {
  String _texto = '';

  @override
  Widget build(BuildContext context) {
    final ts = context.watch<TareasState>();
    final id = context.watch<IdentidadState>();
    final filtroVend = id.esAdmin ? null : id.vendedor;

    var lista = ts.tareas
        .where((t) => filtroVend == null || t.vendedor == filtroVend)
        .toList();
    final t = _texto.toLowerCase().trim();
    if (t.isNotEmpty) {
      lista = lista
          .where((x) =>
              x.titulo.toLowerCase().contains(t) ||
              x.descripcion.toLowerCase().contains(t) ||
              x.vendedor.toLowerCase().contains(t))
          .toList();
    }

    final total = ts.total(vendedor: filtroVend);
    final pend = ts.contar(TareaEstado.pendiente, vendedor: filtroVend);
    final prog = ts.contar(TareaEstado.enProgreso, vendedor: filtroVend);
    final comp = ts.contar(TareaEstado.completada, vendedor: filtroVend);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(
            children: [
              Expanded(child: KpiCard(etiqueta: 'Total', valor: '$total')),
              const SizedBox(width: 8),
              Expanded(child: KpiCard(etiqueta: 'Pendientes', valor: '$pend', colorValor: const Color(0xFFB45309))),
              const SizedBox(width: 8),
              Expanded(child: KpiCard(etiqueta: 'En Progreso', valor: '$prog', colorValor: const Color(0xFF2563EB))),
              const SizedBox(width: 8),
              Expanded(child: KpiCard(etiqueta: 'Cerradas', valor: '$comp', colorValor: const Color(0xFF059669))),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Buscar tareas…',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            onChanged: (v) => setState(() => _texto = v),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ts.cargar(),
            child: lista.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 100),
                      EstadoVacio(
                        titulo: 'Sin tareas',
                        descripcion: 'Desliza hacia abajo para actualizar. Las tareas creadas en la plataforma web aparecerán aquí.',
                        icono: Icons.checklist_outlined,
                      ),
                    ],
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: lista.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _CardTarea(t: lista[i]),
                  ),
          ),
        ),
      ],
    );
  }
}

class _CardTarea extends StatelessWidget {
  final Tarea t;
  const _CardTarea({required this.t});

  String _fechaCorta(String iso) {
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(iso);
    if (m == null) return iso;
    return '${int.parse(m.group(3)!)} ${_mesesCorto[int.parse(m.group(2)!) - 1]} ${m.group(1)}';
  }

  (Color, Color) _tipoColor(TareaTipo tipo) => switch (tipo) {
        TareaTipo.productoFoco => (const Color(0xFFEDE9FE), const Color(0xFF6D28D9)),
        TareaTipo.ruta => (const Color(0xFFE0F2FE), const Color(0xFF0369A1)),
        TareaTipo.ventaEspecifica => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
        TareaTipo.otro => (const Color(0xFFF1F5F9), const Color(0xFF475569)),
      };

  (Color, Color) _prioColor(TareaPrioridad p) => switch (p) {
        TareaPrioridad.alta => (const Color(0xFFFFE4E6), const Color(0xFFBE123C)),
        TareaPrioridad.media => (const Color(0xFFFEF3C7), const Color(0xFFB45309)),
        TareaPrioridad.baja => (const Color(0xFFF1F5F9), const Color(0xFF475569)),
      };

  Tono _tonoEstado(TareaEstado e) => switch (e) {
        TareaEstado.pendiente => Tono.amarillo,
        TareaEstado.enProgreso => Tono.azul,
        TareaEstado.completada => Tono.verde,
      };

  @override
  Widget build(BuildContext context) {
    final completada = t.estado == TareaEstado.completada;
    final (tipoBg, tipoFg) = _tipoColor(t.tipo);
    final (prioBg, prioFg) = _prioColor(t.prioridad);
    final ts = context.read<TareasState>();

    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => ts.ciclarEstado(t.id),
                child: completada
                    ? const CircleAvatar(
                        radius: 12,
                        backgroundColor: Color(0xFF10B981),
                        child: Icon(Icons.check, size: 15, color: Colors.white))
                    : Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: t.estado == TareaEstado.enProgreso
                                ? const Color(0xFF3B82F6)
                                : const Color(0xFFFBBF24),
                            width: 2,
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.titulo,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: completada ? const Color(0xFF94A3B8) : const Color(0xFF0F172A),
                        decoration: completada ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (t.descripcion.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(t.descripcion,
                            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _chip(tipoLabel(t.tipo), tipoBg, tipoFg),
                  const SizedBox(height: 4),
                  _chip(prioridadLabel(t.prioridad), prioBg, prioFg),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (t.vendedor.isNotEmpty)
                _meta(Icons.person_outline, t.vendedor),
              if (t.cliente.isNotEmpty)
                _meta(Icons.storefront_outlined, t.cliente),
              if (t.fechaVencimiento.isNotEmpty)
                _meta(Icons.calendar_today_outlined, 'Vence: ${_fechaCorta(t.fechaVencimiento)}'),
              BadgeTono(estadoLabel(t.estado), tono: _tonoEstado(t.estado)),
              if (completada && t.fechaCompletada != null)
                Text('Completada: ${_fechaCorta(t.fechaCompletada!)}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF059669))),
              InkWell(
                onTap: () => ts.eliminar(t.id),
                child: const Icon(Icons.delete_outline, size: 18, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String texto, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(texto, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
      );

  Widget _meta(IconData icon, String texto) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: const Color(0xFF94A3B8)),
          const SizedBox(width: 4),
          Text(texto, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ],
      );
}
