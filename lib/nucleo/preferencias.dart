import 'package:shared_preferences/shared_preferences.dart';

import 'controlador.dart';

/// Recuerda la sensibilidad elegida de una vez a otra.
class PreferenciasSismografo {
  static const _claveSensibilidad = 'sensibilidad_v1';

  Future<Sensibilidad> cargarSensibilidad() async {
    final prefs = await SharedPreferences.getInstance();
    final nombre = prefs.getString(_claveSensibilidad);
    return Sensibilidad.values.firstWhere((s) => s.name == nombre, orElse: () => Sensibilidad.media);
  }

  Future<void> guardarSensibilidad(Sensibilidad valor) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveSensibilidad, valor.name);
  }
}
