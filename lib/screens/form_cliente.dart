import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/clientes_local_state.dart';
import '../state/identidad_state.dart';

Future<void> showFormCliente(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => const _FormCliente(),
  );
}

class _FormCliente extends StatefulWidget {
  const _FormCliente();

  @override
  State<_FormCliente> createState() => _FormClienteState();
}

class _FormClienteState extends State<_FormCliente> {
  final _nombre = TextEditingController();
  final _rut = TextEditingController();
  final _contacto = TextEditingController();
  final _email = TextEditingController();
  final _telefono = TextEditingController();
  final _direccion = TextEditingController();
  final _credito = TextEditingController();
  final _notas = TextEditingController();

  TipoCliente _tipo = TipoCliente.razonSocial;
  double? _lat;
  double? _lng;
  bool _ubicando = false;
  String? _error;
  String? _infoGeo;

  @override
  void dispose() {
    _nombre.dispose();
    _rut.dispose();
    _contacto.dispose();
    _email.dispose();
    _telefono.dispose();
    _direccion.dispose();
    _credito.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _ubicar() async {
    setState(() {
      _ubicando = true;
      _infoGeo = null;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => _infoGeo = 'Activa el GPS del dispositivo e intenta de nuevo.');
        return;
      }
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        setState(() => _infoGeo = 'Permiso de ubicación denegado.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _infoGeo = 'Ubicación capturada.';
      });
    } catch (e) {
      setState(() => _infoGeo = 'No se pudo obtener la ubicación.');
    } finally {
      if (mounted) setState(() => _ubicando = false);
    }
  }

  Future<void> _abrirEnMaps() async {
    Uri uri;
    if (_lat != null && _lng != null) {
      uri = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query=$_lat,$_lng');
    } else if (_direccion.text.trim().isNotEmpty) {
      final q = Uri.encodeComponent(_direccion.text.trim());
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$q');
    } else {
      setState(() => _infoGeo = 'Captura la ubicación o escribe una dirección.');
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  // Convierte "1.500.000", "$1.500.000" o "1500000" a un double en CLP.
  double _parsearMonto(String s) {
    final limpio = s.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(limpio) ?? 0;
  }

  Future<void> _guardar() async {
    if (_nombre.text.trim().isEmpty) {
      setState(() => _error = 'El nombre es obligatorio.');
      return;
    }
    final id = context.read<IdentidadState>();
    final estado = context.read<ClientesLocalState>();
    await estado.agregar(estado.nuevo(
      nombre: _nombre.text.trim(),
      rut: _rut.text.trim(),
      tipo: _tipo,
      contacto: _contacto.text.trim(),
      email: _email.text.trim(),
      telefono: _telefono.text.trim(),
      direccion: _direccion.text.trim(),
      lat: _lat,
      lng: _lng,
      credito: _parsearMonto(_credito.text),
      notas: _notas.text.trim(),
      vendedor: id.esAdmin ? '' : (id.vendedor ?? ''),
    ));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final esRS = _tipo == TipoCliente.razonSocial;
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nuevo Cliente',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
            const SizedBox(height: 14),
            // Tipo de cliente
            SegmentedButton<TipoCliente>(
              segments: const [
                ButtonSegment(
                    value: TipoCliente.razonSocial,
                    label: Text('Razón Social'),
                    icon: Icon(Icons.apartment, size: 18)),
                ButtonSegment(
                    value: TipoCliente.personaNatural,
                    label: Text('Persona'),
                    icon: Icon(Icons.person, size: 18)),
              ],
              selected: {_tipo},
              onSelectionChanged: (s) => setState(() => _tipo = s.first),
            ),
            const SizedBox(height: 14),
            _label(esRS ? 'Nombre Razón Social *' : 'Nombre completo *'),
            _campo(_nombre, esRS ? 'Razón social' : 'Nombre y apellido'),
            const SizedBox(height: 12),
            _label(esRS ? 'RUT Razón Social' : 'RUT'),
            _campo(_rut, '12.345.678-9'),
            const SizedBox(height: 12),
            _label('Persona de Contacto'),
            _campo(_contacto, 'Nombre del contacto'),
            const SizedBox(height: 12),
            _label('Correo de Contacto'),
            _campo(_email, 'correo@cliente.cl', tipo: TextInputType.emailAddress),
            const SizedBox(height: 12),
            _label('Teléfono de Contacto'),
            _campo(_telefono, '+56 9 ...', tipo: TextInputType.phone),
            const SizedBox(height: 12),
            _label('Crédito asignado (CLP)'),
            _campo(_credito, 'Ej: 1.500.000', tipo: TextInputType.number),
            const SizedBox(height: 12),
            _label('Dirección'),
            _campo(_direccion, 'Calle, número, comuna'),
            const SizedBox(height: 10),
            // Georreferencia
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 18, color: Color(0xFF2563EB)),
                      const SizedBox(width: 6),
                      const Text('Georreferencia',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155))),
                      const Spacer(),
                      if (_lat != null && _lng != null)
                        Text('${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _ubicando ? null : _ubicar,
                          icon: _ubicando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.my_location, size: 18),
                          label: const Text('Ubicación actual'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _abrirEnMaps,
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: const Text('Ver en Maps'),
                        ),
                      ),
                    ],
                  ),
                  if (_infoGeo != null) ...[
                    const SizedBox(height: 6),
                    Text(_infoGeo!,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _label('Notas'),
            _campo(_notas, 'Observaciones del cliente', lineas: 3),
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
                    onPressed: _guardar,
                    child: const Text('Guardar Cliente'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
      );

  Widget _campo(TextEditingController c, String hint,
          {int lineas = 1, TextInputType? tipo}) =>
      TextField(
        controller: c,
        maxLines: lineas,
        keyboardType: tipo,
        decoration: InputDecoration(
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
        ),
      );
}
