import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/registro_venta.dart';
import '../services/analitica.dart';
import '../state/clientes_local_state.dart';
import '../state/dataset_state.dart';
import '../state/identidad_state.dart';
import '../utils/formato.dart';

const _tiposDoc = ['Factura', 'Boleta', 'Nota de Venta', 'Cotización'];

bool _esRazonSocial(String rut) {
  final d = rut.replaceAll(RegExp(r'[^0-9kK]'), '');
  if (d.length < 2) return true;
  final cuerpo = int.tryParse(d.substring(0, d.length - 1)) ?? 0;
  return cuerpo >= 50000000;
}

Future<void> showFormVenta(BuildContext context) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const NuevaVentaPage(), fullscreenDialog: true),
  );
}

class _Linea {
  final TextEditingController producto = TextEditingController();
  final TextEditingController cantidad = TextEditingController(text: '1');
  final TextEditingController precio = TextEditingController();
  final TextEditingController descuento = TextEditingController(text: '0');
  final FocusNode foco = FocusNode();

  double get cant => double.tryParse(cantidad.text.replaceAll(',', '.')) ?? 0;
  double get pu =>
      double.tryParse(precio.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0;
  double get descPct => (double.tryParse(descuento.text.replaceAll(',', '.')) ?? 0).clamp(0, 100);
  double get base => cant * pu;
  double get descMonto => base * descPct / 100;
  double get subtotal => base - descMonto;

  void dispose() {
    producto.dispose();
    cantidad.dispose();
    precio.dispose();
    descuento.dispose();
    foco.dispose();
  }
}

class NuevaVentaPage extends StatefulWidget {
  const NuevaVentaPage({super.key});

  @override
  State<NuevaVentaPage> createState() => _NuevaVentaPageState();
}

class _NuevaVentaPageState extends State<NuevaVentaPage> {
  final _numero = TextEditingController();
  final _cliente = TextEditingController();
  final _rut = TextEditingController();
  final _clienteFoco = FocusNode();

  final List<_Linea> _lineas = [];
  String _tipoDoc = 'Factura';
  bool _confirmada = true;
  String? _vendedor;
  DateTime _fecha = DateTime.now();
  bool _clienteElegido = false;
  bool _dirty = false;
  bool _guardando = false;
  String? _error;
  Map<String, double> _precios = {};

  @override
  void initState() {
    super.initState();
    final id = context.read<IdentidadState>();
    if (!id.esAdmin) _vendedor = id.vendedor;
    _clienteFoco.addListener(() => setState(() {}));
    _agregarLinea();
  }

  @override
  void dispose() {
    _numero.dispose();
    _cliente.dispose();
    _rut.dispose();
    _clienteFoco.dispose();
    for (final l in _lineas) {
      l.dispose();
    }
    super.dispose();
  }

  void _marcar() {
    if (!_dirty) _dirty = true;
  }

  void _agregarLinea() {
    final l = _Linea();
    l.foco.addListener(() => setState(() {}));
    _lineas.add(l);
  }

  double get _total => _lineas.fold(0.0, (a, b) => a + b.subtotal);

  String _fechaIso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  List<({String nombre, String rut})> _clientes(BuildContext context) {
    final ds = context.read<DatasetState>();
    final cl = context.read<ClientesLocalState>();
    final vistos = <String>{};
    final out = <({String nombre, String rut})>[];
    for (final c in cl.clientes) {
      final k = c.nombre.toUpperCase();
      if (c.nombre.isNotEmpty && vistos.add(k)) out.add((nombre: c.nombre, rut: c.rut));
    }
    for (final c in resumenPorCliente(ds.registros)) {
      final k = c.nombre.toUpperCase();
      if (c.nombre.isNotEmpty && vistos.add(k)) out.add((nombre: c.nombre, rut: c.rut));
    }
    out.sort((a, b) => a.nombre.compareTo(b.nombre));
    return out;
  }

  List<String> _productos(BuildContext context) {
    final ds = context.read<DatasetState>();
    final s = <String>{};
    for (final r in ds.registros) {
      final p = r.producto.trim();
      if (p.isNotEmpty) s.add(p);
    }
    final l = s.toList()..sort();
    return l;
  }

  Future<bool> _confirmarSalir() async {
    if (!_dirty) return true;
    final r = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('¿Salir sin guardar?'),
        content: const Text('Tienes cambios sin guardar en esta venta. Si sales se perderán.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Seguir editando')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFBE123C)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  void _seleccionarCliente(String nombre, String rut) {
    setState(() {
      _cliente.text = nombre;
      if (rut.isNotEmpty) _rut.text = rut;
      _clienteElegido = true;
      _marcar();
    });
    _clienteFoco.unfocus();
  }

  void _agregarClienteRapido(String nombre) {
    final est = context.read<ClientesLocalState>();
    final rut = _rut.text.trim();
    est.agregar(est.nuevo(
      nombre: nombre,
      rut: rut,
      tipo: _esRazonSocial(rut) ? TipoCliente.razonSocial : TipoCliente.personaNatural,
      contacto: '',
      email: '',
      telefono: '',
      direccion: '',
      lat: null,
      lng: null,
      credito: 0,
      notas: '',
      vendedor: _vendedor ?? '',
    ));
    _seleccionarCliente(nombre, rut);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Cliente "$nombre" agregado.')),
    );
  }

  Future<void> _guardar() async {
    final itemsValidos = _lineas
        .where((l) => l.producto.text.trim().isNotEmpty && l.subtotal > 0)
        .toList();
    if (_cliente.text.trim().isEmpty) {
      setState(() => _error = 'Indica el cliente.');
      return;
    }
    if (itemsValidos.isEmpty) {
      setState(() => _error = 'Agrega al menos un producto con cantidad y precio.');
      return;
    }
    if (_vendedor == null || _vendedor!.isEmpty) {
      setState(() => _error = 'No se reconoce el vendedor de la sesión.');
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });

    final numero = _numero.text.trim().isNotEmpty
        ? _numero.text.trim()
        : 'M${DateTime.now().millisecondsSinceEpoch}';
    final fechaIso = _fechaIso(_fecha);
    const iva = 1.19;

    final filas = <RegistroVenta>[
      for (final l in itemsValidos)
        RegistroVenta(
          tipoMovimiento: _confirmada ? 'Venta' : 'Cotización',
          tipoDocumento: _tipoDoc,
          numeroDocumento: numero,
          fechaEmision: fechaIso,
          fechaHoraVenta: fechaIso,
          vendedor: _vendedor!,
          nombreCliente: _cliente.text.trim(),
          clienteRut: _rut.text.trim(),
          producto: l.producto.text.trim(),
          cantidad: l.cant,
          precioLista: l.pu,
          precioBrutoUnitario: l.pu,
          precioNetoUnitario: l.pu / iva,
          ventaTotalBruta: l.subtotal,
          ventaTotalNeta: l.subtotal / iva,
          totalImpuestos: l.subtotal - l.subtotal / iva,
          descuentoBruto: l.descMonto,
          pctDescuento: l.descPct,
          anio: _fecha.year,
          mes: _fecha.month,
          dia: _fecha.day,
        ),
    ];

    try {
      await context.read<DatasetState>().registrarVenta(filas);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Venta registrada.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _guardando = false;
          _error = 'No se pudo registrar la venta: ${(e.toString())}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DatasetState>();
    final vendedores = ds.vendedores;
    final id = context.watch<IdentidadState>();
    if (_precios.isEmpty && ds.registros.isNotEmpty) _precios = ds.precioPorProducto();
    final clientes = _clientes(context);
    final productos = _productos(context);

    final qC = _cliente.text.trim().toLowerCase();
    final sugClientes = (_clienteFoco.hasFocus && qC.isNotEmpty && !_clienteElegido)
        ? clientes
            .where((c) => c.nombre.toLowerCase().contains(qC) || c.rut.toLowerCase().contains(qC))
            .take(8)
            .toList()
        : <({String nombre, String rut})>[];
    final clienteExacto = clientes.any((c) => c.nombre.toLowerCase() == qC);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await _confirmarSalir();
        if (salir && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: const Text('Nueva Venta',
              style: TextStyle(color: Color(0xFF0F172A), fontSize: 17, fontWeight: FontWeight.bold)),
          iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _grupo('Tipo de Documento *', DropdownButtonFormField<String>(
                    initialValue: _tipoDoc,
                    isExpanded: true,
                    decoration: _dec(),
                    items: [for (final t in _tiposDoc) DropdownMenuItem(value: t, child: Text(t))],
                    onChanged: (v) => setState(() {
                      _tipoDoc = v ?? 'Factura';
                      _marcar();
                    }),
                  )),
                ),
                const SizedBox(width: 12),
                Expanded(child: _grupo('N° Doc.', _campo(_numero, 'Opcional', tipo: TextInputType.number))),
              ],
            ),
            const SizedBox(height: 12),

            // Cliente con autocompletado
            _label('Cliente *'),
            _campo(_cliente, 'Nombre o razón social',
                foco: _clienteFoco,
                onChanged: (_) => setState(() {
                      _clienteElegido = false;
                      _marcar();
                    })),
            if (sugClientes.isNotEmpty || (qC.isNotEmpty && !clienteExacto && _clienteFoco.hasFocus))
              _panelSugerencias([
                for (final c in sugClientes)
                  _tileSugerencia(
                    icon: Icons.badge_outlined,
                    titulo: c.nombre,
                    subtitulo: c.rut.isNotEmpty ? c.rut : null,
                    onTap: () => _seleccionarCliente(c.nombre, c.rut),
                  ),
                if (qC.isNotEmpty && !clienteExacto)
                  _tileSugerencia(
                    icon: Icons.add_circle_outline,
                    titulo: 'Agregar "${_cliente.text.trim()}"',
                    subtitulo: 'Crear como nuevo cliente',
                    color: const Color(0xFF2563EB),
                    onTap: () => _agregarClienteRapido(_cliente.text.trim()),
                  ),
              ]),
            const SizedBox(height: 12),
            _label('RUT Cliente'),
            _campo(_rut, '12.345.678-9', onChanged: (_) => _marcar()),
            const SizedBox(height: 16),

            // Productos (múltiples líneas)
            Row(
              children: [
                const Text('Productos *',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(() {
                    _agregarLinea();
                    _marcar();
                  }),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Agregar producto'),
                ),
              ],
            ),
            for (var i = 0; i < _lineas.length; i++) _filaLinea(i, productos),
            const SizedBox(height: 8),

            // Total
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                children: [
                  const Text('Total', style: TextStyle(fontSize: 14, color: Color(0xFF334155))),
                  const Spacer(),
                  Text(formatoCLP(_total),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (id.esAdmin) ...[
              _label('Vendedor *'),
              DropdownButtonFormField<String>(
                initialValue: _vendedor,
                isExpanded: true,
                decoration: _dec(hint: 'Selecciona un vendedor'),
                items: [for (final v in vendedores) DropdownMenuItem(value: v, child: Text(v))],
                onChanged: (v) => setState(() {
                  _vendedor = v;
                  _marcar();
                }),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _grupo('Fecha de emisión *', InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _fecha,
                        firstDate: DateTime(_fecha.year - 2),
                        lastDate: DateTime(_fecha.year + 1),
                      );
                      if (d != null) {
                        setState(() {
                          _fecha = d;
                          _marcar();
                        });
                      }
                    },
                    child: InputDecorator(
                      decoration: _dec(),
                      child: Text(_fechaIso(_fecha), style: const TextStyle(color: Color(0xFF0F172A))),
                    ),
                  )),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _grupo('Estado', SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Confirm.')),
                        ButtonSegment(value: false, label: Text('Pend.')),
                      ],
                      selected: {_confirmada},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) => setState(() {
                        _confirmada = s.first;
                        _marcar();
                      }),
                    ),
                  )),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Color(0xFFBE123C), fontSize: 13)),
            ],
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.maybePop(context),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                    onPressed: _guardando ? null : _guardar,
                    child: _guardando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Registrar Venta'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filaLinea(int i, List<String> productos) {
    final l = _lineas[i];
    final q = l.producto.text.trim().toLowerCase();
    final sug = (l.foco.hasFocus && q.isNotEmpty)
        ? productos.where((p) => p.toLowerCase().contains(q)).take(8).toList()
        : <String>[];

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: l.producto,
                    focusNode: l.foco,
                    decoration: _dec(hint: 'Producto / SKU'),
                    onChanged: (_) => setState(_marcar),
                  ),
                ),
                if (_lineas.length > 1)
                  IconButton(
                    onPressed: () => setState(() {
                      _lineas.removeAt(i).dispose();
                      _marcar();
                    }),
                    icon: const Icon(Icons.close, size: 18, color: Color(0xFF94A3B8)),
                  ),
              ],
            ),
            if (sug.isNotEmpty)
              _panelSugerencias([
                for (final p in sug)
                  _tileSugerencia(
                    icon: Icons.inventory_2_outlined,
                    titulo: p,
                    subtitulo: _precios[p] != null ? formatoCLP(_precios[p]) : null,
                    onTap: () {
                      setState(() {
                        l.producto.text = p;
                        final precio = _precios[p];
                        if (precio != null && precio > 0) {
                          l.precio.text = precio.round().toString();
                        }
                        _marcar();
                      });
                      l.foco.unfocus();
                    },
                  ),
              ]),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: l.cantidad,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: _dec(hint: 'Cant.'),
                    onChanged: (_) => setState(_marcar),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: TextField(
                    controller: l.precio,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: _dec(hint: 'Precio'),
                    onChanged: (_) => setState(_marcar),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: l.descuento,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: _dec(hint: '% Desc.'),
                    onChanged: (_) => setState(_marcar),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (l.descPct > 0)
                  Text('Desc. ${formatoCLP(l.descMonto)}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFFBE123C))),
                const Spacer(),
                Text('Subtotal: ${formatoCLP(l.subtotal)}',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _panelSugerencias(List<Widget> hijos) {
    if (hijos.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: hijos),
    );
  }

  Widget _tileSugerencia({
    required IconData icon,
    required String titulo,
    String? subtitulo,
    Color? color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color ?? const Color(0xFF64748B)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          color: color ?? const Color(0xFF0F172A),
                          fontWeight: color != null ? FontWeight.w600 : FontWeight.w500)),
                  if (subtitulo != null)
                    Text(subtitulo, style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grupo(String label, Widget campo) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [_label(label), campo],
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
      );

  Widget _campo(TextEditingController c, String hint,
          {TextInputType? tipo, FocusNode? foco, ValueChanged<String>? onChanged}) =>
      TextField(
        controller: c,
        focusNode: foco,
        keyboardType: tipo,
        onChanged: onChanged,
        decoration: _dec(hint: hint),
      );

  InputDecoration _dec({String? hint}) => InputDecoration(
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
