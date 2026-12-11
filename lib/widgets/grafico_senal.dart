import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Dibuja los tres ejes del acelerómetro como un sismograma que avanza.
class GraficoSenal extends StatelessWidget {
  const GraficoSenal({
    super.key,
    required this.x,
    required this.y,
    required this.z,
    required this.capacidad,
    this.alto = 220,
  });

  final List<double> x;
  final List<double> y;
  final List<double> z;

  /// Número de muestras que caben a lo ancho.
  final int capacidad;
  final double alto;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Gráfico de la vibración en los ejes X, Y y Z',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: alto,
          width: double.infinity,
          child: CustomPaint(
            painter: PintorSenal(
              series: [(x, colorEjeX), (y, colorEjeY), (z, colorEjeZ)],
              capacidad: capacidad,
              fondo: esquema.surfaceContainerHighest,
              rejilla: esquema.outlineVariant,
              texto: esquema.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class PintorSenal extends CustomPainter {
  PintorSenal({
    required this.series,
    required this.capacidad,
    required this.fondo,
    required this.rejilla,
    required this.texto,
  });

  final List<(List<double>, Color)> series;
  final int capacidad;
  final Color fondo;
  final Color rejilla;
  final Color texto;

  /// Escala mínima (m/s²) para que el ruido no parezca un terremoto.
  static const double escalaMinima = 0.05;

  /// Escala vertical: el mayor valor absoluto, con un margen.
  static double escala(Iterable<List<double>> datos) {
    var maximo = 0.0;
    for (final serie in datos) {
      for (final v in serie) {
        maximo = math.max(maximo, v.abs());
      }
    }
    return math.max(escalaMinima, maximo * 1.15);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = fondo);

    final pincelRejilla = Paint()
      ..color = rejilla.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (var i = 1; i < 10; i++) {
      final dx = size.width * i / 10;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), pincelRejilla);
    }
    for (var i = 1; i < 4; i++) {
      final dy = size.height * i / 4;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), pincelRejilla);
    }

    final rango = escala(series.map((s) => s.$1));
    final medio = size.height / 2;
    final pasoX = size.width / math.max(1, capacidad - 1);

    for (final (datos, color) in series) {
      if (datos.length < 2) continue;
      final inicioX = size.width - (datos.length - 1) * pasoX;
      final camino = Path();
      for (var i = 0; i < datos.length; i++) {
        final px = inicioX + i * pasoX;
        final py = medio - (datos[i] / rango) * (size.height / 2 - 6);
        i == 0 ? camino.moveTo(px, py) : camino.lineTo(px, py);
      }
      canvas.drawPath(
        camino,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final etiqueta = TextPainter(
      text: TextSpan(
        text: '±${rango.toStringAsFixed(rango < 1 ? 3 : 2)} m/s²',
        style: TextStyle(color: texto, fontSize: 11),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    etiqueta.paint(canvas, const Offset(8, 6));
  }

  @override
  bool shouldRepaint(covariant PintorSenal anterior) => true;
}
