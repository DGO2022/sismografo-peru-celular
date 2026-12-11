import 'package:sensors_plus/sensors_plus.dart';

import 'controlador.dart';
import 'procesamiento.dart';
import 'simulador.dart';

/// Acelerómetro real del celular, a ~50 lecturas por segundo.
/// Se usa el acelerómetro con gravedad y se filtra en la app, para que
/// funcione igual en todos los teléfonos.
Stream<Muestra> fuenteAcelerometro() =>
    accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
        .map((e) => Muestra(Vector3(e.x, e.y, e.z), horaConfiable(e.timestamp, DateTime.now())));

/// Usa la hora del sensor (más precisa entre muestras) salvo que esté
/// claramente desfasada del reloj del celular.
DateTime horaConfiable(DateTime delSensor, DateTime ahora) =>
    delSensor.difference(ahora).abs() > const Duration(seconds: 5) ? ahora : delSensor;

/// Señal sintética para probar la app sin esperar un temblor.
Stream<Muestra> fuenteDemostracion({int muestrasPorSegundo = 50}) {
  final inicio = DateTime.now();
  final simulador = SimuladorSismo(semilla: inicio.millisecondsSinceEpoch);
  final paso = Duration(microseconds: 1000000 ~/ muestrasPorSegundo);
  // La hora de cada muestra sale del reloj simulado, así el paso es exacto.
  return Stream<Muestra>.periodic(paso, (_) {
    final valor = simulador.siguiente(paso.inMicroseconds / 1e6);
    return Muestra(valor, inicio.add(Duration(microseconds: (simulador.tiempo * 1e6).round())));
  });
}
