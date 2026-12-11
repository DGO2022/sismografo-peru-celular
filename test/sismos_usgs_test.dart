import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sismografo_peru/nucleo/sismos_usgs.dart';

Map<String, dynamic> _feature(String id, String lugar, int tiempo, {double mag = 4.2}) => {
  'type': 'Feature',
  'id': id,
  'properties': {
    'mag': mag,
    'magType': 'mb',
    'place': lugar,
    'time': tiempo,
    'url': 'https://earthquake.usgs.gov/earthquakes/eventpage/$id',
    'tsunami': 0,
  },
  'geometry': {
    'type': 'Point',
    'coordinates': [-76.0, -14.1, 35.5],
  },
};

void main() {
  test('arma la URL con el rectángulo de Perú', () {
    final url = urlSismosRecientes(dias: 7, ahora: DateTime.utc(2026, 12, 11, 20));
    expect(url.host, 'earthquake.usgs.gov');
    expect(url.queryParameters['format'], 'geojson');
    expect(url.queryParameters['starttime'], '2026-12-04T20:00:00');
    expect(url.queryParameters['minlatitude'], '-18.4');
    expect(url.queryParameters['maxlongitude'], '-68.6');
    expect(url.queryParameters['orderby'], 'time');
  });

  group('traducirLugar', () {
    test('traduce el formato del USGS', () {
      expect(traducirLugar('35 km SW of Ica, Peru'), '35 km al SO de Ica, Perú');
      expect(traducirLugar('8 km NNE of Acarí, Peru'), '8 km al NNE de Acarí, Perú');
      expect(traducirLugar('near the coast of central Peru'), 'Cerca de la costa de central Perú');
    });

    test('acepta valores vacíos', () {
      expect(traducirLugar(null), 'Ubicación no disponible');
      expect(traducirLugar('  '), 'Ubicación no disponible');
    });
  });

  test('distancia de Lima a Arequipa', () {
    expect(distanciaKm(lima, const Coordenada(-16.409, -71.537)), closeTo(766, 5));
  });

  test('nivel según magnitud', () {
    expect(nivelMagnitud(3.9), NivelMagnitud.bajo);
    expect(nivelMagnitud(5.1), NivelMagnitud.medio);
    expect(nivelMagnitud(7.0), NivelMagnitud.alto);
    expect(nivelMagnitud(null), NivelMagnitud.bajo);
  });

  group('parsearSismos', () {
    final geojson = {
      'type': 'FeatureCollection',
      'features': [
        _feature('a', '20 km W of Ica, Peru', 1000),
        _feature('b', '10 km N of Guayaquil, Ecuador', 3000),
        _feature('c', '5 km S of Lima, Peru', 2000, mag: 5.5),
        {'type': 'Feature', 'properties': null},
      ],
    };

    test('deja solo Perú, ordena del más reciente y lee los campos', () {
      final sismos = parsearSismos(geojson);
      expect(sismos.map((s) => s.id), ['c', 'a']);
      final s = sismos.first;
      expect(s.magnitud, 5.5);
      expect(s.lugar, '5 km al S de Lima, Perú');
      expect(s.profundidadKm, 35.5);
      expect(s.fecha, DateTime.fromMillisecondsSinceEpoch(2000, isUtc: true));
      expect(s.url.toString(), 'https://earthquake.usgs.gov/earthquakes/eventpage/c');
      expect(s.nivel, NivelMagnitud.medio);
    });

    test('puede incluir los países vecinos', () {
      expect(parsearSismos(geojson, soloPeru: false), hasLength(3));
    });

    test('ignora enlaces que no son del USGS', () {
      final f = _feature('x', '1 km E of Nazca, Peru', 1);
      (f['properties'] as Map)['url'] = 'https://ejemplo.com/falso';
      expect(
        parsearSismos({
          'features': [f],
        }).single.url,
        isNull,
      );
    });

    test('tolera respuestas sin lista', () {
      expect(parsearSismos({}), isEmpty);
    });
  });

  group('obtenerSismosRecientes', () {
    test('descarga y convierte la respuesta', () async {
      final cliente = MockClient((pedido) async {
        expect(pedido.url.path, '/fdsnws/event/1/query');
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'features': [_feature('a', '12 km SE of Acarí, Peru', 5)],
            }),
          ),
          200,
        );
      });
      final sismos = await obtenerSismosRecientes(cliente);
      expect(sismos.single.lugar, '12 km al SE de Acarí, Perú');
    });

    test('da un mensaje claro si el servicio falla', () async {
      final cliente = MockClient((_) async => http.Response('error', 503));
      expect(
        () => obtenerSismosRecientes(cliente),
        throwsA(isA<ErrorSismos>().having((e) => e.mensaje, 'mensaje', contains('503'))),
      );
    });

    test('da un mensaje claro sin internet', () async {
      final cliente = MockClient((_) async => throw http.ClientException('sin red'));
      expect(
        () => obtenerSismosRecientes(cliente),
        throwsA(isA<ErrorSismos>().having((e) => e.mensaje, 'mensaje', contains('conexión'))),
      );
    });

    test('da un mensaje claro si la respuesta no es JSON', () async {
      final cliente = MockClient((_) async => http.Response('<html>', 200));
      expect(() => obtenerSismosRecientes(cliente), throwsA(isA<ErrorSismos>()));
    });
  });
}
