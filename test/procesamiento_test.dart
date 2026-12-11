import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:sismografo_peru/nucleo/procesamiento.dart';

void main() {
  group('Vector3', () {
    test('calcula el módulo', () {
      expect(const Vector3(3, 4, 12).magnitud, 13);
      expect(Vector3.cero.magnitud, 0);
    });
  });

  group('FiltroPasaAltos', () {
    test('elimina la gravedad constante', () {
      final filtro = FiltroPasaAltos();
      var salida = Vector3.cero;
      for (var i = 0; i < 500; i++) {
        salida = filtro.filtrar(const Vector3(0, 0, gravedad), 0.02);
      }
      expect(salida.magnitud, lessThan(1e-6));
    });

    test('deja pasar una vibración de 5 Hz', () {
      final filtro = FiltroPasaAltos();
      final salidas = <double>[];
      for (var i = 0; i < 500; i++) {
        final t = i * 0.02;
        final v = 0.5 * math.sin(2 * math.pi * 5 * t);
        salidas.add(filtro.filtrar(Vector3(v, 0, gravedad), 0.02).x.abs());
      }
      // Tras estabilizarse, la amplitud se conserva casi entera.
      expect(pico(salidas.sublist(250)), closeTo(0.5, 0.06));
    });
  });

  group('BufferCircular', () {
    test('guarda solo las últimas muestras en orden', () {
      final b = BufferCircular(3);
      for (final v in [1.0, 2.0, 3.0, 4.0, 5.0]) {
        b.agregar(v);
      }
      expect(b.valores(), [3.0, 4.0, 5.0]);
      expect(b.ultimos(2), [4.0, 5.0]);
      expect(b.ultimos(10), [3.0, 4.0, 5.0]);
      b.vaciar();
      expect(b.estaVacio, isTrue);
    });
  });

  test('pico y rms', () {
    expect(pico([0.1, -3, 2]), 2);
    expect(pico(const []), 0);
    expect(rms([3, 4]), closeTo(math.sqrt(12.5), 1e-12));
    expect(rms(const []), 0);
  });

  group('DetectorStaLta', () {
    test('no dispara con ruido de fondo', () {
      final d = DetectorStaLta();
      final azar = math.Random(1);
      var disparos = 0;
      for (var i = 0; i < 50 * 60; i++) {
        final r = d.procesar(0.01 * azar.nextDouble(), 0.02);
        if (r.cambio == CambioDeteccion.inicio) disparos++;
      }
      expect(disparos, 0);
    });

    test('dispara con una sacudida y luego la da por terminada', () {
      final d = DetectorStaLta();
      final azar = math.Random(2);
      final cambios = <CambioDeteccion>[];
      void correr(int muestras, double amplitud) {
        for (var i = 0; i < muestras; i++) {
          final r = d.procesar(amplitud * (0.5 + azar.nextDouble()), 0.02);
          if (r.cambio != CambioDeteccion.ninguno) cambios.add(r.cambio);
        }
      }

      correr(50 * 15, 0.01); // 15 s de calma
      correr(50 * 3, 0.5); // 3 s de sacudida
      correr(50 * 30, 0.01); // vuelve la calma
      expect(cambios, [CambioDeteccion.inicio, CambioDeteccion.fin]);
    });

    test('no dispara durante la calibración', () {
      final d = DetectorStaLta(calibracion: 3);
      for (var i = 0; i < 50; i++) {
        final r = d.procesar(i < 25 ? 0.001 : 1.0, 0.02);
        expect(r.cambio, CambioDeteccion.ninguno);
        expect(r.listo, isFalse);
      }
    });

    test('una sensibilidad baja necesita más energía', () {
      DetectorStaLta crear(double umbral) => DetectorStaLta(umbralInicio: umbral);
      bool dispara(DetectorStaLta d) {
        for (var i = 0; i < 50 * 15; i++) {
          d.procesar(0.02, 0.02);
        }
        for (var i = 0; i < 50 * 2; i++) {
          if (d.procesar(0.04, 0.02).cambio == CambioDeteccion.inicio) return true;
        }
        return false;
      }

      expect(dispara(crear(2.5)), isTrue); // energía x4
      expect(dispara(crear(5)), isFalse);
    });
  });

  group('Intensidad', () {
    test('usa la escala de Mercalli Modificada', () {
      expect(Intensidad.desdeAceleracion(0).romano, 'I');
      expect(Intensidad.desdeAceleracion(0.001).nivel, 1);
      // 50 gal → V
      expect(Intensidad.desdeAceleracion(0.5).romano, 'V');
      // 200 gal → VII
      final fuerte = Intensidad.desdeAceleracion(2);
      expect(fuerte.romano, 'VII');
      expect(fuerte.descripcion, 'Muy fuerte');
      // Nunca pasa de X.
      expect(Intensidad.desdeAceleracion(100).nivel, 10);
    });
  });

  test('pasoSeguro corrige pasos inválidos', () {
    expect(pasoSeguro(0), 1 / 50);
    expect(pasoSeguro(-1), 1 / 50);
    expect(pasoSeguro(double.nan), 1 / 50);
    expect(pasoSeguro(5), 0.5);
    expect(pasoSeguro(0.02), 0.02);
  });
}
