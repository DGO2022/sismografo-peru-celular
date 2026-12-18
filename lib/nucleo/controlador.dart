import 'dart:async';

import 'package:flutter/foundation.dart';

import 'procesamiento.dart';
import 'registro.dart';

/// Lectura cruda del acelerómetro (incluye la gravedad) con su hora.
class Muestra {
  const Muestra(this.aceleracion, this.tiempo);
  final Vector3 aceleracion;
  final DateTime tiempo;
}

enum EstadoSismografo { detenido, calibrando, enReposo, vibracion }

enum Sensibilidad {
  baja(5.0, 'Baja'),
  media(3.5, 'Media'),
  alta(2.5, 'Alta');

  const Sensibilidad(this.umbral, this.etiqueta);

  /// Cociente STA/LTA que dispara la detección.
  final double umbral;
  final String etiqueta;
}

/// Recibe muestras del acelerómetro (o del simulador), las filtra,
/// detecta vibraciones y guarda lo necesario para dibujar el gráfico.
class ControladorSismografo extends ChangeNotifier {
  ControladorSismografo({this.segundosGrafico = 10, this.muestrasPorSegundo = 50, this.alDetectar})
    : ejeX = BufferCircular(segundosGrafico * muestrasPorSegundo),
      ejeY = BufferCircular(segundosGrafico * muestrasPorSegundo),
      ejeZ = BufferCircular(segundosGrafico * muestrasPorSegundo),
      _magnitudes = BufferCircular(segundosGrafico * muestrasPorSegundo);

  final int segundosGrafico;
  final int muestrasPorSegundo;

  /// Segundos mínimos de vibración fuerte para guardar un evento. Un golpe
  /// a la mesa o un portazo dispara el detector, pero su sacudida dura una
  /// fracción de segundo; un sismo sacude durante varios segundos.
  double duracionFuerteMinima = 0.5;

  /// Se llama cuando termina una vibración.
  final void Function(EventoVibracion evento)? alDetectar;

  final BufferCircular ejeX;
  final BufferCircular ejeY;
  final BufferCircular ejeZ;
  final BufferCircular _magnitudes;

  final FiltroPasaAltos _filtro = FiltroPasaAltos();
  final DetectorStaLta _detector = DetectorStaLta(umbralInicio: Sensibilidad.media.umbral);

  StreamSubscription<Muestra>? _suscripcion;
  DateTime? _ultimaMuestra;
  DateTime _ultimoAviso = DateTime.fromMillisecondsSinceEpoch(0);

  EstadoSismografo _estado = EstadoSismografo.detenido;
  Sensibilidad _sensibilidad = Sensibilidad.media;
  bool _simulado = false;
  String? _error;

  DateTime? _inicioEvento;
  double _picoEvento = 0;
  double _segundosFuertes = 0;
  double _razon = 0;
  int _golpesDescartados = 0;

  EstadoSismografo get estado => _estado;
  Sensibilidad get sensibilidad => _sensibilidad;
  bool get enMarcha => _suscripcion != null;
  bool get simulado => _simulado;
  String? get error => _error;

  /// Vibraciones cortas (golpes) que no se guardaron desde que se inició.
  int get golpesDescartados => _golpesDescartados;

  /// Cociente STA/LTA actual.
  double get razon => _razon;

  /// Aceleración actual (RMS de los últimos 0.5 s) en m/s².
  double get aceleracionActual => rms(_magnitudes.ultimos(muestrasPorSegundo ~/ 2));

  /// Pico de los últimos [segundosGrafico] segundos en m/s².
  double get picoReciente => pico(_magnitudes.valores());

  Intensidad get intensidadReciente => Intensidad.desdeAceleracion(picoReciente);

  set sensibilidad(Sensibilidad valor) {
    _sensibilidad = valor;
    _detector.umbralInicio = valor.umbral;
    notifyListeners();
  }

  /// Empieza a escuchar [fuente]. Si ya estaba en marcha, la reemplaza.
  void iniciar(Stream<Muestra> fuente, {bool simulado = false}) {
    _cancelar();
    _reiniciarSenal();
    _simulado = simulado;
    _error = null;
    _estado = EstadoSismografo.calibrando;
    _suscripcion = fuente.listen(
      procesar,
      onError: (Object e) {
        _error = 'No se pudo leer el acelerómetro de este celular.';
        detener();
      },
      cancelOnError: true,
    );
    notifyListeners();
  }

  void detener() {
    _cancelar();
    if (_inicioEvento != null) _cerrarEvento(_ultimaMuestra ?? DateTime.now());
    _estado = EstadoSismografo.detenido;
    notifyListeners();
  }

  /// Procesa una muestra. Público para poder probarlo sin sensor.
  @visibleForTesting
  void procesar(Muestra muestra) {
    final previa = _ultimaMuestra;
    _ultimaMuestra = muestra.tiempo;
    final dt = previa == null
        ? 1 / muestrasPorSegundo
        : muestra.tiempo.difference(previa).inMicroseconds / 1e6;

    final filtrada = _filtro.filtrar(muestra.aceleracion, dt);
    final amplitud = filtrada.magnitud;
    ejeX.agregar(filtrada.x);
    ejeY.agregar(filtrada.y);
    ejeZ.agregar(filtrada.z);
    _magnitudes.agregar(amplitud);

    final r = _detector.procesar(amplitud, dt);
    _razon = r.razon;

    if (r.cambio == CambioDeteccion.inicio) {
      _inicioEvento = muestra.tiempo;
      _picoEvento = 0;
      _segundosFuertes = 0;
    }
    if (r.activo) {
      if (amplitud > _picoEvento) _picoEvento = amplitud;
      // Cuenta el tiempo en que la sacudida está cerca de su máximo.
      if (amplitud >= 0.25 * _picoEvento) _segundosFuertes += pasoSeguro(dt);
    }
    if (r.cambio == CambioDeteccion.fin) _cerrarEvento(muestra.tiempo);

    final nuevoEstado = !r.listo
        ? EstadoSismografo.calibrando
        : r.activo
        ? EstadoSismografo.vibracion
        : EstadoSismografo.enReposo;

    // Redibuja a ~30 cuadros por segundo, o de inmediato si cambia el estado.
    final cambio = nuevoEstado != _estado;
    _estado = nuevoEstado;
    if (cambio || muestra.tiempo.difference(_ultimoAviso).inMilliseconds >= 33) {
      _ultimoAviso = muestra.tiempo;
      notifyListeners();
    }
  }

  void _cerrarEvento(DateTime fin) {
    final inicio = _inicioEvento;
    _inicioEvento = null;
    if (inicio == null) return;
    if (_segundosFuertes < duracionFuerteMinima) {
      _golpesDescartados++;
      return;
    }
    alDetectar?.call(
      EventoVibracion(
        inicio: inicio,
        duracion: fin.difference(inicio),
        picoMs2: _picoEvento,
        simulado: _simulado,
      ),
    );
  }

  void _reiniciarSenal() {
    for (final b in [ejeX, ejeY, ejeZ, _magnitudes]) {
      b.vaciar();
    }
    _filtro.reiniciar();
    _detector.reiniciar();
    _ultimaMuestra = null;
    _inicioEvento = null;
    _picoEvento = 0;
    _segundosFuertes = 0;
    _razon = 0;
    _golpesDescartados = 0;
  }

  void _cancelar() {
    _suscripcion?.cancel();
    _suscripcion = null;
  }

  @override
  void dispose() {
    _cancelar();
    super.dispose();
  }
}
