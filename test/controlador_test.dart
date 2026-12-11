import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sismografo_peru/nucleo/controlador.dart';
import 'package:sismografo_peru/nucleo/fuentes.dart';
import 'package:sismografo_peru/nucleo/registro.dart';
import 'package:sismografo_peru/nucleo/simulador.dart';

void main() {
  test('el sismo simulado queda registrado como una vibración', () {
    final eventos = <EventoVibracion>[];
    final control = ControladorSismografo(alDetectar: eventos.add);
    final simulador = SimuladorSismo(semilla: 3, primerSismo: 15, periodo: 60);
    final inicio = DateTime.utc(2026, 12, 11, 20);
    const dt = 0.02;

    final fuente = StreamController<Muestra>();
    control.iniciar(fuente.stream, simulado: true);
    expect(control.estado, EstadoSismografo.calibrando);

    final estados = <EstadoSismografo>{};
    for (var i = 0; i < 50 * 45; i++) {
      control.procesar(Muestra(simulador.siguiente(dt), inicio.add(Duration(milliseconds: i * 20))));
      estados.add(control.estado);
    }

    expect(estados, containsAll([EstadoSismografo.enReposo, EstadoSismografo.vibracion]));
    expect(eventos, hasLength(1));
    final e = eventos.single;
    expect(e.simulado, isTrue);
    // La onda P llega a los 15 s; se detecta poco después.
    expect(e.inicio.difference(inicio).inMilliseconds, inInclusiveRange(15000, 19000));
    expect(e.picoMs2, greaterThan(0.5));
    expect(e.duracion.inSeconds, greaterThan(3));

    // El gráfico guarda 10 s de señal.
    expect(control.ejeX.largo, 500);
    control.detener();
    expect(control.estado, EstadoSismografo.detenido);
    expect(control.enMarcha, isFalse);
    fuente.close();
  });

  test('con calma no registra nada y cambiar la sensibilidad no rompe', () {
    final eventos = <EventoVibracion>[];
    final control = ControladorSismografo(alDetectar: eventos.add);
    control.iniciar(const Stream.empty());
    control.sensibilidad = Sensibilidad.alta;
    final simulador = SimuladorSismo(semilla: 4, primerSismo: 1e9);
    final inicio = DateTime.utc(2026);
    for (var i = 0; i < 50 * 30; i++) {
      control.procesar(Muestra(simulador.siguiente(0.02), inicio.add(Duration(milliseconds: i * 20))));
    }
    expect(eventos, isEmpty);
    expect(control.estado, EstadoSismografo.enReposo);
    expect(control.aceleracionActual, lessThan(0.05));
    control.dispose();
  });

  test('si el sensor falla muestra un mensaje y se detiene', () async {
    final control = ControladorSismografo();
    control.iniciar(Stream.error(Exception('sin sensor')));
    await Future<void>.delayed(Duration.zero);
    expect(control.error, isNotNull);
    expect(control.estado, EstadoSismografo.detenido);
  });

  test('usa la hora del sensor salvo que esté desfasada', () {
    final ahora = DateTime.utc(2026, 12, 11, 20);
    final cerca = ahora.subtract(const Duration(milliseconds: 15));
    expect(horaConfiable(cerca, ahora), cerca);
    expect(horaConfiable(DateTime.utc(1970), ahora), ahora);
  });
}
