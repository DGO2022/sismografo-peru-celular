import 'dart:math' as math;

import 'procesamiento.dart';

/// Genera una señal de acelerómetro sintética para el modo demostración:
/// ruido de fondo y, cada cierto tiempo, un "sismo" con su onda P
/// (rápida y débil) seguida de la onda S (más lenta y fuerte).
class SimuladorSismo {
  SimuladorSismo({
    int semilla = 7,
    this.ruido = 0.01,
    this.periodo = 20,
    this.primerSismo = 6,
    this.amplitudS = 1.2,
  }) : _azar = math.Random(semilla);

  final math.Random _azar;

  /// Desviación del ruido de fondo en m/s².
  final double ruido;

  /// Segundos entre un sismo simulado y el siguiente.
  final double periodo;

  /// Segundo en que empieza el primer sismo.
  final double primerSismo;

  /// Amplitud pico de la onda S en m/s².
  final double amplitudS;

  double _t = 0;

  double get tiempo => _t;

  /// Siguiente muestra tras avanzar [dt] segundos. Incluye la gravedad en z,
  /// como un celular apoyado boca arriba.
  Vector3 siguiente(double dt) {
    _t += dt;
    final s = sismoEn(_t);
    return Vector3(
      _gauss() * ruido + s * 0.8,
      _gauss() * ruido + s * 0.6,
      gravedad + _gauss() * ruido + s * 0.3,
    );
  }

  /// Componente del sismo simulado en el instante [t] (0 fuera del sismo).
  double sismoEn(double t) {
    if (t < primerSismo) return 0;
    final local = (t - primerSismo) % periodo;
    const llegadaS = 2.5;
    // Onda P: 8 Hz, débil, dura hasta que llega la S.
    final ondaP = local < llegadaS
        ? 0.15 * amplitudS * math.sin(2 * math.pi * 8 * local) * _envolvente(local, 0.3, 2)
        : 0.0;
    // Onda S: 3 Hz, fuerte, decae en unos 6 s.
    final ls = local - llegadaS;
    final ondaS = ls >= 0 ? amplitudS * math.sin(2 * math.pi * 3 * ls) * _envolvente(ls, 0.5, 2.5) : 0.0;
    return ondaP + ondaS;
  }

  /// Sube en [subida] s y luego decae exponencialmente con constante [caida] s.
  static double _envolvente(double t, double subida, double caida) {
    if (t < 0) return 0;
    if (t < subida) return t / subida;
    return math.exp(-(t - subida) / caida);
  }

  double _gauss() {
    // Box-Muller.
    final u1 = math.max(_azar.nextDouble(), 1e-12);
    final u2 = _azar.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }
}
