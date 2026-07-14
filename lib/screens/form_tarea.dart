import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/clientes_local_state.dart';
import '../state/dataset_state.dart';
import '../state/identidad_state.dart';
import '../state/tareas_state.dart';

Future<void> showFormTarea(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => const _FormTarea(),
  );
}

class _FormTarea extends StatefulWidget {
  const _FormTarea();

  @override
  State<_FormTarea> createState() => _FormTareaState();
}

class _FormTareaState extends State<_FormTarea> {
  final _titulo = TextEditingController();
  final _descripcion = TextEditingController();
  final _cliente = TextEditingController();
  TareaTipo _tipo = TareaTipo.otro;
  TareaPrioridad _prioridad = TareaPrioridad.media;
  String? _vendedor;
  DateTime? _fecha;
  String? _error;
  bool _clienteAbierto = false;

  @override
  void initState() {
    super.initState();
    final id = context.read<IdentidadState>();
    if (!id.esAdmin) _vendedor = id.vendedor;
  }

  @override
  void dispose() {
    _titulo.dispose();
    _descripcion.dispose();
    _cliente.dispose();
    super.dispose();
  }

  /// Nombres de clientes: manuales (app) + derivados de ventas, únicos y ordenados.
  List<String> _opcionesCliente(BuildContext context) {
    final set = <String>{};
    for (final c in context.read<ClientesLocalState>().clientes) {
      if (c.nombre.trim().isNotEmpty) set.add(c.nombre.trim());
    }
    for (final r in context.read<DatasetState>().registros) {
      final n = r.nombreCliente.trim();
      if (n.isNotEmpty) set.add(n);
    }
    final lista = set.toList()..sort();
    return lista;
  }

  String _fechaIso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _crear() async {
    if (_titulo.text.trim().isEmpty) {
      setState(() => _error = 'El título es obligatorio.');
      return;
    }
    if (_vendedor == null || _vendedor!.isEmpty) {
      setState(() => _error = 'Debes asignar la tarea a un vendedor.');
      return;
    }
    if (_fecha == null) {
      setState(() => _error = 'Indica la fecha de vencimiento.');
      return;
    }
    await context.read<TareasState>().agregar(
          titulo: _titulo.text.trim(),
          descripcion: _descripcion.text.trim(),
          tipo: _tipo,
          prioridad: _prioridad,
          vendedor: _vendedor!,
          cliente: _cliente.text.trim(),
          fechaVencimiento: _fechaIso(_fecha!),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final vendedores = context.watch<DatasetState>().vendedores;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nueva Tarea',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            const SizedBox(height: 16),
            _label('Título *'),
            _campo(_titulo, 'Nombre de la tarea'),
            const SizedBox(height: 12),
            _label('Descripción'),
            _campo(_descripcion, 'Descripción detallada de la tarea', lineas: 3),
            const SizedBox(height: 12),
            _label('Cliente'),
            _buscadorCliente(context),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Tipo de Tarea *'),
                      DropdownButtonFormField<TareaTipo>(
                        initialValue: _tipo,
                        isExpanded: true,
                        decoration: _decDrop(),
                        items: [
                          for (final t in TareaTipo.values)
                            DropdownMenuItem(value: t, child: Text(tipoLabel(t))),
                        ],
                        onChanged: (v) => setState(() => _tipo = v ?? TareaTipo.otro),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Prioridad *'),
                      DropdownButtonFormField<TareaPrioridad>(
                        initialValue: _prioridad,
                        isExpanded: true,
                        decoration: _decDrop(),
                        items: [
                          for (final p in TareaPrioridad.values)
                            DropdownMenuItem(value: p, child: Text(prioridadLabel(p))),
                        ],
                        onChanged: (v) =>
                            setState(() => _prioridad = v ?? TareaPrioridad.media),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _label('Asignar a *'),
            DropdownButtonFormField<String>(
              initialValue: _vendedor,
              isExpanded: true,
              decoration: _decDrop(hint: 'Selecciona un vendedor'),
              items: [
                for (final v in vendedores) DropdownMenuItem(value: v, child: Text(v)),
              ],
              onChanged: (v) => setState(() => _vendedor = v),
            ),
            const SizedBox(height: 12),
            _label('Fecha de vencimiento *'),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final hoy = DateTime.now();
                final d = await showDatePicker(
                  context: context,
                  initialDate: _fecha ?? hoy,
                  firstDate: DateTime(hoy.year - 1),
                  lastDate: DateTime(hoy.year + 3),
                );
                if (d != null) setState(() => _fecha = d);
              },
              child: InputDecorator(
                decoration: _decDrop(),
                child: Text(
                  _fecha == null ? 'dd-mm-aaaa' : _fechaIso(_fecha!),
                  style: TextStyle(
                      color: _fecha == null ? const Color(0xFF94A3B8) : const Color(0xFF0F172A)),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Color(0xFFBE123C), fontSize: 13)),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                    onPressed: _crear,
                    child: const Text('Crear Tarea'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Campo de cliente con buscador: filtra la lista al escribir y permite elegir.
  Widget _buscadorCliente(BuildContext context) {
    final q = _cliente.text.trim().toLowerCase();
    final opciones = _opcionesCliente(context);
    final sugerencias = q.isEmpty
        ? const <String>[]
        : opciones.where((n) => n.toLowerCase().contains(q)).take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _cliente,
          decoration: _decDrop(hint: 'Buscar cliente por nombre…').copyWith(
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: _cliente.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() {
                      _cliente.clear();
                      _clienteAbierto = false;
                    }),
                  ),
          ),
          onChanged: (_) => setState(() => _clienteAbierto = true),
        ),
        if (_clienteAbierto && sugerencias.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            constraints: const BoxConstraints(maxHeight: 200),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final n in sugerencias)
                  ListTile(
                    dense: true,
                    title: Text(n, style: const TextStyle(fontSize: 13)),
                    onTap: () => setState(() {
                      _cliente.text = n;
                      _clienteAbierto = false;
                    }),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
      );

  Widget _campo(TextEditingController c, String hint, {int lineas = 1}) => TextField(
        controller: c,
        maxLines: lineas,
        decoration: _decDrop(hint: hint),
      );

  InputDecoration _decDrop({String? hint}) => InputDecoration(
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      );
}
