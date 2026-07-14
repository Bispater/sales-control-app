import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/analitica.dart';
import '../state/dataset_state.dart';
import '../state/identidad_state.dart';
import '../utils/colores.dart';
import '../utils/formato.dart';
import '../widgets/avatar.dart';
import '../widgets/comunes.dart';

const _meses = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];

class EquipoScreen extends StatelessWidget {
  const EquipoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DatasetState>();
    final id = context.watch<IdentidadState>();

    if (ds.cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (ds.registros.isEmpty) {
      return const EstadoVacio(
        titulo: 'Sin datos cargados',
        descripcion: 'No hay ventas para el año seleccionado.',
        icono: Icons.groups_outlined,
      );
    }

    final resumen = resumenPorVendedor(ds.registros);

    // Vista de vendedor: directo a su propio detalle.
    if (!id.esAdmin) {
      final propio = resumen.where((v) => v.nombre == id.vendedor).firstOrNull;
      if (propio == null) {
        return const EstadoVacio(
          titulo: 'Sin ventas',
          descripcion: 'No registras ventas en este año.',
          icono: Icons.person_outline,
        );
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _DetalleVendedor(v: propio, esPropio: true),
      );
    }

    // Vista admin: resumen del equipo + grilla de vendedores.
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ResumenEquipo(resumen: resumen),
        const SizedBox(height: 16),
        const Text(
          'Vendedores',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
        ),
        const SizedBox(height: 8),
        for (final v in resumen) ...[
          _CardVendedor(
            v: v,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => _DetalleVendedorScreen(v: v)),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

(Tono, String) _tonoRendimiento(Rendimiento r) => switch (r) {
      Rendimiento.excelente => (Tono.verde, 'Excelente'),
      Rendimiento.bueno => (Tono.azul, 'Bueno'),
      Rendimiento.regular => (Tono.amarillo, 'Regular'),
      Rendimiento.bajo => (Tono.rojo, 'Bajo'),
    };

class _ResumenEquipo extends StatelessWidget {
  final List<ResumenVendedor> resumen;
  const _ResumenEquipo({required this.resumen});

  int _contar(Rendimiento r) => resumen.where((v) => v.rendimiento == r).length;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Excelentes', _contar(Rendimiento.excelente), const Color(0xFF047857), const Color(0xFFD1FAE5)),
      ('Buenos', _contar(Rendimiento.bueno), const Color(0xFF0369A1), const Color(0xFFE0F2FE)),
      ('Regular', _contar(Rendimiento.regular), const Color(0xFFB45309), const Color(0xFFFEF3C7)),
      ('Bajo', _contar(Rendimiento.bajo), const Color(0xFFBE123C), const Color(0xFFFFE4E6)),
    ];
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Resumen del Equipo',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.05,
            children: [
              for (final (label, n, fg, bg) in items)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$n', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: fg, height: 1.1)),
                      Text(label, style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardVendedor extends StatelessWidget {
  final ResumenVendedor v;
  final VoidCallback onTap;
  const _CardVendedor({required this.v, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (tono, label) = _tonoRendimiento(v.rendimiento);
    return Tarjeta(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(nombre: v.nombre, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF0F172A))),
                    Text('Ranking #${v.ranking}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                  ],
                ),
              ),
              BadgeTono(label, tono: tono),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _miniKpi('Ventas', formatoCLP(v.ventas), const Color(0xFF0F172A))),
              Expanded(child: _miniKpi('Margen', formatoCLP(v.margen), const Color(0xFF059669))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('vs Top', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              const Spacer(),
              Text('${v.pctSobreMax.round()}%',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 6),
          BarraProgreso(valor: v.pctSobreMax, color: colorPorNombre(v.nombre)),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _miniKpi('% Margen', formatoPct(v.margenPct), const Color(0xFF334155), small: true)),
              Expanded(child: _miniKpi('Líneas', formatoEntero(v.lineas), const Color(0xFF334155), small: true)),
              Expanded(child: _miniKpi('Clientes', formatoEntero(v.clientesUnicos), const Color(0xFF334155), small: true)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniKpi(String label, String valor, Color color, {bool small = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
        const SizedBox(height: 2),
        Text(valor,
            style: TextStyle(
                fontSize: small ? 13 : 17, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }
}

class _DetalleVendedorScreen extends StatelessWidget {
  final ResumenVendedor v;
  const _DetalleVendedorScreen({required this.v});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(v.nombre, style: const TextStyle(color: Color(0xFF0F172A), fontSize: 16)),
        iconTheme: const IconThemeData(color: Color(0xFF0F172A)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: _DetalleVendedor(v: v),
      ),
    );
  }
}

class _DetalleVendedor extends StatelessWidget {
  final ResumenVendedor v;
  final bool esPropio;
  const _DetalleVendedor({required this.v, this.esPropio = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Avatar(nombre: v.nombre, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(esPropio ? 'Hola, ${v.nombre}' : v.nombre,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
                  Text('Ranking #${v.ranking} del equipo',
                      style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: KpiCard(etiqueta: 'Total Ventas', valor: formatoCLP(v.ventas))),
            const SizedBox(width: 10),
            Expanded(
                child: KpiCard(
                    etiqueta: 'Margen Neto',
                    valor: formatoCLP(v.margen),
                    colorValor: const Color(0xFF059669))),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
                child: KpiCard(
                    etiqueta: 'Cartera',
                    valor: '${formatoEntero(v.clientesUnicos)} clientes',
                    colorValor: const Color(0xFF0284C7))),
            const SizedBox(width: 10),
            Expanded(child: KpiCard(etiqueta: 'Líneas', valor: formatoEntero(v.lineas))),
          ],
        ),
        const SizedBox(height: 16),
        Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ventas por Mes',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
              const SizedBox(height: 16),
              SizedBox(height: 220, child: _GraficoMensual(datos: v.porMes, color: colorPorNombre(v.nombre))),
            ],
          ),
        ),
      ],
    );
  }
}

class _GraficoMensual extends StatelessWidget {
  final List<double> datos;
  final Color color;
  const _GraficoMensual({required this.datos, required this.color});

  @override
  Widget build(BuildContext context) {
    final maxY = datos.fold<double>(0, (a, b) => b > a ? b : a);
    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY == 0 ? 1 : maxY * 1.15,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: Color(0xFFF1F5F9), strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (value, _) {
                final i = value.toInt();
                if (i < 0 || i > 11) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_meses[i],
                      style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) => spots
                .map((s) => LineTooltipItem(
                      formatoCLP(s.y),
                      const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                    ))
                .toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [for (var i = 0; i < 12; i++) FlSpot(i.toDouble(), datos[i])],
            isCurved: true,
            curveSmoothness: 0.35,
            color: color,
            barWidth: 3,
            dotData: FlDotData(
              show: true,
              getDotPainter: (s, p, b, i) => FlDotCirclePainter(
                radius: 3.5,
                color: Colors.white,
                strokeWidth: 2,
                strokeColor: color,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: color.withValues(alpha: 0.13),
            ),
          ),
        ],
      ),
    );
  }
}
