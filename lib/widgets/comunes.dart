import 'package:flutter/material.dart';

/// Tono semántico de rendimiento, equivalente a BadgeComponent.
enum Tono { verde, azul, amarillo, rojo, gris }

class BadgeTono extends StatelessWidget {
  final String texto;
  final Tono tono;

  const BadgeTono(this.texto, {super.key, this.tono = Tono.gris});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tono) {
      Tono.verde => (const Color(0xFFD1FAE5), const Color(0xFF047857)),
      Tono.azul => (const Color(0xFFE0F2FE), const Color(0xFF0369A1)),
      Tono.amarillo => (const Color(0xFFFEF3C7), const Color(0xFFB45309)),
      Tono.rojo => (const Color(0xFFFFE4E6), const Color(0xFFBE123C)),
      Tono.gris => (const Color(0xFFF1F5F9), const Color(0xFF475569)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        texto,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Tarjeta blanca con sombra suave, base visual de toda la app.
class Tarjeta extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool resaltada;

  const Tarjeta({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.resaltada = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: resaltada
                  ? const Color(0xFF2563EB)
                  : const Color(0xFFE2E8F0),
              width: resaltada ? 2 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F0F172A),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Tarjeta de KPI: etiqueta arriba, valor grande abajo.
class KpiCard extends StatelessWidget {
  final String etiqueta;
  final String valor;
  final Color? colorValor;

  const KpiCard({
    super.key,
    required this.etiqueta,
    required this.valor,
    this.colorValor,
  });

  @override
  Widget build(BuildContext context) {
    return Tarjeta(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Altura reservada para el label (hasta 2 líneas) para que el valor
          // quede alineado entre tarjetas aunque el texto sea largo.
          SizedBox(
            height: 32,
            child: Text(
              etiqueta,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                height: 1.15,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              maxLines: 1,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: colorValor ?? const Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Estado vacío centrado (port de EmptyStateComponent).
class EstadoVacio extends StatelessWidget {
  final String titulo;
  final String descripcion;
  final IconData icono;

  const EstadoVacio({
    super.key,
    required this.titulo,
    required this.descripcion,
    this.icono = Icons.inbox_outlined,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 48, color: const Color(0xFFCBD5E1)),
            const SizedBox(height: 12),
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              descripcion,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra de progreso fina sobre fondo gris (port de ProgressBarComponent).
class BarraProgreso extends StatelessWidget {
  final double valor; // 0..100
  final Color color;

  const BarraProgreso({super.key, required this.valor, this.color = const Color(0xFF2563EB)});

  @override
  Widget build(BuildContext context) {
    final pct = (valor.clamp(0, 100)) / 100.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: pct,
        minHeight: 8,
        backgroundColor: const Color(0xFFF1F5F9),
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}
