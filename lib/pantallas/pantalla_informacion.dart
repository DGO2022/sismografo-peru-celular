import 'package:material_ui/material_ui.dart';

class PantallaInformacion extends StatelessWidget {
  const PantallaInformacion({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Información')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: const [
          _Seccion(
            icono: Icons.campaign_outlined,
            titulo: 'Alertas oficiales',
            parrafos: [
              'Esta app es educativa y no emite alertas. En Perú, el reporte oficial de cada sismo '
                  'lo da el Instituto Geofísico del Perú (IGP).',
              'Las alertas de emergencia llegan al celular por el SISMATE, el sistema de mensajería '
                  'de alerta temprana del Ministerio de Transportes y Comunicaciones (MTC).',
              'Emergencias: Bomberos 116 · Policía 105 · SAMU 106.',
            ],
          ),
          SizedBox(height: 12),
          _Seccion(
            icono: Icons.sensors,
            titulo: 'Cómo funciona',
            parrafos: [
              'El celular tiene un acelerómetro que mide su movimiento unas 50 veces por segundo en '
                  'tres ejes (X, Y, Z).',
              'Un filtro pasa altos quita la gravedad y los movimientos lentos, y deja solo la vibración.',
              'Para detectar un temblor se usa el método STA/LTA de los sismógrafos: compara la energía '
                  'de los últimos 0.5 s con la de los últimos 10 s. Si sube varias veces, se registra.',
              'La intensidad (escala de Mercalli Modificada) se estima con la fórmula de Wald y otros '
                  '(1999). Es solo una referencia: el celular mide su propia vibración, no la del suelo.',
            ],
          ),
          SizedBox(height: 12),
          _Seccion(
            icono: Icons.health_and_safety_outlined,
            titulo: 'Durante un sismo',
            parrafos: [
              'Mantén la calma y aléjate de ventanas y objetos que puedan caer.',
              'Si puedes salir con seguridad, ve a una zona segura; si no, protégete en un lugar seguro '
                  'dentro del edificio. No uses ascensores.',
              'Después, sigue solo la información de fuentes oficiales. Si estás en la costa y el sismo '
                  'fue fuerte, aléjate del mar y sigue las indicaciones de las autoridades.',
            ],
          ),
          SizedBox(height: 12),
          _Seccion(
            icono: Icons.code,
            titulo: 'Sobre la app',
            parrafos: [
              'Proyecto de código abierto hecho con Flutter. Los sismos recientes vienen del catálogo '
                  'público del USGS (Servicio Geológico de Estados Unidos).',
            ],
          ),
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.icono, required this.titulo, required this.parrafos});

  final IconData icono;
  final String titulo;
  final List<String> parrafos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, color: tema.colorScheme.primary),
                const SizedBox(width: 8),
                Text(titulo, style: tema.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 8),
            for (final p in parrafos)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(p, style: tema.textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}
