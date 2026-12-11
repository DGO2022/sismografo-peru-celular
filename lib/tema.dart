import 'package:material_ui/material_ui.dart';

import 'nucleo/procesamiento.dart';
import 'nucleo/sismos_usgs.dart';

/// Rojo de la bandera del Perú como color base.
const Color rojoPeru = Color(0xFFD91023);

ThemeData _tema(Brightness brillo) {
  final esquema = ColorScheme.fromSeed(seedColor: rojoPeru, brightness: brillo);
  return ThemeData(
    colorScheme: esquema,
    useMaterial3: true,
    cardTheme: CardThemeData(
      elevation: 0,
      color: esquema.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: EdgeInsets.zero,
    ),
    appBarTheme: const AppBarTheme(centerTitle: false),
  );
}

ThemeData temaClaro() => _tema(Brightness.light);
ThemeData temaOscuro() => _tema(Brightness.dark);

/// Colores de los tres ejes del gráfico.
const Color colorEjeX = Color(0xFF3B82F6);
const Color colorEjeY = Color(0xFF10B981);
const Color colorEjeZ = Color(0xFFF59E0B);

/// Color según la intensidad estimada.
Color colorIntensidad(Intensidad i) {
  if (i.nivel <= 2) return const Color(0xFF16A34A);
  if (i.nivel <= 4) return const Color(0xFFCA8A04);
  if (i.nivel <= 6) return const Color(0xFFEA580C);
  return const Color(0xFFDC2626);
}

/// Color según la magnitud de un sismo.
Color colorMagnitud(NivelMagnitud nivel) => switch (nivel) {
  NivelMagnitud.bajo => const Color(0xFF16A34A),
  NivelMagnitud.medio => const Color(0xFFEA580C),
  NivelMagnitud.alto => const Color(0xFFDC2626),
};
