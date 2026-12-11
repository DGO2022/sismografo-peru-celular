import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sismografo_peru/main.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final cliente = MockClient(
    (_) async => http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'features': [
            {
              'id': 'us1',
              'properties': {'mag': 4.6, 'place': '30 km SW of Ica, Peru', 'time': 0},
              'geometry': {
                'coordinates': [-76.0, -14.2, 40.0],
              },
            },
          ],
        }),
      ),
      200,
    ),
  );

  // Pantalla de un celular común: 360 × 800 puntos.
  void tamanoCelular(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('abre en el sismógrafo con el aviso oficial', (tester) async {
    tamanoCelular(tester);
    await tester.pumpWidget(SismografoApp(cliente: cliente));
    await tester.pump();

    expect(find.text('Sismógrafo Perú'), findsOneWidget);
    expect(find.textContaining('No reemplaza las alertas oficiales del IGP'), findsOneWidget);
    expect(find.text('Detenido'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Iniciar medición'), 200);
    expect(find.text('Iniciar medición'), findsOneWidget);
  });

  testWidgets('el modo demostración arranca y se detiene', (tester) async {
    tamanoCelular(tester);
    await tester.pumpWidget(SismografoApp(cliente: cliente));
    await tester.scrollUntilVisible(find.text('Probar con un sismo simulado'), 200);
    await tester.ensureVisible(find.text('Probar con un sismo simulado'));
    await tester.pump();
    await tester.tap(find.text('Probar con un sismo simulado'));
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(find.text('Calibrando…'), -200);
    expect(find.text('Demostración'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.text('En reposo'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Detener'), 200);
    await tester.ensureVisible(find.text('Detener'));
    await tester.pump();
    await tester.tap(find.text('Detener'));
    await tester.pump();
    expect(find.text('Iniciar medición'), findsOneWidget);
  });

  testWidgets('muestra los sismos recientes traducidos', (tester) async {
    await tester.pumpWidget(SismografoApp(cliente: cliente));
    await tester.tap(find.text('Sismos'));
    await tester.pumpAndSettle();

    expect(find.text('30 km al SO de Ica, Perú'), findsOneWidget);
    expect(find.text('4.6'), findsOneWidget);
    expect(find.text('Ver el último sismo en el IGP'), findsOneWidget);
  });

  testWidgets('la pestaña de información explica el SISMATE', (tester) async {
    await tester.pumpWidget(SismografoApp(cliente: cliente));
    await tester.tap(find.text('Información'));
    await tester.pumpAndSettle();

    expect(find.text('Alertas oficiales'), findsOneWidget);
    expect(find.textContaining('SISMATE'), findsOneWidget);
  });
}
