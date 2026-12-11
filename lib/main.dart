import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'pantallas/pantalla_informacion.dart';
import 'pantallas/pantalla_sismografo.dart';
import 'pantallas/pantalla_sismos.dart';
import 'tema.dart';

void main() {
  runApp(SismografoApp(cliente: http.Client()));
}

class SismografoApp extends StatelessWidget {
  const SismografoApp({super.key, required this.cliente});

  /// Cliente HTTP para la lista de sismos (se reemplaza en las pruebas).
  final http.Client cliente;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sismógrafo Perú',
      debugShowCheckedModeBanner: false,
      theme: temaClaro(),
      darkTheme: temaOscuro(),
      home: Inicio(cliente: cliente),
    );
  }
}

class Inicio extends StatefulWidget {
  const Inicio({super.key, required this.cliente});

  final http.Client cliente;

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _pestana = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack mantiene el sismógrafo midiendo al cambiar de pestaña.
      body: IndexedStack(
        index: _pestana,
        children: [
          const PantallaSismografo(),
          PantallaSismos(cliente: widget.cliente, visible: _pestana == 1),
          const PantallaInformacion(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: (i) => setState(() => _pestana = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.graphic_eq), label: 'Sismógrafo'),
          NavigationDestination(icon: Icon(Icons.public), label: 'Sismos'),
          NavigationDestination(icon: Icon(Icons.info_outline), label: 'Información'),
        ],
      ),
    );
  }
}
