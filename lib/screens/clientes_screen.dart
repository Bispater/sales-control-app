import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/registro_venta.dart';
import '../services/analitica.dart';
import '../state/clientes_local_state.dart';
import '../state/dataset_state.dart';
import '../state/identidad_state.dart';
import '../state/visitas_state.dart';
import '../utils/formato.dart';
import '../widgets/comunes.dart';
import 'form_cliente.dart';

const _pageSize = 24;
const _mesesCorto = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
const _mesesLargo = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
];

/// Heurística RUT chileno: cuerpo >= 50.000.000 => empresa (Razón Social).
bool esRazonSocialRut(String rut) {
  final d = rut.replaceAll(RegExp(r'[^0-9kK]'), '');
  if (d.length < 2) return true;
  final cuerpo = int.tryParse(d.substring(0, d.length - 1)) ?? 0;
  return cuerpo >= 50000000;
}

Widget iconoTipoCliente(bool razonSocial, {double size = 40}) {
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: razonSocial ? const Color(0xFFEFF6FF) : const Color(0xFFEDE9FE),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(
      razonSocial ? Icons.apartment : Icons.person,
      color: razonSocial ? const Color(0xFF2563EB) : const Color(0xFF7C3AED),
      size: size * 0.5,
    ),
  );
}

// ----- Estado del cliente: color + icono (referencia de la web) -----
(Color, Color, IconData) _estadoVisual(EstadoCliente e) => switch (e) {
      EstadoCliente.nuevo => (const Color(0xFFD1FAE5), const Color(0xFF047857), Icons.fiber_new),
      EstadoCliente.activo => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8), Icons.check_circle),
      EstadoCliente.inactivo => (const Color(0xFFFEF3C7), const Color(0xFFB45309), Icons.schedule),
      EstadoCliente.bloqueado => (const Color(0xFFFFE4E6), const Color(0xFFBE123C), Icons.block),
    };

Widget _badgeEstado(EstadoCliente e) {
  final (bg, fg, icon) = _estadoVisual(e);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: fg),
        const SizedBox(width: 4),
        Text(estadoClienteLabel(e),
            style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

class ClientesScreen extends StatefulWidget {
  const ClientesScreen({super.key});

  @override
  State<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends State<ClientesScreen> {
  String _texto = '';
  int _pagina = 0;
  EstadoCliente? _estadoFiltro; // null = todos

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DatasetState>();
    final id = context.watch<IdentidadState>();
    final cl = context.watch<ClientesLocalState>();

    final t = _texto.toLowerCase().trim();

    // Clientes manuales (creados en la app). Se consideran "Nuevo".
    var manuales = cl.clientes
        .where((c) => id.esAdmin || c.vendedor.isEmpty || c.vendedor == id.vendedor)
        .toList();
    if (t.isNotEmpty) {
      manuales = manuales
          .where((c) =>
              c.nombre.toLowerCase().contains(t) ||
              c.rut.toLowerCase().contains(t) ||
              c.email.toLowerCase().contains(t) ||
              c.contacto.toLowerCase().contains(t))
          .toList();
    }
    // Con filtro de estado activo, sólo se muestran manuales si es "Nuevo".
    if (_estadoFiltro != null && _estadoFiltro != EstadoCliente.nuevo) manuales = [];

    if (ds.cargando) return const Center(child: CircularProgressIndicator());

    // Clientes derivados de ventas.
    final base = id.esAdmin
        ? ds.registros
        : ds.registros.where((r) => r.vendedor == id.vendedor).toList();
    var todos = resumenPorCliente(base);
    var filtrados = t.isEmpty
        ? todos
        : todos
            .where((c) =>
                c.nombre.toLowerCase().contains(t) ||
                c.rut.toLowerCase().contains(t) ||
                c.email.toLowerCase().contains(t) ||
                c.comuna.toLowerCase().contains(t))
            .toList();
    if (_estadoFiltro != null) {
      filtrados = filtrados.where((c) => c.estado == _estadoFiltro).toList();
    }

    final facturacion = todos.fold<double>(0, (a, c) => a + c.facturacion);

    final totalPaginas = (filtrados.length / _pageSize).ceil().clamp(1, 1 << 30);
    if (_pagina >= totalPaginas) _pagina = totalPaginas - 1;
    final inicio = _pagina * _pageSize;
    final pageItems = filtrados.skip(inicio).take(_pageSize).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(child: KpiCard(etiqueta: 'Clientes', valor: formatoEntero(todos.length + manuales.length))),
              const SizedBox(width: 10),
              Expanded(
                  child: KpiCard(
                      etiqueta: 'Facturación',
                      valor: formatoCLP(facturacion),
                      colorValor: const Color(0xFF059669))),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Buscar nombre, RUT, email…',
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
                    _pagina = 0;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0F172A)),
                onPressed: () => showFormCliente(context),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Nuevo'),
              ),
            ],
          ),
        ),
        // Filtro por estado
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _chipEstado('Todos', null),
              _chipEstado('Activos', EstadoCliente.activo),
              _chipEstado('Nuevos', EstadoCliente.nuevo),
              _chipEstado('Inactivos', EstadoCliente.inactivo),
              _chipEstado('Bloqueados', EstadoCliente.bloqueado),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: (manuales.isEmpty && pageItems.isEmpty)
              ? const EstadoVacio(
                  titulo: 'Sin clientes',
                  descripcion: 'Crea uno con "Nuevo" o carga ventas para ver tu cartera.',
                  icono: Icons.people_outline,
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: manuales.length + pageItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    if (i < manuales.length) {
                      final c = manuales[i];
                      return _CardManual(
                        c: c,
                        onTap: () => _detalleManual(context, c),
                      );
                    }
                    final c = pageItems[i - manuales.length];
                    return _CardCliente(
                      c: c,
                      onTap: () => _abrirDetalle(context, c, base, cl),
                    );
                  },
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
                Text('Página ${_pagina + 1} de $totalPaginas',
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

  Widget _chipEstado(String label, EstadoCliente? estado) {
    final sel = _estadoFiltro == estado;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: sel,
        onSelected: (_) => setState(() {
          _estadoFiltro = estado;
          _pagina = 0;
        }),
        labelStyle: TextStyle(
            fontSize: 12,
            color: sel ? Colors.white : const Color(0xFF475569),
            fontWeight: FontWeight.w600),
        selectedColor: const Color(0xFF0F172A),
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xFFE2E8F0)),
        showCheckmark: false,
      ),
    );
  }

  void _abrirDetalle(
      BuildContext context, ResumenCliente c, List<RegistroVenta> base, ClientesLocalState cl) {
    // Ficha maestra (contacto/teléfono/crédito) por RUT, si existe.
    final rutNorm = c.rut.trim().toUpperCase().replaceAll('.', '');
    ClienteManual? ficha;
    for (final m in cl.clientes) {
      if (m.rut.trim().toUpperCase().replaceAll('.', '') == rutNorm && rutNorm.isNotEmpty) {
        ficha = m;
        break;
      }
    }
    final delCliente = base
        .where((r) => c.rut.isNotEmpty ? r.clienteRut == c.rut : r.nombreCliente == c.nombre)
        .toList();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _DetalleCliente(c: c, registros: delCliente, ficha: ficha),
    );
  }

  void _detalleManual(BuildContext context, ClienteManual c) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _DetalleManual(c: c),
    );
  }
}

class _CardManual extends StatelessWidget {
  final ClienteManual c;
  final VoidCallback onTap;
  const _CardManual({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final rs = c.tipo == TipoCliente.razonSocial;
    return Tarjeta(
      onTap: onTap,
      child: Row(
        children: [
          iconoTipoCliente(rs, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                Text(
                  [tipoClienteLabel(c.tipo), if (c.rut.isNotEmpty) c.rut].join(' · '),
                  style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
          ),
          if (c.tieneGeo)
            const Icon(Icons.location_on, size: 18, color: Color(0xFF2563EB)),
          const Padding(
            padding: EdgeInsets.only(left: 6),
            child: BadgeTono('Nuevo', tono: Tono.verde),
          ),
        ],
      ),
    );
  }
}

class _DetalleManual extends StatelessWidget {
  final ClienteManual c;
  const _DetalleManual({required this.c});

  Future<void> _abrirMaps() async {
    Uri uri;
    if (c.tieneGeo) {
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${c.lat},${c.lng}');
    } else if (c.direccion.isNotEmpty) {
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(c.direccion)}');
    } else {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final rs = c.tipo == TipoCliente.razonSocial;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              iconoTipoCliente(rs, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nombre,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    Text(tipoClienteLabel(c.tipo),
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (c.rut.isNotEmpty) _linea('RUT', c.rut),
          if (c.contacto.isNotEmpty) _linea('Contacto', c.contacto),
          if (c.email.isNotEmpty) _linea('Correo', c.email),
          if (c.telefono.isNotEmpty) _linea('Teléfono', c.telefono),
          if (c.credito > 0) _linea('Crédito', formatoCLP(c.credito)),
          if (c.direccion.isNotEmpty) _linea('Dirección', c.direccion),
          if (c.notas.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Notas',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            const SizedBox(height: 4),
            Text(c.notas, style: const TextStyle(fontSize: 13, color: Color(0xFF334155))),
          ],
          const SizedBox(height: 16),
          if (c.tieneGeo || c.direccion.isNotEmpty)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
              onPressed: _abrirMaps,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Abrir en Google Maps'),
            ),
        ],
      ),
    );
  }

  Widget _linea(String label, String valor) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
            children: [
              TextSpan(text: '$label: ', style: const TextStyle(color: Color(0xFF64748B))),
              TextSpan(text: valor),
            ],
          ),
        ),
      );
}

class _CardCliente extends StatelessWidget {
  final ResumenCliente c;
  final VoidCallback onTap;
  const _CardCliente({required this.c, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final rs = esRazonSocialRut(c.rut);
    return Tarjeta(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              iconoTipoCliente(rs, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                    if (c.rut.isNotEmpty)
                      Text(c.rut, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                  ],
                ),
              ),
              // Estado del cliente, arriba a la derecha (referencia web).
              _badgeEstado(c.estado),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('Facturación', style: TextStyle(fontSize: 13, color: Color(0xFF64748B))),
              const Spacer(),
              Text(formatoCLP(c.facturacion),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text('${formatoEntero(c.cantidad)} líneas',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
              const Spacer(),
              if (c.comuna.isNotEmpty)
                Flexible(
                  child: Text(c.comuna,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------- Detalle de cliente derivado de ventas ----------------

class _Factura {
  final String documento;
  DateTime? fecha;
  final String vendedor;
  double monto = 0;
  final List<RegistroVenta> lineas = [];
  _Factura({required this.documento, required this.vendedor});
}

class _DetalleCliente extends StatelessWidget {
  final ResumenCliente c;
  final List<RegistroVenta> registros; // sólo del cliente
  final ClienteManual? ficha;
  const _DetalleCliente({required this.c, required this.registros, this.ficha});

  double get _credito => ficha?.credito ?? 0;
  String get _telefono => ficha?.telefono ?? '';
  String get _contacto => ficha?.contacto ?? '';
  String get _direccion =>
      c.direccion.isNotEmpty ? c.direccion : (ficha?.direccion ?? '');

  Future<void> _abrir(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  // Serie de 12 meses terminando en el mes de la última compra.
  List<double> _serie12() {
    final serie = List<double>.filled(12, 0);
    final ref = c.ultimaCompraFecha ?? DateTime.now();
    final meses = <DateTime>[
      for (var i = 11; i >= 0; i--) DateTime(ref.year, ref.month - i, 1),
    ];
    for (final r in registros) {
      if (r.anio <= 0 || r.mes < 1) continue;
      final idx = meses.indexWhere((m) => m.year == r.anio && m.month == r.mes);
      if (idx >= 0) serie[idx] += r.ventaTotalBruta;
    }
    return serie;
  }

  List<String> _labels12() {
    final ref = c.ultimaCompraFecha ?? DateTime.now();
    return [
      for (var i = 11; i >= 0; i--)
        _mesesCorto[DateTime(ref.year, ref.month - i, 1).month - 1],
    ];
  }

  List<_Factura> _ultimasFacturas(int n) {
    final map = <String, _Factura>{};
    for (final r in registros) {
      final doc = r.numeroDocumento.trim();
      final clave = doc.isNotEmpty ? '$doc|${r.sucursal}' : 'SIN|${r.fechaMostrada}';
      final f = map.putIfAbsent(
          clave, () => _Factura(documento: doc, vendedor: r.vendedor.trim()));
      f.monto += r.ventaTotalBruta;
      f.lineas.add(r);
      if (r.anio > 0 && r.mes >= 1 && r.dia >= 1) {
        final fecha = DateTime(r.anio, r.mes, r.dia);
        if (f.fecha == null || fecha.isAfter(f.fecha!)) f.fecha = fecha;
      }
    }
    final lista = map.values.toList()
      ..sort((a, b) =>
          (b.fecha?.millisecondsSinceEpoch ?? 0).compareTo(a.fecha?.millisecondsSinceEpoch ?? 0));
    return lista.take(n).toList();
  }

  List<MapEntry<String, List<double>>> _topProductos(int n) {
    // producto -> [monto, cantidad]
    final map = <String, List<double>>{};
    for (final r in registros) {
      final p = r.producto.trim();
      if (p.isEmpty) continue;
      final v = map.putIfAbsent(p, () => [0, 0]);
      v[0] += r.ventaTotalBruta;
      v[1] += r.cantidad;
    }
    final arr = map.entries.toList()..sort((a, b) => b.value[0].compareTo(a.value[0]));
    return arr.take(n).toList();
  }

  String _fechaLarga(DateTime? d) =>
      d == null ? '—' : '${d.day} de ${_mesesLargo[d.month - 1]} de ${d.year}';

  @override
  Widget build(BuildContext context) {
    final rs = esRazonSocialRut(c.rut);
    final visitas = context.watch<VisitasState>();
    final id = context.watch<IdentidadState>();
    final key = clienteKeyDe(c.rut, c.nombre);
    final visitadoHoy = visitas.visitadoHoy(key);
    final ultimaVisita = visitas.ultimaVisita(key);
    final serie = _serie12();
    final tieneSerie = serie.any((v) => v > 0);
    final facturas = _ultimasFacturas(5);
    final top = _topProductos(10);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          // Encabezado + botón de visita
          Row(
            children: [
              iconoTipoCliente(rs, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.nombre,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    const SizedBox(height: 4),
                    _badgeEstado(c.estado),
                  ],
                ),
              ),
              _BotonVisita(
                visitado: visitadoHoy,
                onTap: () => visitas.alternarVisitaHoy(
                    key, c.nombre, id.vendedor ?? c.vendedorPrincipal),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Contacto con acciones (Gmail / Maps / llamada)
          const Text('Contacto',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 6),
          if (c.rut.isNotEmpty) _linea('RUT', c.rut),
          // Persona de contacto y teléfono vienen de la ficha (app). Se muestran
          // siempre; "—" cuando el cliente no tiene ficha creada.
          _linea('Persona de contacto', _contacto.isNotEmpty ? _contacto : '—'),
          if (_telefono.isNotEmpty)
            _accion(Icons.phone_outlined, _telefono,
                () => _abrir(Uri.parse('tel:$_telefono')))
          else
            _linea('Teléfono', '—'),
          if (c.email.isNotEmpty)
            _accion(Icons.email_outlined, c.email, () => _abrir(Uri.parse(
                'https://mail.google.com/mail/?view=cm&fs=1&to=${c.email}'))),
          if (_direccion.isNotEmpty)
            _accion(Icons.location_on_outlined, _direccion, () => _abrir(Uri.parse(
                'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(_direccion)}'))),
          if (c.vendedorPrincipal.isNotEmpty) _linea('Vendedor', c.vendedorPrincipal),
          const SizedBox(height: 14),

          // Resumen numérico
          Row(
            children: [
              Expanded(child: _resumenBox('Facturado', formatoCLP(c.facturacion), const Color(0xFF047857), const Color(0xFFD1FAE5))),
              const SizedBox(width: 8),
              Expanded(child: _resumenBox('Líneas', formatoEntero(c.cantidad), const Color(0xFF0369A1), const Color(0xFFE0F2FE))),
              const SizedBox(width: 8),
              Expanded(child: _resumenBox('Crédito', _credito > 0 ? formatoCLP(_credito) : '—', const Color(0xFF6D28D9), const Color(0xFFEDE9FE))),
            ],
          ),
          const SizedBox(height: 16),

          // Fechas
          _linea('Fecha de creación (1ª compra)', _fechaLarga(c.primeraCompra)),
          _linea('Última compra', _fechaLarga(c.ultimaCompraFecha)),
          _linea('Última visita',
              ultimaVisita == null ? 'Sin visita' : _fechaVisitaLarga(ultimaVisita)),
          const SizedBox(height: 16),

          // Gráfico de ventas históricas (12 meses)
          const Text('Ventas · Últimos 12 meses',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 8),
          if (!tieneSerie)
            const Text('Sin ventas en los últimos 12 meses.',
                style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)))
          else
            SizedBox(height: 180, child: _GraficoVentas(serie: serie, labels: _labels12())),
          const SizedBox(height: 20),

          // Últimas facturas (5) con popup de detalle
          const Text('Últimas Facturas',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 8),
          if (facturas.isEmpty)
            const Text('Sin facturas registradas.',
                style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)))
          else
            for (final f in facturas)
              _FilaFactura(f: f, onTap: () => _popupFactura(context, f)),
          const SizedBox(height: 20),

          // Top 10 productos
          const Text('Top 10 Productos',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 8),
          if (top.isEmpty)
            const Text('Sin compras registradas.',
                style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)))
          else
            for (var i = 0; i < top.length; i++)
              _FilaTopProducto(
                  rank: i + 1,
                  nombre: top[i].key,
                  monto: top[i].value[0],
                  cantidad: top[i].value[1]),
        ],
      ),
    );
  }

  void _popupFactura(BuildContext context, _Factura f) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(f.documento.isNotEmpty ? 'Factura ${f.documento}' : 'Venta sin documento',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${f.fecha != null ? '${f.fecha!.day} ${_mesesCorto[f.fecha!.month - 1]} ${f.fecha!.year}' : ''}'
                '${f.vendedor.isNotEmpty ? ' · ${f.vendedor}' : ''}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in f.lineas)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.producto.isEmpty ? 'Sin producto' : r.producto,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                  Text('${formatoEntero(r.cantidad)} × ${formatoCLP(r.precioBrutoUnitario)}',
                                      style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                                ],
                              ),
                            ),
                            Text(formatoCLP(r.ventaTotalBruta),
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(formatoCLP(f.monto),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  String _fechaVisitaLarga(String iso) {
    final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(iso);
    if (m == null) return iso;
    return '${int.parse(m.group(3)!)} de ${_mesesLargo[int.parse(m.group(2)!) - 1]} de ${m.group(1)}';
  }

  Widget _linea(String label, String valor) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: RichText(
          text: TextSpan(
            style: const TextStyle(fontSize: 13, color: Color(0xFF334155)),
            children: [
              TextSpan(text: '$label: ', style: const TextStyle(color: Color(0xFF64748B))),
              TextSpan(text: valor),
            ],
          ),
        ),
      );

  Widget _accion(IconData icon, String texto, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF2563EB)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF2563EB))),
              ),
              const Icon(Icons.open_in_new, size: 14, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      );

  Widget _resumenBox(String label, String valor, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Column(
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
            const SizedBox(height: 4),
            Text(valor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: fg)),
          ],
        ),
      );
}

class _BotonVisita extends StatelessWidget {
  final bool visitado;
  final VoidCallback onTap;
  const _BotonVisita({required this.visitado, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: visitado ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check,
                color: visitado ? Colors.white : const Color(0xFF94A3B8), size: 22),
          ),
        ),
        const SizedBox(height: 2),
        Text(visitado ? 'Visitado' : 'Sin visita',
            style: TextStyle(
                fontSize: 10,
                color: visitado ? const Color(0xFF047857) : const Color(0xFF94A3B8))),
      ],
    );
  }
}

class _GraficoVentas extends StatelessWidget {
  final List<double> serie;
  final List<String> labels;
  const _GraficoVentas({required this.serie, required this.labels});

  @override
  Widget build(BuildContext context) {
    final maxY = serie.reduce((a, b) => a > b ? a : b);
    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY * 1.2,
        borderData: FlBorderData(show: false),
        gridData: const FlGridData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(labels[i],
                      style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
              formatoCLP(rod.toY),
              const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < serie.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: serie[i],
                color: const Color(0xFF10B981),
                width: 12,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
              ),
            ]),
        ],
      ),
    );
  }
}

class _FilaFactura extends StatelessWidget {
  final _Factura f;
  final VoidCallback onTap;
  const _FilaFactura({required this.f, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fechaTxt = f.fecha != null
        ? '${f.fecha!.day} ${_mesesCorto[f.fecha!.month - 1]} ${f.fecha!.year}'
        : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              const Icon(Icons.receipt_long_outlined, size: 20, color: Color(0xFF64748B)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(f.documento.isNotEmpty ? 'Factura ${f.documento}' : 'Venta sin documento',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                    Text('$fechaTxt · ${f.lineas.length} ${f.lineas.length == 1 ? 'producto' : 'productos'}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                  ],
                ),
              ),
              Text(formatoCLP(f.monto),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, size: 18, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilaTopProducto extends StatelessWidget {
  final int rank;
  final String nombre;
  final double monto;
  final double cantidad;
  const _FilaTopProducto(
      {required this.rank, required this.nombre, required this.monto, required this.cantidad});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFF1F5F9)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 12,
              backgroundColor: const Color(0xFF0369A1),
              child: Text('$rank',
                  style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Color(0xFF0F172A))),
                  Text('${formatoEntero(cantidad)} unidades',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                ],
              ),
            ),
            Text(formatoCLP(monto),
                style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF047857))),
          ],
        ),
      ),
    );
  }
}
