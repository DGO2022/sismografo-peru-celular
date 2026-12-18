// Procesamiento de la señal del acelerómetro.
// Todo aquí es Dart puro (sin Flutter) para poder probarlo con facilidad.

import 'dart:math' as math;

/// Gravedad estándar en m/s².
const double gravedad = 9.80665;

/// Una lectura del acelerómetro en m/s².
class Vector3 {
  const Vector3(this.x, this.y, this.z);

  static const cero = Vector3(0, 0, 0);

  final double x;
  final double y;
  final double z;

  /// Módulo del vector.
  double get magnitud => math.sqrt(x * x + y * y + z * z);
}

/// Normaliza el paso de tiempo: si llega vacío, negativo o enorme
/// (por ejemplo, tras una pausa), usa uno razonable.
double pasoSeguro(double dt, {double porDefecto = 1 / 50, double maximo = 0.5}) {
  if (!dt.isFinite || dt <= 0) return porDefecto;
  return math.min(dt, maximo);
}

/// Filtro pasa altos de primer orden en los tres ejes.
///
/// Quita la gravedad y los cambios lentos (inclinar el celular) y deja
/// pasar las vibraciones. Con 0.5 Hz se conserva el rango en que se
/// sienten los sismos (aprox. 0.5 a 20 Hz).
class FiltroPasaAltos {
  FiltroPasaAltos({this.frecuenciaCorte = 0.5});

  final double frecuenciaCorte;
  Vector3? _entradaPrevia;
  Vector3 _salidaPrevia = Vector3.cero;

  Vector3 filtrar(Vector3 muestra, double dt) {
    final previa = _entradaPrevia;
    _entradaPrevia = muestra;
    if (previa == null) return Vector3.cero;

    final rc = 1 / (2 * math.pi * frecuenciaCorte);
    final a = rc / (rc + pasoSeguro(dt));
    final salida = Vector3(
      a * (_salidaPrevia.x + muestra.x - previa.x),
      a * (_salidaPrevia.y + muestra.y - previa.y),
      a * (_salidaPrevia.z + muestra.z - previa.z),
    );
    _salidaPrevia = salida;
    return salida;
  }

  void reiniciar() {
    _entradaPrevia = null;
    _salidaPrevia = Vector3.cero;
  }
}

/// Guarda las últimas [capacidad] muestras; la más antigua se descarta.
class BufferCircular {
  BufferCircular(this.capacidad) : assert(capacidad > 0), _datos = List<double>.filled(capacidad, 0);

  final int capacidad;
  final List<double> _datos;
  int _inicio = 0;
  int _largo = 0;

  int get largo => _largo;
  bool get estaVacio => _largo == 0;

  void agregar(double valor) {
    final pos = (_inicio + _largo) % capacidad;
    _datos[pos] = valor;
    if (_largo < capacidad) {
      _largo++;
    } else {
      _inicio = (_inicio + 1) % capacidad;
    }
  }

  /// Valores del más antiguo al más reciente.
  List<double> valores() => List<double>.generate(_largo, (i) => _datos[(_inicio + i) % capacidad]);

  /// Las últimas [n] muestras.
  List<double> ultimos(int n) {
    final todos = valores();
    return n >= todos.length ? todos : todos.sublist(todos.length - n);
  }

  void vaciar() {
    _inicio = 0;
    _largo = 0;
  }
}

/// Valor máximo de la lista (0 si está vacía).
double pico(Iterable<double> valores) => valores.fold(0.0, (maximo, v) => v > maximo ? v : maximo);

/// Raíz cuadrática media de la lista (0 si está vacía).
double rms(List<double> valores) {
  if (valores.isEmpty) return 0;
  var suma = 0.0;
  for (final v in valores) {
    suma += v * v;
  }
  return math.sqrt(suma / valores.length);
}

enum CambioDeteccion { ninguno, inicio, fin }

class ResultadoDeteccion {
  const ResultadoDeteccion({
    required this.razon,
    required this.activo,
    required this.cambio,
    required this.listo,
  });

  /// Cociente STA/LTA.
  final double razon;

  /// Si hay una vibración en curso.
  final bool activo;

  /// Si en esta muestra empezó o terminó una vibración.
  final CambioDeteccion cambio;

  /// Si ya pasó el tiempo de calibración.
  final bool listo;
}

/// Detector STA/LTA, el método clásico de los sismógrafos para "disparar"
/// cuando la energía reciente (STA, ventana corta) supera varias veces al
/// ruido de fondo (LTA, ventana larga).
class DetectorStaLta {
  DetectorStaLta({
    this.ventanaCorta = 0.5,
    this.ventanaLarga = 10,
    this.umbralInicio = 3.5,
    this.umbralFin = 1.5,
    this.calibracion = 3,
    this.amplitudMinima = 0.03,
    this.duracionMaxima = 120,
  });

  /// Segundos de la ventana corta.
  final double ventanaCorta;

  /// Segundos de la ventana larga (ruido de fondo).
  final double ventanaLarga;

  /// Cociente STA/LTA desde el que se declara una vibración.
  double umbralInicio;

  /// Cociente bajo el que se da por terminada.
  final double umbralFin;

  /// Segundos iniciales en que no se dispara (se aprende el ruido de fondo).
  final double calibracion;

  /// Amplitud mínima en m/s² para disparar; evita alarmas por el ruido del sensor.
  final double amplitudMinima;

  /// Segundos tras los que una vibración se da por terminada aunque siga.
  /// Evita que un movimiento continuo (caminar con el celular, un motor
  /// cerca) deje la detección encendida para siempre: al cortarla, el
  /// fondo se ajusta a ese nuevo nivel.
  final double duracionMaxima;

  double _energiaCorta = 0;
  double _energiaLarga = 0;
  double _tiempo = 0;
  bool _activo = false;
  double _tiempoActivo = 0;

  bool get activo => _activo;

  ResultadoDeteccion procesar(double amplitud, double dt) {
    final paso = pasoSeguro(dt);
    final x2 = amplitud * amplitud;
    _tiempo += paso;

    _energiaCorta += (x2 - _energiaCorta) * math.min(1, paso / ventanaCorta);
    // Durante una vibración se congela el fondo para que no "se acostumbre".
    if (!_activo) {
      _energiaLarga += (x2 - _energiaLarga) * math.min(1, paso / ventanaLarga);
    } else {
      _tiempoActivo += paso;
    }

    final razon = _energiaLarga > 1e-12 ? _energiaCorta / _energiaLarga : 0.0;
    final listo = _tiempo >= calibracion;
    var cambio = CambioDeteccion.ninguno;

    if (!_activo && listo && razon >= umbralInicio && math.sqrt(_energiaCorta) >= amplitudMinima) {
      _activo = true;
      _tiempoActivo = 0;
      cambio = CambioDeteccion.inicio;
    } else if (_activo && (razon <= umbralFin || _tiempoActivo >= duracionMaxima)) {
      // Si se cortó por tiempo, el fondo pasa a ser el nivel actual.
      if (razon > umbralFin) _energiaLarga = _energiaCorta;
      _activo = false;
      cambio = CambioDeteccion.fin;
    }
    return ResultadoDeteccion(razon: razon, activo: _activo, cambio: cambio, listo: listo);
  }

  void reiniciar() {
    _energiaCorta = 0;
    _energiaLarga = 0;
    _tiempo = 0;
    _activo = false;
    _tiempoActivo = 0;
  }
}

/// Intensidad en la escala de Mercalli Modificada.
class Intensidad {
  const Intensidad(this.nivel);

  final int nivel;

  static const _romanos = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];
  static const _descripciones = [
    'No sentido',
    'Débil',
    'Leve',
    'Moderado',
    'Algo fuerte',
    'Fuerte',
    'Muy fuerte',
    'Severo',
    'Violento',
    'Extremo',
  ];

  String get romano => _romanos[nivel - 1];
  String get descripcion => _descripciones[nivel - 1];

  /// Estima la intensidad desde la aceleración pico [pga] en m/s², con la
  /// relación de Wald et al. (1999). Es orientativa: el celular mide su
  /// propia vibración, no la del suelo.
  factory Intensidad.desdeAceleracion(double pga) {
    final gal = math.max(0.0, pga) * 100; // m/s² → cm/s²
    var mmi = 1.0;
    if (gal > 0) {
      mmi = 2.2 * _log10(gal) + 1.0;
      if (mmi >= 5) mmi = 3.66 * _log10(gal) - 1.66;
    }
    return Intensidad(mmi.round().clamp(1, 10));
  }

  static double _log10(double x) => math.log(x) / math.ln10;
}
