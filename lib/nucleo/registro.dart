import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'hora_peru.dart';
import 'procesamiento.dart';

/// Una vibración detectada por el celular.
class EventoVibracion {
  const EventoVibracion({
    required this.inicio,
    required this.duracion,
    required this.picoMs2,
    this.simulado = false,
  });

  final DateTime inicio;
  final Duration duracion;

  /// Aceleración pico en m/s².
  final double picoMs2;

  /// Si salió del modo demostración.
  final bool simulado;

  Intensidad get intensidad => Intensidad.desdeAceleracion(picoMs2);

  Map<String, dynamic> aJson() => {
    'inicio': inicio.toUtc().toIso8601String(),
    'duracionMs': duracion.inMilliseconds,
    'picoMs2': picoMs2,
    'simulado': simulado,
  };

  factory EventoVibracion.desdeJson(Map<String, dynamic> json) => EventoVibracion(
    inicio: DateTime.parse(json['inicio'] as String),
    duracion: Duration(milliseconds: (json['duracionMs'] as num).toInt()),
    picoMs2: (json['picoMs2'] as num).toDouble(),
    simulado: json['simulado'] == true,
  );
}

/// Exporta los eventos a CSV (separado por comas, con la hora de Perú).
String eventosACsv(List<EventoVibracion> eventos) {
  final filas = <String>['fecha_hora_peru,duracion_s,pico_m_s2,intensidad_estimada,simulado'];
  for (final e in eventos) {
    filas.add(
      [
        fechaHoraPeru(e.inicio),
        (e.duracion.inMilliseconds / 1000).toStringAsFixed(1),
        e.picoMs2.toStringAsFixed(4),
        e.intensidad.romano,
        e.simulado ? 'si' : 'no',
      ].join(','),
    );
  }
  return '${filas.join('\n')}\n';
}

/// Guarda los eventos en el celular (máximo [maximo], los más recientes primero).
class RegistroEventos {
  RegistroEventos({this.maximo = 100});

  static const _clave = 'eventos_vibracion_v1';
  final int maximo;

  Future<List<EventoVibracion>> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clave);
    if (texto == null) return [];
    try {
      final lista = jsonDecode(texto) as List<dynamic>;
      return lista.map((e) => EventoVibracion.desdeJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      // Datos dañados: se empieza de cero en vez de cerrar la app.
      return [];
    }
  }

  Future<List<EventoVibracion>> agregar(EventoVibracion evento) async {
    final eventos = [evento, ...await cargar()];
    final recortados = eventos.take(maximo).toList();
    await _guardar(recortados);
    return recortados;
  }

  Future<void> borrarTodo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_clave);
  }

  Future<void> _guardar(List<EventoVibracion> eventos) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, jsonEncode(eventos.map((e) => e.aJson()).toList()));
  }
}
