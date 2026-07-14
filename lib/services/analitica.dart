import '../models/registro_venta.dart';

enum Rendimiento { excelente, bueno, regular, bajo }

/// Resumen agregado por vendedor (port de `ResumenVendedor` en equipo.component).
class ResumenVendedor {
  final String nombre;
  final double ventas;
  final double margen;
  final double margenPct;
  final int lineas;
  final int clientesUnicos;
  final List<double> porMes; // 12 posiciones
  int ranking;
  double pctSobreMax;
  Rendimiento rendimiento;

  ResumenVendedor({
    required this.nombre,
    required this.ventas,
    required this.margen,
    required this.margenPct,
    required this.lineas,
    required this.clientesUnicos,
    required this.porMes,
    this.ranking = 0,
    this.pctSobreMax = 0,
    this.rendimiento = Rendimiento.bueno,
  });
}

/// Replica el `computed resumen()` de equipo.component.ts.
List<ResumenVendedor> resumenPorVendedor(List<RegistroVenta> rows) {
  final map = <String, _AccVendedor>{};
  for (final r in rows) {
    final v = r.vendedor.trim();
    if (v.isEmpty) continue;
    final acc = map.putIfAbsent(v, () => _AccVendedor());
    acc.ventas += r.ventaTotalBruta;
    acc.margen += r.margen;
    acc.lineas += 1;
    if (r.clienteRut.isNotEmpty) acc.clientes.add(r.clienteRut);
    if (r.mes >= 1 && r.mes <= 12) acc.porMes[r.mes - 1] += r.ventaTotalBruta;
  }

  final arr = map.entries.map((e) {
    final x = e.value;
    return ResumenVendedor(
      nombre: e.key,
      ventas: x.ventas,
      margen: x.margen,
      margenPct: x.ventas > 0 ? (x.margen / x.ventas) * 100 : 0,
      lineas: x.lineas,
      clientesUnicos: x.clientes.length,
      porMes: x.porMes,
    );
  }).toList();

  arr.sort((a, b) => b.ventas.compareTo(a.ventas));
  final max = arr.isNotEmpty ? arr.first.ventas : 1.0;
  for (var i = 0; i < arr.length; i++) {
    final v = arr[i];
    v.ranking = i + 1;
    v.pctSobreMax = max > 0 ? (v.ventas / max) * 100 : 0;
    if (v.pctSobreMax >= 80) {
      v.rendimiento = Rendimiento.excelente;
    } else if (v.pctSobreMax >= 50) {
      v.rendimiento = Rendimiento.bueno;
    } else if (v.pctSobreMax >= 25) {
      v.rendimiento = Rendimiento.regular;
    } else {
      v.rendimiento = Rendimiento.bajo;
    }
  }
  return arr;
}

class _AccVendedor {
  double ventas = 0;
  double margen = 0;
  int lineas = 0;
  final Set<String> clientes = {};
  final List<double> porMes = List<double>.filled(12, 0);
}

enum EstadoCliente { activo, nuevo, inactivo, bloqueado }

String estadoClienteLabel(EstadoCliente e) => switch (e) {
      EstadoCliente.activo => 'Activo',
      EstadoCliente.nuevo => 'Nuevo',
      EstadoCliente.inactivo => 'Inactivo',
      EstadoCliente.bloqueado => 'Bloqueado',
    };

/// Resumen agregado por cliente (port de `ResumenCliente`).
class ResumenCliente {
  final String rut;
  final String nombre;
  final String email;
  final String direccion;
  final String comuna;
  final String ciudad;
  final double facturacion;
  final double margen;
  final double margenPct;
  final int cantidad;
  final String ultimaCompra;
  final DateTime? primeraCompra;
  final DateTime? ultimaCompraFecha;
  final String vendedorPrincipal;
  final EstadoCliente estado;

  const ResumenCliente({
    required this.rut,
    required this.nombre,
    required this.email,
    required this.direccion,
    required this.comuna,
    required this.ciudad,
    required this.facturacion,
    required this.margen,
    required this.margenPct,
    required this.cantidad,
    required this.ultimaCompra,
    required this.primeraCompra,
    required this.ultimaCompraFecha,
    required this.vendedorPrincipal,
    required this.estado,
  });
}

DateTime? _fechaRegistro(RegistroVenta r) {
  if (r.anio > 0 && r.mes >= 1 && r.mes <= 12 && r.dia >= 1) {
    return DateTime(r.anio, r.mes, r.dia);
  }
  return null;
}

/// Replica el `computed todosClientes()` de clientes.component.ts, con estado.
/// [bloqueados] son cliente_key con mora (por ahora vacío hasta integrar Bsale).
List<ResumenCliente> resumenPorCliente(
  List<RegistroVenta> rows, {
  Set<String> bloqueados = const {},
}) {
  final map = <String, _AccCliente>{};
  DateTime? maxFecha;
  for (final r in rows) {
    final id =
        r.clienteRut.trim().isNotEmpty ? r.clienteRut.trim() : r.nombreCliente.trim();
    if (id.isEmpty) continue;
    final acc = map.putIfAbsent(
      id,
      () => _AccCliente(
        rut: r.clienteRut,
        nombre: r.nombreCliente.isNotEmpty ? r.nombreCliente : id,
        email: r.emailCliente,
        direccion: r.clienteDireccion,
        comuna: r.clienteComuna,
        ciudad: r.clienteCiudad,
      ),
    );
    acc.facturacion += r.ventaTotalBruta;
    acc.margen += r.margen;
    acc.cantidad += 1;
    if (r.vendedor.isNotEmpty) {
      acc.vendedores[r.vendedor] =
          (acc.vendedores[r.vendedor] ?? 0) + r.ventaTotalBruta;
    }
    final fechaStr = r.fechaMostrada;
    if (fechaStr.isNotEmpty && fechaStr.compareTo(acc.ultimaCompra) > 0) {
      acc.ultimaCompra = fechaStr;
    }
    final f = _fechaRegistro(r);
    if (f != null) {
      if (acc.primera == null || f.isBefore(acc.primera!)) acc.primera = f;
      if (acc.ultima == null || f.isAfter(acc.ultima!)) acc.ultima = f;
      if (maxFecha == null || f.isAfter(maxFecha)) maxFecha = f;
    }
  }

  // Fecha de referencia: si el dataset es de un año pasado, usamos su última
  // fecha con compras; si es del año en curso, hoy.
  final hoyReal = DateTime.now();
  final DateTime hoy = (maxFecha != null && maxFecha.year == hoyReal.year)
      ? hoyReal
      : (maxFecha ?? hoyReal);

  final arr = map.values.map((c) {
    var top = '';
    var max = 0.0;
    c.vendedores.forEach((k, v) {
      if (v > max) {
        max = v;
        top = k;
      }
    });
    final key = clienteKeyDe(c.rut, c.nombre);
    return ResumenCliente(
      rut: c.rut,
      nombre: c.nombre,
      email: c.email,
      direccion: c.direccion,
      comuna: c.comuna,
      ciudad: c.ciudad,
      facturacion: c.facturacion,
      margen: c.margen,
      margenPct: c.facturacion > 0 ? (c.margen / c.facturacion) * 100 : 0,
      cantidad: c.cantidad,
      ultimaCompra: c.ultimaCompra,
      primeraCompra: c.primera,
      ultimaCompraFecha: c.ultima,
      vendedorPrincipal: top,
      estado: _calcularEstado(c.primera, c.ultima, hoy, bloqueados.contains(key)),
    );
  }).toList();

  arr.sort((a, b) => b.facturacion.compareTo(a.facturacion));
  return arr;
}

/// Clave de cliente (RUT normalizado o nombre en mayúsculas).
String clienteKeyDe(String rut, String nombre) {
  final r = rut.trim().toUpperCase().replaceAll('.', '');
  return r.isNotEmpty ? r : nombre.trim().toUpperCase();
}

EstadoCliente _calcularEstado(
    DateTime? primera, DateTime? ultima, DateTime hoy, bool bloqueado) {
  if (bloqueado) return EstadoCliente.bloqueado;
  if (ultima == null) return EstadoCliente.inactivo;
  if (primera != null && primera.year == hoy.year && primera.month == hoy.month) {
    return EstadoCliente.nuevo;
  }
  final limite6m = DateTime(hoy.year, hoy.month - 6, hoy.day);
  if (!ultima.isBefore(limite6m)) return EstadoCliente.activo;
  return EstadoCliente.inactivo;
}

class _AccCliente {
  final String rut;
  final String nombre;
  final String email;
  final String direccion;
  final String comuna;
  final String ciudad;
  double facturacion = 0;
  double margen = 0;
  int cantidad = 0;
  String ultimaCompra = '';
  DateTime? primera;
  DateTime? ultima;
  final Map<String, double> vendedores = {};

  _AccCliente({
    required this.rut,
    required this.nombre,
    required this.email,
    required this.direccion,
    required this.comuna,
    required this.ciudad,
  });
}
