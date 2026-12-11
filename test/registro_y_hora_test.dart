import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sismografo_peru/nucleo/hora_peru.dart';
import 'package:sismografo_peru/nucleo/registro.dart';

void main() {
  group('Hora de Perú', () {
    test('resta 5 horas a UTC todo el año', () {
      final enero = DateTime.utc(2026, 1, 15, 3, 7, 9);
      expect(fechaHoraPeru(enero), '14/01/2026 22:07');
      expect(horaPeru(enero), '22:07:09');
      expect(fechaHoraPeru(DateTime.utc(2026, 7, 1, 12)), '01/07/2026 07:00');
    });

    test('dice hace cuánto pasó', () {
      final ahora = DateTime.utc(2026, 12, 11, 20);
      expect(hace(ahora.subtract(const Duration(seconds: 20)), ahora: ahora), 'hace un momento');
      expect(hace(ahora.subtract(const Duration(minutes: 5)), ahora: ahora), 'hace 5 min');
      expect(hace(ahora.subtract(const Duration(hours: 3)), ahora: ahora), 'hace 3 h');
      expect(hace(ahora.subtract(const Duration(days: 1)), ahora: ahora), 'hace 1 día');
      expect(hace(ahora.subtract(const Duration(days: 4)), ahora: ahora), 'hace 4 días');
    });
  });

  final evento = EventoVibracion(
    inicio: DateTime.utc(2026, 12, 11, 20, 30),
    duracion: const Duration(milliseconds: 4200),
    picoMs2: 0.5,
  );

  test('el evento se guarda y se recupera igual', () {
    final copia = EventoVibracion.desdeJson(evento.aJson());
    expect(copia.inicio, evento.inicio);
    expect(copia.duracion, evento.duracion);
    expect(copia.picoMs2, evento.picoMs2);
    expect(copia.simulado, isFalse);
    expect(copia.intensidad.romano, 'V');
  });

  test('exporta a CSV con la hora de Perú', () {
    final csv = eventosACsv([evento]);
    expect(
      csv,
      'fecha_hora_peru,duracion_s,pico_m_s2,intensidad_estimada,simulado\n'
      '11/12/2026 15:30,4.2,0.5000,V,no\n',
    );
  });

  group('RegistroEventos', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('guarda los más recientes primero y respeta el máximo', () async {
      final registro = RegistroEventos(maximo: 2);
      expect(await registro.cargar(), isEmpty);
      for (var i = 0; i < 3; i++) {
        await registro.agregar(
          EventoVibracion(
            inicio: DateTime.utc(2026, 12, 11, 20, i),
            duracion: const Duration(seconds: 1),
            picoMs2: 0.1,
          ),
        );
      }
      final guardados = await registro.cargar();
      expect(guardados.map((e) => e.inicio.minute), [2, 1]);
      await registro.borrarTodo();
      expect(await registro.cargar(), isEmpty);
    });

    test('si los datos están dañados empieza de cero', () async {
      SharedPreferences.setMockInitialValues({'eventos_vibracion_v1': 'no es json'});
      expect(await RegistroEventos().cargar(), isEmpty);
    });
  });
}
