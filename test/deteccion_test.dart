import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:sismografo_peru/nucleo/controlador.dart';
import 'package:sismografo_peru/nucleo/procesamiento.dart';
import 'package:sismografo_peru/nucleo/registro.dart';
import 'package:sismografo_peru/nucleo/simulador.dart';

/// Amplitud que deja pasar el filtro para una onda de [frecuencia] Hz.
double gananciaFiltro(double frecuencia, {double dt = 0.01}) {
  final filtro = FiltroPasaAltos();
  final salidas = <double>[];
  final muestras = (40 / dt).round();
  for (var i = 0; i < muestras; i++) {
    final v = math.sin(2 * math.pi * frecuencia * i * dt);
    salidas.add(filtro.filtrar(Vector3(v, 0, gravedad), dt).x.abs());
  }
  return pico(salidas.sublist(muestras ~/ 2));
}

void main() {
  group('FiltroPasaAltos', () {
    test('en la frecuencia de corte deja pasar cerca del 70 %', () {
      expect(gananciaFiltro(0.5), closeTo(1 / math.sqrt2, 0.05));
    });

    test('atenúa los movimientos lentos, como inclinar el celular', () {
      expect(gananciaFiltro(0.05), lessThan(0.15));
    });

    test('responde igual aunque el sensor entregue a otro ritmo', () {
      expect(gananciaFiltro(2.5, dt: 0.01), closeTo(gananciaFiltro(2.5, dt: 0.02), 0.05));
    });

    test('al reiniciar olvida la muestra anterior', () {
      final filtro = FiltroPasaAltos();
      filtro.filtrar(const Vector3(0, 0, gravedad), 0.02);
      filtro.filtrar(const Vector3(1, 0, gravedad), 0.02);
      filtro.reiniciar();
      expect(filtro.filtrar(const Vector3(5, 5, 5), 0.02).magnitud, 0);
    });
  });

  group('BufferCircular', () {
    test('con capacidad 1 guarda solo la última', () {
      final b = BufferCircular(1);
      b.agregar(1);
      b.agregar(2);
      expect(b.valores(), [2.0]);
      expect(b.largo, 1);
    });

    test('mantiene el orden tras dar muchas vueltas', () {
      final b = BufferCircular(4);
      for (var i = 0; i < 1003; i++) {
        b.agregar(i.toDouble());
      }
      expect(b.valores(), [999.0, 1000.0, 1001.0, 1002.0]);
      b.vaciar();
      b.agregar(7);
      expect(b.valores(), [7.0]);
    });
  });

  group('DetectorStaLta', () {
    test('no dispara si la vibración es más débil que la amplitud mínima', () {
      final d = DetectorStaLta();
      var disparos = 0;
      for (var i = 0; i < 50 * 15; i++) {
        d.procesar(0.0005, 0.02);
      }
      // Sube 40 veces, pero sigue siendo ruido del sensor (0.02 m/s²).
      for (var i = 0; i < 50 * 3; i++) {
        if (d.procesar(0.02, 0.02).cambio == CambioDeteccion.inicio) disparos++;
      }
      expect(disparos, 0);
    });

    test('un movimiento continuo se corta al llegar a la duración máxima', () {
      final d = DetectorStaLta(duracionMaxima: 60);
      final cambios = <(CambioDeteccion, int)>[];
      for (var i = 0; i < 50 * 15; i++) {
        d.procesar(0.01, 0.02);
      }
      // Cinco minutos caminando con el celular en la mano.
      for (var i = 0; i < 50 * 300; i++) {
        final r = d.procesar(1.0, 0.02);
        if (r.cambio != CambioDeteccion.ninguno) cambios.add((r.cambio, i ~/ 50));
      }
      expect(cambios.map((c) => c.$1), [CambioDeteccion.inicio, CambioDeteccion.fin]);
      expect(cambios.last.$2, inInclusiveRange(59, 61));
      expect(d.activo, isFalse);
    });

    test('mientras vibra no se acostumbra al nuevo nivel', () {
      final d = DetectorStaLta();
      for (var i = 0; i < 50 * 15; i++) {
        d.procesar(0.01, 0.02);
      }
      var razon = 0.0;
      for (var i = 0; i < 50 * 20; i++) {
        razon = d.procesar(0.5, 0.02).razon;
      }
      // El fondo quedó congelado: la razón sigue muy alta tras 20 s.
      expect(d.activo, isTrue);
      expect(razon, greaterThan(100));
    });

    test('al reiniciar vuelve a calibrar', () {
      final d = DetectorStaLta();
      for (var i = 0; i < 50 * 15; i++) {
        d.procesar(0.01, 0.02);
      }
      d.reiniciar();
      final r = d.procesar(1, 0.02);
      expect(r.listo, isFalse);
      expect(r.activo, isFalse);
    });
  });

  group('Intensidad', () {
    test('sube con la aceleración y nunca baja', () {
      var anterior = 1;
      for (var pga = 0.001; pga < 20; pga *= 1.2) {
        final nivel = Intensidad.desdeAceleracion(pga).nivel;
        expect(nivel, greaterThanOrEqualTo(anterior));
        anterior = nivel;
      }
      expect(anterior, 10);
    });

    test('tiene nombre y número romano para los diez niveles', () {
      for (var n = 1; n <= 10; n++) {
        final i = Intensidad(n);
        expect(i.romano, isNotEmpty);
        expect(i.descripcion, isNotEmpty);
      }
      expect(Intensidad.desdeAceleracion(-3).nivel, 1);
    });
  });

  group('SimuladorSismo', () {
    test('con la misma semilla da la misma señal', () {
      final a = SimuladorSismo(semilla: 9);
      final b = SimuladorSismo(semilla: 9);
      for (var i = 0; i < 100; i++) {
        expect(a.siguiente(0.02).x, b.siguiente(0.02).x);
      }
    });

    test('no hay sismo antes de su hora y se repite cada periodo', () {
      final s = SimuladorSismo(primerSismo: 6, periodo: 20);
      expect(s.sismoEn(5.9), 0);
      expect(s.sismoEn(9.3), closeTo(s.sismoEn(29.3), 1e-9));
      expect(s.sismoEn(9.3).abs(), greaterThan(0));
    });
  });

  group('ControladorSismografo', () {
    List<EventoVibracion> correr(double Function(double t) sacudida, {int segundos = 40}) {
      final eventos = <EventoVibracion>[];
      final control = ControladorSismografo(alDetectar: eventos.add);
      final azar = math.Random(5);
      final inicio = DateTime.utc(2026, 12, 18, 18);
      for (var i = 0; i < 50 * segundos; i++) {
        final t = i * 0.02;
        final ruido = 0.01 * (azar.nextDouble() - 0.5);
        final s = sacudida(t);
        final muestra = Vector3(ruido + s, ruido, gravedad + ruido + s * 0.5);
        control.procesar(Muestra(muestra, inicio.add(Duration(milliseconds: i * 20))));
      }
      control.dispose();
      return eventos;
    }

    test('ignora un golpe a la mesa', () {
      final eventos = correr((t) => t >= 15 && t < 15.04 ? 3.0 : 0.0);
      expect(eventos, isEmpty);
    });

    test('cuenta los golpes que ignora', () {
      final control = ControladorSismografo();
      final inicio = DateTime.utc(2026);
      for (var i = 0; i < 50 * 30; i++) {
        final golpe = i == 50 * 15 ? 3.0 : 0.0;
        final m = Vector3(0.001 * (i % 3) + golpe, 0, gravedad);
        control.procesar(Muestra(m, inicio.add(Duration(milliseconds: i * 20))));
      }
      expect(control.golpesDescartados, 1);
      control.dispose();
    });

    test('guarda un temblor que dura varios segundos', () {
      final eventos = correr((t) => t >= 15 && t < 21 ? 0.4 * math.sin(2 * math.pi * 3 * t) : 0.0);
      expect(eventos, hasLength(1));
      expect(eventos.single.duracion.inSeconds, greaterThanOrEqualTo(5));
      expect(eventos.single.picoMs2, closeTo(0.4, 0.15));
    });

    test('un sismo simulado débil también se guarda', () {
      final simulador = SimuladorSismo(semilla: 2, primerSismo: 15, periodo: 100, amplitudS: 0.3);
      final eventos = correr((t) => simulador.sismoEn(t));
      expect(eventos, hasLength(1));
    });
  });
}
