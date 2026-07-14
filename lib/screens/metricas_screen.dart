import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/registro_venta.dart';
import '../state/dataset_state.dart';
import '../state/dias_laborales_state.dart';
import '../state/identidad_state.dart';
import '../state/metas_state.dart';
import '../state/tareas_state.dart';
import '../utils/formato.dart';
import '../widgets/avatar.dart';
import '../widgets/comunes.dart';

const _mesesLargo = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'
];

class MetricasScreen extends StatefulWidget {
  const MetricasScreen({super.key});

  @override
  State<MetricasScreen> createState() => _MetricasScreenState();
}

class _MetricasScreenState extends State<MetricasScreen> {
  int? _mesSel; // null = último mes con actividad

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DatasetState>();
    final id = context.watch<IdentidadState>();
    final metas = context.watch<MetasState>();
    final ts = context.watch<TareasState>();
    final dias = context.watch<DiasLaboralesState>();

    if (ds.cargando) return const Center(child: CircularProgressIndicator());

    // Carga días laborales del año activo (una vez por año).
    final anio = ds.anioActivo;
    if (anio != null && dias.anioCargado != anio) {
      WidgetsBinding.instance.addPostFrameCallback((_) => dias.cargarAnio(anio));
    }

    final vendedor = id.esAdmin ? null : id.vendedor;
    final base = vendedor == null
        ? ds.registros
        : ds.registros.where((r) => r.vendedor == vendedor).toList();

    final mesObjetivo = _mesSel ?? _ultimoMesConActividad(base);
    final m = _calcular(base, metas, dias, vendedor, mesObjetivo, anio);
    final nuevos = _clientesNuevos(base, mesObjetivo, anio);
    final focos = _coberturaFoco(base, mesObjetivo);
    final cobranza = _cobranza(base);
    final totalMora = cobranza.fold<double>(0, (a, it) => a + it.moraClp);

    final pend = ts.contar(TareaEstado.pendiente, vendedor: vendedor);
    final prog = ts.contar(TareaEstado.enProgreso, vendedor: vendedor);
    final comp = ts.contar(TareaEstado.completada, vendedor: vendedor);
    final totalT = ts.total(vendedor: vendedor);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Encabezado de identidad + selector de mes
        Tarjeta(
          child: Row(
            children: [
              if (vendedor != null)
                Avatar(nombre: vendedor, size: 48)
              else
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: Color(0xFF0F172A),
                  child: Icon(Icons.shield_outlined, color: Colors.white),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vendedor ?? 'Equipo completo',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(999)),
                      child: Text(vendedor == null ? 'Administrador' : 'Vendedor',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
              // Selector de mes
              DropdownButton<int>(
                value: mesObjetivo,
                underline: const SizedBox.shrink(),
                items: [
                  for (var i = 1; i <= 12; i++)
                    DropdownMenuItem(value: i, child: Text(_mesesLargo[i - 1])),
                ],
                onChanged: (v) => setState(() => _mesSel = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Cards de color (Ventas Brutas / Meta / Cumplimiento / Margen)
        Row(
          children: [
            Expanded(child: _cardColor('Ventas Brutas', formatoCLP(m.ventasBrutas), const Color(0xFF2563EB))),
            const SizedBox(width: 10),
            Expanded(child: _cardColor('Meta Mensual', m.meta > 0 ? formatoCLP(m.meta) : '—', const Color(0xFF7C3AED))),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _cardColor('Cumplimiento', m.meta > 0 ? '${m.cumplimiento.round()}%' : '—', const Color(0xFF059669))),
            const SizedBox(width: 10),
            Expanded(child: _cardColor('Margen', formatoPct(m.margenPct), const Color(0xFFEA580C))),
          ],
        ),
        const SizedBox(height: 12),

        // Estado de tareas
        Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.checklist_rounded, size: 18, color: Color(0xFF0F172A)),
                  const SizedBox(width: 8),
                  const Text('Cumplimiento de Tareas',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  const Spacer(),
                  Text('$totalT en total', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _miniTarea('Pendientes', pend, const Color(0xFFB45309), const Color(0xFFFEF3C7))),
                  const SizedBox(width: 8),
                  Expanded(child: _miniTarea('Abiertas', prog, const Color(0xFF0369A1), const Color(0xFFE0F2FE))),
                  const SizedBox(width: 8),
                  Expanded(child: _miniTarea('Cerradas', comp, const Color(0xFF047857), const Color(0xFFD1FAE5))),
                ],
              ),
              const SizedBox(height: 10),
              BarraProgreso(
                valor: totalT > 0 ? comp / totalT * 100 : 0,
                color: const Color(0xFF10B981),
              ),
              const SizedBox(height: 4),
              Text(
                totalT > 0 ? '${(comp / totalT * 100).round()}% completadas' : 'Sin tareas asignadas',
                style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Métricas de desempeño (incluye proyecciones)
        Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Métricas de Desempeño',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 8),
              _fila('Ventas Netas', formatoCLP(m.ventasNetas), const Color(0xFF059669)),
              _fila('Margen de Venta', '${formatoCLP(m.margen)}  (${formatoPct(m.margenPct)})', const Color(0xFF6D28D9)),
              _fila('Ventas Brutas Proyectadas', formatoCLP(m.ventasBrutasProy), const Color(0xFF2563EB)),
              _fila('Cumplimiento Proyectado', m.meta > 0 ? '${m.cumplimientoProy.round()}%' : '—',
                  m.cumplimientoProy >= 100 ? const Color(0xFF059669) : const Color(0xFF0369A1)),
              _fila(
                  'Venta Diaria Necesaria',
                  m.metaCumplida
                      ? 'Meta cumplida'
                      : (m.ventaDiariaNec > 0 ? formatoCLP(m.ventaDiariaNec) : '—'),
                  m.metaCumplida ? const Color(0xFF0369A1) : const Color(0xFF0F172A)),
              if (m.meta > 0)
                _fila('Diferencia vs Meta',
                    '${m.ventasBrutas - m.meta >= 0 ? '+' : ''}${formatoCLP(m.ventasBrutas - m.meta)}',
                    m.ventasBrutas - m.meta >= 0 ? const Color(0xFF059669) : const Color(0xFFBE123C)),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Clientes nuevos del mes
        Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.person_add_alt_1, size: 18, color: Color(0xFF047857)),
                  const SizedBox(width: 8),
                  const Text('Clientes Nuevos del Mes',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  const Spacer(),
                  Text('${nuevos.length}',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF047857))),
                ],
              ),
              const SizedBox(height: 8),
              if (nuevos.isEmpty)
                const Text('Sin clientes nuevos en este mes.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)))
              else
                for (final n in nuevos.take(10))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        const Icon(Icons.circle, size: 8, color: Color(0xFF10B981)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(n,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, color: Color(0xFF334155))),
                        ),
                      ],
                    ),
                  ),
              if (nuevos.length > 10)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('y ${nuevos.length - 10} más…',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Cobertura Producto Foco (top 3 por venta del mes)
        Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.inventory_2_outlined, size: 18, color: Color(0xFF0F172A)),
                  SizedBox(width: 8),
                  Text('Cobertura Producto Foco',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                ],
              ),
              const SizedBox(height: 2),
              const Text('Top 3 productos por venta del mes',
                  style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
              const SizedBox(height: 10),
              if (focos.isEmpty)
                const Text('Sin ventas en el mes.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)))
              else
                for (final f in focos) _FocoTile(f: f),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Detalle de Cobranza (demo hasta integrar Bsale)
        Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFBE123C)),
                  const SizedBox(width: 8),
                  const Text('Detalle de Cobranza',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  const Spacer(),
                  Text(formatoCLP(totalMora),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFFBE123C))),
                ],
              ),
              const SizedBox(height: 2),
              const Text('Datos de ejemplo · pendiente integración con Bsale',
                  style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
              const SizedBox(height: 10),
              if (cobranza.isEmpty)
                const Text('Sin datos de cobranza.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF94A3B8)))
              else ...[
                Row(
                  children: const [
                    Expanded(flex: 3, child: Text('Cliente', style: _thStyle)),
                    Expanded(child: Text('Días', textAlign: TextAlign.right, style: _thStyle)),
                    Expanded(child: Text('%', textAlign: TextAlign.right, style: _thStyle)),
                    Expanded(flex: 2, child: Text('Mora', textAlign: TextAlign.right, style: _thStyle)),
                  ],
                ),
                const Divider(height: 12),
                for (final it in cobranza)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(it.cliente,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
                        ),
                        Expanded(child: Text('${it.dias}', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
                        Expanded(child: Text('${it.porcentaje}%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
                        Expanded(
                          flex: 2,
                          child: Text(formatoCLP(it.moraClp),
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFBE123C))),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  int _ultimoMesConActividad(List<RegistroVenta> base) {
    var mes = 0;
    for (final r in base) {
      if (r.mes > mes) mes = r.mes;
    }
    return mes == 0 ? DateTime.now().month : mes;
  }

  // Nombres de clientes cuya primera compra cae en el mes/año objetivo.
  List<String> _clientesNuevos(List<RegistroVenta> base, int mes, int? anio) {
    final primera = <String, DateTime>{};
    final nombre = <String, String>{};
    for (final r in base) {
      if (r.anio <= 0 || r.mes < 1 || r.dia < 1) continue;
      final id = r.clienteRut.trim().isNotEmpty ? r.clienteRut.trim() : r.nombreCliente.trim();
      if (id.isEmpty) continue;
      final f = DateTime(r.anio, r.mes, r.dia);
      final prev = primera[id];
      if (prev == null || f.isBefore(prev)) primera[id] = f;
      nombre.putIfAbsent(id, () => r.nombreCliente.isNotEmpty ? r.nombreCliente : id);
    }
    final anioRef = anio ?? DateTime.now().year;
    final out = <String>[];
    primera.forEach((id, f) {
      if (f.year == anioRef && f.month == mes) out.add(nombre[id] ?? id);
    });
    out.sort();
    return out;
  }

  int _diasSemana(int anio, int mes, int hasta) {
    var n = 0;
    for (var d = 1; d <= hasta; d++) {
      final dow = DateTime(anio, mes, d).weekday; // 6=sáb, 7=dom
      if (dow != 6 && dow != 7) n++;
    }
    return n;
  }

  _Metricas _calcular(List<RegistroVenta> base, MetasState metas, DiasLaboralesState dias,
      String? vendedor, int mesObjetivo, int? anioActivo) {
    double vb = 0, vn = 0, mg = 0;
    int lineas = 0;
    for (final r in base) {
      if (r.mes == mesObjetivo) {
        vb += r.ventaTotalBruta;
        vn += r.ventaTotalNeta;
        mg += r.margen;
        lineas++;
      }
    }

    double meta = 0;
    if (vendedor != null) {
      meta = metas.metaMes(vendedor, mesObjetivo);
    } else {
      final vendedores = <String>{for (final r in base) r.vendedor.trim()}..remove('');
      for (final v in vendedores) {
        meta += metas.metaMes(v, mesObjetivo);
      }
    }

    // ----- Proyección por días laborales -----
    final hoy = DateTime.now();
    final anio = anioActivo ?? hoy.year;
    final diasMes = DateTime(anio, mesObjetivo + 1, 0).day;
    final totalLab = dias.diasDelMes(mesObjetivo) > 0
        ? dias.diasDelMes(mesObjetivo)
        : _diasSemana(anio, mesObjetivo, diasMes);

    double factor;
    int diaCorte;
    if (anio == hoy.year && mesObjetivo == hoy.month) {
      diaCorte = hoy.day; // mes en curso
    } else if (anio < hoy.year || (anio == hoy.year && mesObjetivo < hoy.month)) {
      diaCorte = diasMes; // mes pasado (completo)
    } else {
      diaCorte = 0; // mes futuro
    }
    final transcurridos = diaCorte > 0
        ? _diasSemana(anio, mesObjetivo, diaCorte).clamp(0, totalLab)
        : 0;
    if (diaCorte >= diasMes) {
      factor = 1; // mes completo
    } else if (diaCorte == 0) {
      factor = 0; // futuro
    } else {
      factor = transcurridos > 0 ? totalLab / transcurridos : 0;
    }

    final ventasBrutasProy = vb * factor;
    final cumplimientoProy = meta > 0 ? ventasBrutasProy / meta * 100 : 0;
    final diasRestantes = (totalLab - transcurridos).clamp(0, totalLab);
    final metaCumplida = meta > 0 && vb >= meta;
    final ventaDiariaNec = (!metaCumplida && meta > 0 && diasRestantes > 0)
        ? (meta - vb) / diasRestantes
        : 0.0;

    return _Metricas(
      mes: mesObjetivo,
      ventasBrutas: vb,
      ventasNetas: vn,
      margen: mg,
      lineas: lineas,
      meta: meta,
      margenPct: vb > 0 ? mg / vb * 100 : 0,
      cumplimiento: meta > 0 ? vb / meta * 100 : 0,
      ventasBrutasProy: ventasBrutasProy,
      cumplimientoProy: cumplimientoProy.toDouble(),
      ventaDiariaNec: ventaDiariaNec,
      metaCumplida: metaCumplida,
    );
  }

  // Cobertura de los top 3 productos por venta bruta del mes (igual que la web).
  List<_FocoCob> _coberturaFoco(List<RegistroVenta> base, int mes) {
    final delMes = base.where((r) => r.mes == mes).toList();
    if (delMes.isEmpty) return [];
    // Total de clientes (distintos) de la cartera del vendedor.
    final totalClientes = <String>{
      for (final r in base)
        (r.clienteRut.trim().isNotEmpty ? r.clienteRut.trim() : r.nombreCliente.trim())
    }..remove('');

    final tot = <String, double>{};
    for (final r in delMes) {
      final p = r.producto.trim();
      if (p.isEmpty) continue;
      tot[p] = (tot[p] ?? 0) + r.ventaTotalBruta;
    }
    final top = tot.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final focos = top.take(3).map((e) => e.key).toList();

    return focos.map((foco) {
      double vb = 0, mg = 0;
      final clientes = <String>{};
      for (final r in delMes) {
        if (r.producto.trim() != foco) continue;
        vb += r.ventaTotalBruta;
        mg += r.margen;
        final id = r.clienteRut.trim().isNotEmpty ? r.clienteRut.trim() : r.nombreCliente.trim();
        if (id.isNotEmpty) clientes.add(id);
      }
      return _FocoCob(
        foco: foco,
        ventasBrutas: vb,
        margenPct: vb > 0 ? mg / vb * 100 : 0,
        clientesConProducto: clientes.length,
        totalClientes: totalClientes.length,
        cobertura: totalClientes.isNotEmpty ? clientes.length / totalClientes.length * 100 : 0,
      );
    }).toList();
  }

  // Cobranza DEMO determinista, portada de la web (pendiente integración Bsale).
  List<_CobItem> _cobranza(List<RegistroVenta> base) {
    final porCliente = <String, _AccCob>{};
    for (final r in base) {
      final nombre = r.nombreCliente.trim().isEmpty ? 'Cliente' : r.nombreCliente.trim();
      final key = (r.clienteRut.trim().isNotEmpty ? r.clienteRut.trim() : nombre);
      final acc = porCliente.putIfAbsent(key, () => _AccCob(nombre));
      acc.bruta += r.ventaTotalBruta;
    }
    int hash(String s) {
      var h = 0;
      for (var i = 0; i < s.length; i++) {
        h = (h * 31 + s.codeUnitAt(i)) & 0xFFFFFFFF;
      }
      return h;
    }
    final ordenados = porCliente.entries.toList()
      ..sort((a, b) => b.value.bruta.compareTo(a.value.bruta));
    var enMora = ordenados.where((e) => hash(e.key) % 5 < 2).toList();
    if (enMora.length < 3) enMora = ordenados.take(3.clamp(0, ordenados.length)).toList();
    final items = <_CobItem>[];
    for (final e in enMora) {
      final h = hash(e.key);
      final dias = 15 + (h % 106);
      final moraClp = (e.value.bruta.abs() * (0.15 + (h % 40) / 100)).round().toDouble();
      if (moraClp <= 0) continue;
      items.add(_CobItem(
        cliente: e.value.cliente,
        dias: dias,
        porcentaje: (dias / 120 * 100).round().clamp(0, 100),
        moraClp: moraClp,
      ));
    }
    items.sort((a, b) => b.moraClp.compareTo(a.moraClp));
    return items.take(6).toList();
  }

  Widget _cardColor(String label, String valor, Color color) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(valor,
                  maxLines: 1,
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

  Widget _miniTarea(String label, int n, Color fg, Color bg) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Column(
          children: [
            Text('$n', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: fg)),
            Text(label, style: TextStyle(fontSize: 11, color: fg, fontWeight: FontWeight.w500)),
          ],
        ),
      );

  Widget _fila(String label, String valor, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: Color(0xFF334155)))),
            Text(valor, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      );
}

class _Metricas {
  final int mes;
  final double ventasBrutas;
  final double ventasNetas;
  final double margen;
  final int lineas;
  final double meta;
  final double margenPct;
  final double cumplimiento;
  final double ventasBrutasProy;
  final double cumplimientoProy;
  final double ventaDiariaNec;
  final bool metaCumplida;

  _Metricas({
    required this.mes,
    this.ventasBrutas = 0,
    this.ventasNetas = 0,
    this.margen = 0,
    this.lineas = 0,
    this.meta = 0,
    this.margenPct = 0,
    this.cumplimiento = 0,
    this.ventasBrutasProy = 0,
    this.cumplimientoProy = 0,
    this.ventaDiariaNec = 0,
    this.metaCumplida = false,
  });
}

class _FocoCob {
  final String foco;
  final double ventasBrutas;
  final double margenPct;
  final int clientesConProducto;
  final int totalClientes;
  final double cobertura;
  _FocoCob({
    required this.foco,
    required this.ventasBrutas,
    required this.margenPct,
    required this.clientesConProducto,
    required this.totalClientes,
    required this.cobertura,
  });
}

class _CobItem {
  final String cliente;
  final int dias;
  final int porcentaje;
  final double moraClp;
  _CobItem({
    required this.cliente,
    required this.dias,
    required this.porcentaje,
    required this.moraClp,
  });
}

class _AccCob {
  final String cliente;
  double bruta = 0;
  _AccCob(this.cliente);
}

const _thStyle = TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B));

class _FocoTile extends StatelessWidget {
  final _FocoCob f;
  const _FocoTile({required this.f});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD1FAE5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(f.foco,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
              ),
              Text(formatoCLP(f.ventasBrutas),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF047857))),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: (f.cobertura / 100).clamp(0, 1),
                  minHeight: 6,
                  backgroundColor: const Color(0xFFD1FAE5),
                  valueColor: const AlwaysStoppedAnimation(Color(0xFF10B981)),
                ),
              ),
              const SizedBox(width: 8),
              Text('${f.cobertura.round()}% cobertura',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
            ],
          ),
          const SizedBox(height: 4),
          Text('${f.clientesConProducto} de ${f.totalClientes} clientes · Margen ${f.margenPct.round()}%',
              style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
        ],
      ),
    );
  }
}
