import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_state.dart';
import '../state/dataset_state.dart';
import '../state/identidad_state.dart';
import '../state/metas_state.dart';
import '../widgets/avatar.dart';
import 'chat_ia_screen.dart';
import 'clientes_screen.dart';
import 'form_venta.dart';
import 'metricas_screen.dart';
import 'tareas_screen.dart';
import 'ventas_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0; // 0 Métricas · 1 Clientes · 2 Tareas · 3 Equipo

  static const _titulos = ['Métricas', 'Clientes', 'Tareas', 'Ventas'];

  @override
  Widget build(BuildContext context) {
    final ds = context.watch<DatasetState>();
    final id = context.watch<IdentidadState>();
    final metas = context.watch<MetasState>();
    final auth = context.watch<AuthState>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      id.vincular(auth.email, auth.vendedorMeta);
      id.reconciliar(ds.vendedores);
      if (ds.anioActivo != null && metas.anioCargado != ds.anioActivo) {
        metas.cargarAnio(ds.anioActivo!);
      }
    });

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_titulos[_tab],
                style: const TextStyle(
                    color: Color(0xFF0F172A), fontSize: 17, fontWeight: FontWeight.bold)),
            Text(ds.anioActivo != null ? 'Año ${ds.anioActivo}' : 'Sin datos',
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Preguntar a la IA',
            icon: const Icon(Icons.auto_awesome, color: Color(0xFF334155), size: 21),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ChatIaScreen()),
            ),
          ),
          if (ds.aniosDisponibles.isNotEmpty) _selectorAnio(context, ds),
          _selectorIdentidad(context, ds, id),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ),
      ),
      body: IndexedStack(
        index: _tab,
        children: const [
          MetricasScreen(),
          ClientesScreen(),
          TareasScreen(),
          VentasScreen(),
        ],
      ),
      bottomNavigationBar: _BarraInferior(
        tab: _tab,
        onTab: (i) => setState(() => _tab = i),
        // Acción más usada: registrar una nueva venta.
        onCentro: () => showFormVenta(context),
      ),
    );
  }

  Widget _selectorAnio(BuildContext context, DatasetState ds) {
    return PopupMenuButton<int>(
      tooltip: 'Año',
      onSelected: (a) => ds.cargarAnio(a),
      itemBuilder: (_) => ds.aniosDisponibles
          .map((info) => PopupMenuItem<int>(
                value: info.anio,
                child: Text('${info.anio}  ·  ${info.totalFilas} filas'),
              ))
          .toList(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${ds.anioActivo ?? '—'}',
                style: const TextStyle(color: Color(0xFF334155), fontWeight: FontWeight.w600)),
            const Icon(Icons.arrow_drop_down, color: Color(0xFF64748B)),
          ],
        ),
      ),
    );
  }

  Widget _selectorIdentidad(BuildContext context, DatasetState ds, IdentidadState id) {
    return IconButton(
      tooltip: 'Cuenta / Ver como…',
      onPressed: () => _abrirSelectorIdentidad(context, ds, id),
      icon: id.esAdmin
          ? const CircleAvatar(
              radius: 16,
              backgroundColor: Color(0xFF0F172A),
              child: Icon(Icons.shield_outlined, size: 18, color: Colors.white),
            )
          : Avatar(nombre: id.vendedor!, size: 32),
    );
  }

  void _abrirSelectorIdentidad(BuildContext context, DatasetState ds, IdentidadState id) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) {
        final vendedores = ds.vendedores;
        final auth = context.read<AuthState>();
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                child: Text(auth.email.isEmpty ? 'Cuenta' : auth.email,
                    style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text('Ver como',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF0F172A),
                  child: Icon(Icons.shield_outlined, color: Colors.white),
                ),
                title: const Text('Administrador'),
                subtitle: const Text('Ve a todo el equipo'),
                trailing: id.esAdmin ? const Icon(Icons.check, color: Color(0xFF2563EB)) : null,
                onTap: () {
                  id.verComoAdmin();
                  Navigator.pop(context);
                },
              ),
              const Divider(height: 1),
              for (final v in vendedores)
                ListTile(
                  leading: Avatar(nombre: v, size: 40),
                  title: Text(v),
                  subtitle: const Text('Vendedor · ve solo lo suyo'),
                  trailing: id.vendedor == v ? const Icon(Icons.check, color: Color(0xFF2563EB)) : null,
                  onTap: () {
                    id.verComoVendedor(v);
                    Navigator.pop(context);
                  },
                ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout, color: Color(0xFFBE123C)),
                title: const Text('Cerrar sesión', style: TextStyle(color: Color(0xFFBE123C))),
                onTap: () async {
                  Navigator.pop(context);
                  await auth.cerrarSesion();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Barra inferior con 5 ranuras: el centro es un botón "+" elevado.
class _BarraInferior extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onCentro;
  const _BarraInferior({required this.tab, required this.onTab, required this.onCentro});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        height: 64,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: Row(
          children: [
            _item(Icons.monitor_heart_outlined, Icons.monitor_heart, 'Métricas', 0),
            _item(Icons.people_outline, Icons.people, 'Clientes', 1),
            Expanded(
              child: Center(
                child: GestureDetector(
                  onTap: onCentro,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(color: Color(0x330F172A), blurRadius: 8, offset: Offset(0, 3)),
                      ],
                    ),
                    child: const Icon(Icons.add, color: Colors.white, size: 28),
                  ),
                ),
              ),
            ),
            _item(Icons.checklist_outlined, Icons.checklist, 'Tareas', 2),
            _item(Icons.bar_chart_outlined, Icons.bar_chart, 'Ventas', 3),
          ],
        ),
      ),
    );
  }

  Widget _item(IconData icon, IconData iconSel, String label, int index) {
    final activo = tab == index;
    final color = activo ? const Color(0xFF0F172A) : const Color(0xFF94A3B8);
    return Expanded(
      child: InkWell(
        onTap: () => onTab(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(activo ? iconSel : icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(fontSize: 11, color: color, fontWeight: activo ? FontWeight.w600 : FontWeight.w400)),
          ],
        ),
      ),
    );
  }
}
