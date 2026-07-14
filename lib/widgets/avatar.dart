import 'package:flutter/material.dart';

import '../utils/colores.dart';

/// Círculo con iniciales coloreado por nombre (port de AvatarComponent).
class Avatar extends StatelessWidget {
  final String nombre;
  final double size;

  const Avatar({super.key, required this.nombre, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final color = colorPorNombre(nombre);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        iniciales(nombre),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.38,
        ),
      ),
    );
  }
}
