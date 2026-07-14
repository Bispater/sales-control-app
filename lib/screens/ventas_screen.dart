import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/registro_venta.dart';
import '../state/dataset_state.dart';
import '../state/identidad_state.dart';
import '../utils/formato.dart';
import '../widgets/comunes.dart';

const _meses = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
const _pageSize = 50;

/// Factura agregada (varias líneas con el mismo número de documento).
class _Factura {
  final String numero;
  final String tipoDocumento;
  final String nombreCliente;
  final String clienteRut;
  final String fechaEmision;
  final int anio;
  double monto;
  final bool confirmada;
  final List<RegistroVenta> lineas;

  _Factura({
    required this.numero,
    required this.tipoDocumento,
    required this.nombreCliente,
    required this.clienteRut,
    required this.fechaEmision,
    required this.anio,
    required this.monto,
    required this.confirmada,
    required this.lineas,
  });
}

/// Estado según el tipo de movimiento: cotización/pedido/borrador => pendiente;
/// el resto (venta) => confirmada. Aprobar cambia el movimiento a "Venta".
bool _esConfirmada(RegistroVenta r) {
  final s = r.tipoMovimiento.toLowerCase();
  const pendientes = ['cotiz', 'pedido', 'presupuesto', 'borrador', 'pendiente'];
  return !pendientes.any(s.contains);
}

List<_Factura> _agruparFacturas(List<RegistroVenta> rows) {
  final map = <String, _Factura>{};
  for (final r in rows) {
    final key = r.numeroDocumento.isNotEmpty
        ? '${r.numeroDocumento}|${r.sucursal}'
        : 'sd|${r.nombreCliente}|${r.fechaMostrada}';
    final f = map[key];
    if (f == null) {
      map[key] = _Factura(
        numero: r.numeroDocumento,
        tipoDocumento: r.tipoDocumento,
        nombreCliente: r.nombreCliente,
        clienteRut: r.clienteRut,
        fechaEmision: r.fechaEmision.isNotEmpty ? r.fechaEmision : r.fechaMostrada,
        anio: r.anio,
        monto: r.ventaTotalBruta,
        confirmada: _esConfirmada(r),
        lineas: [r],
      );
    } else {
      f.monto += r.ventaTotalBruta;
      f.lineas.add(r);
    }
  }
  final lista = map.values.toList()
    ..sort((a, b) => b.fechaEmision.compareTo(a.fechaEmision));
  return lista;
}

class VentasScreen extends StatefulWidget {
  const VentasScreen({super.key});

  @override
  State<VentasScreen> createState() => _VentasScreenState();
}

class _VentasScreenState extends State<VentasScreen> {
  String _texto = '';
  String _vendedor = '';
  int _mes = 0;
  String _estado = ''; // '', 'Confirmadas', 'Pendientes'
  int _pagina = 0;

  void _reset() => _pagina = 0;

  List<String> _unicos(List<RegistroVenta> rows, String Function(RegistroVenta) sel) {
    final s = <String>{};
    for (final r in rows) {
      final v = sel(r);
      if (v.isNotEmpty) s.add(v);
    }
    final l = s.toList()..sort();
    return l;
  }

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DatasetState>();
    final id = context.watch<IdentidadState>();

    if (ds.cargando) return const Center(child: CircularProgressIndicator());
    if (ds.registros.isEmpty) {
      return const EstadoVacio(
        titulo: 'Sin datos cargados',
        descripcion: 'Registra una venta con el botón + o carga datos.',
        icono: Icons.receipt_long_outlined,
      );
    }

    final base = id.esAdmin
        ? ds.registros
        : ds.registros.where((r) => r.vendedor == id.vendedor).toList();

    final t = _texto.toLowerCase().trim();
    final filtradas = base.where((r) {
      if (_vendedor.isNotEmpty && r.vendedor != _vendedor) return false;
      if (_mes != 0 && r.mes != _mes) return false;
      if (t.isNotEmpty) {
        final hay = r.nombreCliente.toLowerCase().contains(t) ||
            r.clienteRut.toLowerCase().contains(t) ||
            r.numeroDocumento.toLowerCase().contains(t) ||
            r.tipoDocumento.toLowerCase().contains(t);
        if (!hay) return false;
      }
      return true;
    }).toList();

    var facturas = _agruparFacturas(filtradas);
    if (_estado == 'Confirmadas') {
      facturas = facturas.where((f) => f.confirmada).toList();
    } else if (_estado == 'Pendientes') {
      facturas = facturas.where((f) => !f.confirmada).toList();
    }

    final totalPaginas = (facturas.length / _pageSize).ceil().clamp(1, 1 << 30);
    if (_pagina >= totalPaginas) _pagina = totalPaginas - 1;
    final inicio = _pagina * _pageSize;
    final pageItems = facturas.skip(inicio).take(_pageSize).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Buscar factura, cliente, RUT…',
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
            onChanged: (v) => setState(() {
              _texto = v;
              _reset();
            }),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              if (id.esAdmin)
                _filtroChip('Vendedor', _vendedor, _unicos(base, (r) => r.vendedor),
                    (v) => setState(() {
                          _vendedor = v;
                          _reset();
                        })),
              _filtroChip('Estado', _estado, const ['Confirmadas', 'Pendientes'],
                  (v) => setState(() {
                        _estado = v;
                        _reset();
                      })),
              _filtroMes(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Row(
            children: [
              Text('${formatoEntero(facturas.length)} facturas',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
              const Spacer(),
              if (totalPaginas > 1)
                Text('Página ${_pagina + 1} de $totalPaginas',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
            ],
          ),
        ),
        Expanded(
          child: pageItems.isEmpty
              ? const EstadoVacio(
                  titulo: 'Sin resultados',
                  descripcion: 'No se encontraron facturas con los filtros aplicados.',
                  icono: Icons.search_off,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: pageItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _CardFactura(
                    f: pageItems[i],
                    onTap: () => _abrirDetalle(pageItems[i]),
                  ),
                ),
        ),
        if (totalPaginas > 1)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _pagina == 0 ? null : () => setState(() => _pagina--),
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Anterior'),
                ),
                Text('${inicio + 1}–${inicio + pageItems.length}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                TextButton.icon(
                  onPressed: _pagina >= totalPaginas - 1 ? null : () => setState(() => _pagina++),
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('Siguiente'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _filtroChip(String label, String valor, List<String> opciones,
      ValueChanged<String> onSelect) {
    final activo = valor.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(activo ? Icons.check : Icons.expand_more,
            size: 16, color: activo ? Colors.white : const Color(0xFF64748B)),
        label: Text(activo ? valor : label, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: activo ? const Color(0xFF2563EB) : Colors.white,
        labelStyle: TextStyle(
            fontSize: 12,
            color: activo ? Colors.white : const Color(0xFF334155),
            fontWeight: FontWeight.w500),
        side: BorderSide(color: activo ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0)),
        onPressed: () => _abrirOpciones(label, opciones, valor, onSelect),
      ),
    );
  }

  Widget _filtroMes() {
    final activo = _mes != 0;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: Icon(activo ? Icons.check : Icons.expand_more,
            size: 16, color: activo ? Colors.white : const Color(0xFF64748B)),
        label: Text(activo ? _meses[_mes - 1] : 'Mes'),
        backgroundColor: activo ? const Color(0xFF2563EB) : Colors.white,
        labelStyle: TextStyle(
            fontSize: 12,
            color: activo ? Colors.white : const Color(0xFF334155),
            fontWeight: FontWeight.w500),
        side: BorderSide(color: activo ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0)),
        onPressed: () => _abrirOpciones(
          'Mes',
          [for (var i = 0; i < 12; i++) _meses[i]],
          activo ? _meses[_mes - 1] : '',
          (v) => setState(() {
            _mes = v.isEmpty ? 0 : _meses.indexOf(v) + 1;
            _reset();
          }),
        ),
      ),
    );
  }

  void _abrirOpciones(String titulo, List<String> opciones, String actual,
      ValueChanged<String> onSelect) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.5,
        maxChildSize: 0.9,
        builder: (_, controller) => ListView(
          controller: controller,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(titulo, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            ListTile(
              title: Text('Todos · $titulo'),
              trailing: actual.isEmpty ? const Icon(Icons.check, color: Color(0xFF2563EB)) : null,
              onTap: () {
                onSelect('');
                Navigator.pop(context);
              },
            ),
            const Divider(height: 1),
            for (final o in opciones)
              ListTile(
                title: Text(o),
                trailing: actual == o ? const Icon(Icons.check, color: Color(0xFF2563EB)) : null,
                onTap: () {
                  onSelect(o);
                  Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _abrirDetalle(_Factura f) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _DetalleFactura(f: f),
    );
  }
}

class _CardFactura extends StatelessWidget {
  final _Factura f;
  final VoidCallback onTap;
  const _CardFactura({required this.f, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tarjeta(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  f.numero.isNotEmpty ? 'N° ${f.numero}' : '(sin número)',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                ),
                if (f.tipoDocumento.isNotEmpty)
                  Text(f.tipoDocumento,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                const SizedBox(height: 4),
                Text(
                  f.nombreCliente.isEmpty ? '(sin cliente)' : f.nombreCliente,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF334155)),
                ),
                if (f.fechaEmision.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(f.fechaEmision,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              BadgeTono(f.confirmada ? 'confirmada' : 'pendiente',
                  tono: f.confirmada ? Tono.verde : Tono.amarillo),
              const SizedBox(height: 8),
              Text(formatoCLP(f.monto),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
            ],
          ),
        ],
      ),
    );
  }
}

/// Detalle de una factura: cabecera, productos y (si está pendiente) aprobar.
class _DetalleFactura extends StatefulWidget {
  final _Factura f;
  const _DetalleFactura({required this.f});

  @override
  State<_DetalleFactura> createState() => _DetalleFacturaState();
}

class _DetalleFacturaState extends State<_DetalleFactura> {
  bool _aprobando = false;

  Future<void> _aprobar() async {
    final f = widget.f;
    setState(() => _aprobando = true);
    try {
      await context.read<DatasetState>().aprobarVenta(f.numero, f.anio);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venta aprobada.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _aprobando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo aprobar: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.f;
    final neto = f.monto / 1.19;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.numero.isNotEmpty ? 'N° ${f.numero}' : '(sin número)',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    if (f.tipoDocumento.isNotEmpty)
                      Text(f.tipoDocumento, style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              BadgeTono(f.confirmada ? 'confirmada' : 'pendiente',
                  tono: f.confirmada ? Tono.verde : Tono.amarillo),
            ],
          ),
          const SizedBox(height: 12),
          Text(f.nombreCliente.isEmpty ? '(sin cliente)' : f.nombreCliente,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
          if (f.clienteRut.isNotEmpty)
            Text(f.clienteRut, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          if (f.fechaEmision.isNotEmpty)
            Text('Emisión: ${f.fechaEmision}', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          const SizedBox(height: 16),
          const Text('Productos',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 8),
          for (final l in f.lineas)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.producto.isEmpty ? '(producto)' : l.producto,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '${formatoEntero(l.cantidad)} x ${formatoCLP(l.precioBrutoUnitario)}'
                        '${l.pctDescuento > 0 ? '  ·  -${l.pctDescuento.round()}%' : ''}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      const Spacer(),
                      Text(formatoCLP(l.ventaTotalBruta),
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          _totalRow('Neto', formatoCLP(neto)),
          _totalRow('IVA (19%)', formatoCLP(f.monto - neto)),
          const Divider(height: 20),
          _totalRow('Total', formatoCLP(f.monto), destacado: true),
          const SizedBox(height: 20),
          if (!f.confirmada)
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF059669)),
                onPressed: _aprobando ? null : _aprobar,
                icon: _aprobando
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle_outline),
                label: Text(_aprobando ? 'Aprobando...' : 'Aprobar venta'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String valor, {bool destacado = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: destacado ? 15 : 13,
                    color: const Color(0xFF334155),
                    fontWeight: destacado ? FontWeight.bold : FontWeight.normal)),
            const Spacer(),
            Text(valor,
                style: TextStyle(
                    fontSize: destacado ? 16 : 13,
                    fontWeight: FontWeight.bold,
                    color: destacado ? const Color(0xFF059669) : const Color(0xFF0F172A))),
          ],
        ),
      );
}
