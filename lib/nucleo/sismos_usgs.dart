// Sismos recientes en Perú desde el catálogo público del USGS
// (Servicio Geológico de EE. UU.). La fuente oficial en Perú es el IGP;
// la app enlaza su página para confirmar cada reporte.

import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

const String apiUsgs = 'https://earthquake.usgs.gov/fdsnws/event/1/query';
const String paginaIgp = 'https://www.gob.pe/institucion/igp/pages/8066-consultar-ultimo-sismo-en-peru';

/// Rectángulo que cubre el territorio y el mar de Perú.
const Map<String, double> rectanguloPeru = {
  'minlatitude': -18.4,
  'maxlatitude': -0.03,
  'minlongitude': -81.4,
  'maxlongitude': -68.6,
};

class Coordenada {
  const Coordenada(this.lat, this.lon);
  final double lat;
  final double lon;
}

const Coordenada lima = Coordenada(-12.0464, -77.0428);

class Sismo {
  const Sismo({
    required this.id,
    required this.magnitud,
    required this.tipoMagnitud,
    required this.lugar,
    required this.fecha,
    required this.profundidadKm,
    required this.coordenada,
    required this.url,
    required this.tsunami,
  });

  final String id;
  final double? magnitud;
  final String tipoMagnitud;
  final String lugar;
  final DateTime fecha;
  final double? profundidadKm;
  final Coordenada coordenada;
  final Uri? url;
  final bool tsunami;

  int get distanciaLimaKm => distanciaKm(lima, coordenada).round();

  NivelMagnitud get nivel => nivelMagnitud(magnitud);
}

enum NivelMagnitud { bajo, medio, alto }

NivelMagnitud nivelMagnitud(double? magnitud) {
  if (magnitud == null || magnitud < 4.5) return NivelMagnitud.bajo;
  if (magnitud < 6) return NivelMagnitud.medio;
  return NivelMagnitud.alto;
}

/// URL de consulta de los sismos de los últimos [dias] días.
Uri urlSismosRecientes({int dias = 7, double magnitudMinima = 3.5, int limite = 50, DateTime? ahora}) {
  final inicio = (ahora ?? DateTime.now()).toUtc().subtract(Duration(days: dias));
  final iso = inicio.toIso8601String();
  return Uri.parse(apiUsgs).replace(
    queryParameters: {
      'format': 'geojson',
      'starttime': iso.substring(0, 19),
      'minmagnitude': magnitudMinima.toString(),
      'orderby': 'time',
      'limit': limite.toString(),
      for (final e in rectanguloPeru.entries) e.key: e.value.toString(),
    },
  );
}

const _direcciones = {'N': 'N', 'S': 'S', 'E': 'E', 'W': 'O'};
final _patronLugar = RegExp(r'^(\d+(?:\.\d+)?) km ([NSEW]{1,3}) of (.+)$');

/// "35 km SW of Ica, Peru" → "35 km al SO de Ica, Perú".
String traducirLugar(String? lugar) {
  if (lugar == null || lugar.trim().isEmpty) return 'Ubicación no disponible';
  var texto = lugar.trim();
  final m = _patronLugar.firstMatch(texto);
  if (m != null) {
    final dir = m.group(2)!.split('').map((l) => _direcciones[l]).join();
    texto = '${m.group(1)} km al $dir de ${m.group(3)}';
  }
  texto = texto.replaceFirst(RegExp(r'^near the coast of ', caseSensitive: false), 'Cerca de la costa de ');
  texto = texto.replaceFirst(RegExp(r'^offshore ', caseSensitive: false), 'Frente a la costa de ');
  return texto.replaceAll(RegExp(r'\bPeru\b'), 'Perú');
}

/// Distancia en km entre dos puntos (fórmula del haversine).
double distanciaKm(Coordenada a, Coordenada b) {
  const radioTierra = 6371.0;
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLon = rad(b.lon - a.lon);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * radioTierra * math.asin(math.sqrt(h));
}

double? _numero(Object? v) => v is num ? v.toDouble() : null;

/// Convierte la respuesta GeoJSON del USGS en una lista ordenada (más reciente primero).
/// Con [soloPeru] deja solo los sismos cuyo lugar menciona Perú, porque el
/// rectángulo también toca Ecuador, Colombia, Brasil, Bolivia y Chile.
List<Sismo> parsearSismos(Map<String, dynamic> geojson, {bool soloPeru = true}) {
  final features = geojson['features'];
  if (features is! List) return const [];

  final sismos = <Sismo>[];
  for (final f in features) {
    if (f is! Map) continue;
    final props = f['properties'];
    final geometria = f['geometry'];
    final coords = geometria is Map ? geometria['coordinates'] : null;
    if (props is! Map || coords is! List || coords.length < 2) continue;

    final lugarOriginal = props['place']?.toString() ?? '';
    if (soloPeru && !lugarOriginal.toLowerCase().contains('peru')) continue;

    final lon = _numero(coords[0]);
    final lat = _numero(coords[1]);
    final tiempo = _numero(props['time']);
    if (lat == null || lon == null || tiempo == null) continue;

    final url = props['url']?.toString() ?? '';
    sismos.add(
      Sismo(
        id: f['id']?.toString() ?? '$tiempo',
        magnitud: _numero(props['mag']),
        tipoMagnitud: props['magType']?.toString() ?? '',
        lugar: traducirLugar(lugarOriginal),
        fecha: DateTime.fromMillisecondsSinceEpoch(tiempo.toInt(), isUtc: true),
        profundidadKm: coords.length > 2 ? _numero(coords[2]) : null,
        coordenada: Coordenada(lat, lon),
        url: url.startsWith('https://earthquake.usgs.gov/') ? Uri.parse(url) : null,
        tsunami: props['tsunami'] == 1,
      ),
    );
  }
  sismos.sort((a, b) => b.fecha.compareTo(a.fecha));
  return sismos;
}

/// Descarga los sismos recientes. Lanza [ErrorSismos] si falla.
Future<List<Sismo>> obtenerSismosRecientes(
  http.Client cliente, {
  int dias = 7,
  double magnitudMinima = 3.5,
}) async {
  final http.Response respuesta;
  try {
    respuesta = await cliente
        .get(
          urlSismosRecientes(dias: dias, magnitudMinima: magnitudMinima),
          headers: {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 15));
  } catch (_) {
    throw const ErrorSismos('No se pudo conectar. Revisa tu conexión a internet.');
  }
  if (respuesta.statusCode != 200) {
    throw ErrorSismos('El servicio respondió con el código ${respuesta.statusCode}.');
  }
  try {
    final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
    if (datos is! Map<String, dynamic>) throw const FormatException();
    return parsearSismos(datos);
  } on FormatException {
    throw const ErrorSismos('La respuesta del servicio no tiene el formato esperado.');
  }
}

class ErrorSismos implements Exception {
  const ErrorSismos(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}
