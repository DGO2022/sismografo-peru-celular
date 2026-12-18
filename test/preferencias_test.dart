import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sismografo_peru/nucleo/controlador.dart';
import 'package:sismografo_peru/nucleo/preferencias.dart';

void main() {
  test('sin nada guardado usa la sensibilidad media', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await PreferenciasSismografo().cargarSensibilidad(), Sensibilidad.media);
  });

  test('recuerda la sensibilidad elegida', () async {
    SharedPreferences.setMockInitialValues({});
    final preferencias = PreferenciasSismografo();
    await preferencias.guardarSensibilidad(Sensibilidad.alta);
    expect(await PreferenciasSismografo().cargarSensibilidad(), Sensibilidad.alta);
  });

  test('si el valor guardado no existe vuelve a la media', () async {
    SharedPreferences.setMockInitialValues({'sensibilidad_v1': 'altisima'});
    expect(await PreferenciasSismografo().cargarSensibilidad(), Sensibilidad.media);
  });
}
