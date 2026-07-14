/// Port de `models/dataset.ts` (RegistroVenta). Una fila de la tabla `ventas`.
/// El mapeo snake_case <-> camelCase replica `CAMEL_TO_SNAKE` del DatasetService.
class RegistroVenta {
  final String tipoMovimiento;
  final String tipoDocumento;
  final String numeroDocumento;
  final String fechaEmision;
  final String trackingNumber;
  final String fechaHoraVenta;
  final String sucursal;
  final String vendedor;
  final String nombreCliente;
  final String clienteRut;
  final String emailCliente;
  final String clienteDireccion;
  final String clienteComuna;
  final String clienteCiudad;
  final String listaPrecio;
  final String tipoEntrega;
  final String moneda;
  final String tipoProducto;
  final String sku;
  final String producto;
  final String variante;
  final String otrosAtributos;
  final String marca;
  final String detallePack;
  final double precioLista;
  final double precioNetoUnitario;
  final double precioBrutoUnitario;
  final double cantidad;
  final double ventaTotalNeta;
  final double totalImpuestos;
  final double ventaTotalBruta;
  final String nombreDescuento;
  final double descuentoNeto;
  final double descuentoBruto;
  final double pctDescuento;
  final double costoNetoUnitario;
  final double costoTotalNeto;
  final double margen;
  final double pctMargen;
  final int anio;
  final int mes;
  final int dia;

  const RegistroVenta({
    this.tipoMovimiento = '',
    this.tipoDocumento = '',
    this.numeroDocumento = '',
    this.fechaEmision = '',
    this.trackingNumber = '',
    this.fechaHoraVenta = '',
    this.sucursal = '',
    this.vendedor = '',
    this.nombreCliente = '',
    this.clienteRut = '',
    this.emailCliente = '',
    this.clienteDireccion = '',
    this.clienteComuna = '',
    this.clienteCiudad = '',
    this.listaPrecio = '',
    this.tipoEntrega = '',
    this.moneda = '',
    this.tipoProducto = '',
    this.sku = '',
    this.producto = '',
    this.variante = '',
    this.otrosAtributos = '',
    this.marca = '',
    this.detallePack = '',
    this.precioLista = 0,
    this.precioNetoUnitario = 0,
    this.precioBrutoUnitario = 0,
    this.cantidad = 0,
    this.ventaTotalNeta = 0,
    this.totalImpuestos = 0,
    this.ventaTotalBruta = 0,
    this.nombreDescuento = '',
    this.descuentoNeto = 0,
    this.descuentoBruto = 0,
    this.pctDescuento = 0,
    this.costoNetoUnitario = 0,
    this.costoTotalNeto = 0,
    this.margen = 0,
    this.pctMargen = 0,
    this.anio = 0,
    this.mes = 0,
    this.dia = 0,
  });

  /// La fecha que la UI muestra: prioriza fecha y hora de venta.
  String get fechaMostrada =>
      fechaHoraVenta.isNotEmpty ? fechaHoraVenta : fechaEmision;

  static String _s(Map<String, dynamic> m, String k) =>
      (m[k] ?? '').toString();

  static double _d(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  static int _i(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v == null) return 0;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? 0;
  }

  /// Equivalente a `fromSnake`: construye desde una fila de Supabase.
  factory RegistroVenta.fromMap(Map<String, dynamic> m) => RegistroVenta(
        tipoMovimiento: _s(m, 'tipo_movimiento'),
        tipoDocumento: _s(m, 'tipo_documento'),
        numeroDocumento: _s(m, 'numero_documento'),
        fechaEmision: _s(m, 'fecha_emision'),
        trackingNumber: _s(m, 'tracking_number'),
        fechaHoraVenta: _s(m, 'fecha_hora_venta'),
        sucursal: _s(m, 'sucursal'),
        vendedor: _s(m, 'vendedor'),
        nombreCliente: _s(m, 'nombre_cliente'),
        clienteRut: _s(m, 'cliente_rut'),
        emailCliente: _s(m, 'email_cliente'),
        clienteDireccion: _s(m, 'cliente_direccion'),
        clienteComuna: _s(m, 'cliente_comuna'),
        clienteCiudad: _s(m, 'cliente_ciudad'),
        listaPrecio: _s(m, 'lista_precio'),
        tipoEntrega: _s(m, 'tipo_entrega'),
        moneda: _s(m, 'moneda'),
        tipoProducto: _s(m, 'tipo_producto'),
        sku: _s(m, 'sku'),
        producto: _s(m, 'producto'),
        variante: _s(m, 'variante'),
        otrosAtributos: _s(m, 'otros_atributos'),
        marca: _s(m, 'marca'),
        detallePack: _s(m, 'detalle_pack'),
        precioLista: _d(m, 'precio_lista'),
        precioNetoUnitario: _d(m, 'precio_neto_unitario'),
        precioBrutoUnitario: _d(m, 'precio_bruto_unitario'),
        cantidad: _d(m, 'cantidad'),
        ventaTotalNeta: _d(m, 'venta_total_neta'),
        totalImpuestos: _d(m, 'total_impuestos'),
        ventaTotalBruta: _d(m, 'venta_total_bruta'),
        nombreDescuento: _s(m, 'nombre_descuento'),
        descuentoNeto: _d(m, 'descuento_neto'),
        descuentoBruto: _d(m, 'descuento_bruto'),
        pctDescuento: _d(m, 'pct_descuento'),
        costoNetoUnitario: _d(m, 'costo_neto_unitario'),
        costoTotalNeto: _d(m, 'costo_total_neto'),
        margen: _d(m, 'margen'),
        pctMargen: _d(m, 'pct_margen'),
        anio: _i(m, 'anio'),
        mes: _i(m, 'mes'),
        dia: _i(m, 'dia'),
      );

  /// Equivalente a `toSnake`: para insertar en Supabase.
  Map<String, dynamic> toMap() => {
        'tipo_movimiento': tipoMovimiento,
        'tipo_documento': tipoDocumento,
        'numero_documento': numeroDocumento,
        'fecha_emision': fechaEmision,
        'tracking_number': trackingNumber,
        'fecha_hora_venta': fechaHoraVenta,
        'sucursal': sucursal,
        'vendedor': vendedor,
        'nombre_cliente': nombreCliente,
        'cliente_rut': clienteRut,
        'email_cliente': emailCliente,
        'cliente_direccion': clienteDireccion,
        'cliente_comuna': clienteComuna,
        'cliente_ciudad': clienteCiudad,
        'lista_precio': listaPrecio,
        'tipo_entrega': tipoEntrega,
        'moneda': moneda,
        'tipo_producto': tipoProducto,
        'sku': sku,
        'producto': producto,
        'variante': variante,
        'otros_atributos': otrosAtributos,
        'marca': marca,
        'detalle_pack': detallePack,
        'precio_lista': precioLista,
        'precio_neto_unitario': precioNetoUnitario,
        'precio_bruto_unitario': precioBrutoUnitario,
        'cantidad': cantidad,
        'venta_total_neta': ventaTotalNeta,
        'total_impuestos': totalImpuestos,
        'venta_total_bruta': ventaTotalBruta,
        'nombre_descuento': nombreDescuento,
        'descuento_neto': descuentoNeto,
        'descuento_bruto': descuentoBruto,
        'pct_descuento': pctDescuento,
        'costo_neto_unitario': costoNetoUnitario,
        'costo_total_neto': costoTotalNeto,
        'margen': margen,
        'pct_margen': pctMargen,
        'anio': anio,
        'mes': mes,
        'dia': dia,
      };
}

/// Port de `DatasetInfo`: año cargado con totales (de la RPC).
class DatasetInfo {
  final int anio;
  final int totalFilas;
  final String ultimaCarga;

  const DatasetInfo({
    required this.anio,
    required this.totalFilas,
    required this.ultimaCarga,
  });

  factory DatasetInfo.fromMap(Map<String, dynamic> m) => DatasetInfo(
        anio: (m['anio'] as num?)?.toInt() ?? 0,
        totalFilas: (m['totalFilas'] as num?)?.toInt() ?? 0,
        ultimaCarga: (m['ultimaCarga'] ?? '').toString(),
      );
}
