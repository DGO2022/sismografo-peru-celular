import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../nucleo/hora_peru.dart';
import '../nucleo/sismos_usgs.dart';
import '../tema.dart';

/// Lista de sismos de los últimos 7 días en Perú.
class PantallaSismos extends StatefulWidget {
  const PantallaSismos({super.key, required this.cliente, required this.visible});

  final http.Client cliente;

  /// Se carga la lista la primera vez que se abre la pestaña.
  final bool visible;

  @override
  State<PantallaSismos> createState() => _PantallaSismosState();
}

class _PantallaSismosState extends State<PantallaSismos> {
  List<Sismo>? _sismos;
  String? _error;
  bool _cargando = false;
  DateTime? _actualizado;

  @override
  void didUpdateWidget(PantallaSismos anterior) {
    super.didUpdateWidget(anterior);
    if (widget.visible && _sismos == null && !_cargando) _cargar();
  }

  @override
  void initState() {
    super.initState();
    if (widget.visible) _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final sismos = await obtenerSismosRecientes(widget.cliente);
      if (!mounted) return;
      setState(() {
        _sismos = sismos;
        _actualizado = DateTime.now();
      });
    } on ErrorSismos catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _abrir(Uri url) async {
    final abierto = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!abierto && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No se pudo abrir el enlace.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final sismos = _sismos;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sismos recientes'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _cargando ? null : _cargar,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _cargar,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text(
              'Últimos 7 días, magnitud 3.5 o más. Datos del catálogo público del USGS; '
              'el reporte oficial en Perú es del IGP.',
              style: tema.textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _abrir(Uri.parse(paginaIgp)),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Ver el último sismo en el IGP'),
              ),
            ),
            if (_cargando && sismos == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null)
              Card(
                child: ListTile(
                  leading: Icon(Icons.cloud_off, color: tema.colorScheme.error),
                  title: const Text('No se pudo cargar la lista'),
                  subtitle: Text(_error!),
                  trailing: TextButton(onPressed: _cargar, child: const Text('Reintentar')),
                ),
              ),
            if (sismos != null && sismos.isEmpty && _error == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No hay sismos de magnitud 3.5 o más en Perú en los últimos 7 días.'),
              ),
            if (sismos != null && sismos.isNotEmpty)
              Card(
                child: Column(
                  children: [for (final s in sismos) _FilaSismo(sismo: s, alAbrir: _abrir)],
                ),
              ),
            if (_actualizado != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Actualizado a las ${horaPeru(_actualizado!)}', style: tema.textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}

class _FilaSismo extends StatelessWidget {
  const _FilaSismo({required this.sismo, required this.alAbrir});

  final Sismo sismo;
  final void Function(Uri) alAbrir;

  @override
  Widget build(BuildContext context) {
    final mag = sismo.magnitud;
    final profundidad = sismo.profundidadKm;
    final detalles = [
      '${fechaHoraPeru(sismo.fecha)} (${hace(sismo.fecha)})',
      if (profundidad != null) 'Profundidad ${profundidad.round()} km',
      'A ${sismo.distanciaLimaKm} km de Lima',
    ];
    final url = sismo.url;

    return ListTile(
      leading: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colorMagnitud(sismo.nivel), borderRadius: BorderRadius.circular(12)),
        child: Text(
          mag == null ? '–' : mag.toStringAsFixed(1),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      title: Text(sismo.lugar),
      subtitle: Text(detalles.join(' · ')),
      isThreeLine: true,
      trailing: url == null ? null : const Icon(Icons.chevron_right),
      onTap: url == null ? null : () => alAbrir(url),
    );
  }
}
