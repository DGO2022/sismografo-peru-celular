import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../nucleo/controlador.dart';
import '../nucleo/fuentes.dart';
import '../nucleo/hora_peru.dart';
import '../nucleo/preferencias.dart';
import '../nucleo/registro.dart';
import '../tema.dart';
import '../widgets/grafico_senal.dart';

class PantallaSismografo extends StatefulWidget {
  const PantallaSismografo({super.key});

  @override
  State<PantallaSismografo> createState() => _PantallaSismografoState();
}

class _PantallaSismografoState extends State<PantallaSismografo> {
  final _registro = RegistroEventos();
  late final ControladorSismografo _control = ControladorSismografo(alDetectar: _guardarEvento);
  final _preferencias = PreferenciasSismografo();
  late Sensibilidad _sensibilidadGuardada = _control.sensibilidad;
  List<EventoVibracion> _eventos = [];

  @override
  void initState() {
    super.initState();
    _registro.cargar().then((e) {
      if (mounted) setState(() => _eventos = e);
    });
    _preferencias.cargarSensibilidad().then((s) {
      if (!mounted) return;
      _sensibilidadGuardada = s;
      _control.sensibilidad = s;
    });
    _control.addListener(_recordarSensibilidad);
  }

  @override
  void dispose() {
    _mantenerPantalla(false);
    _control.removeListener(_recordarSensibilidad);
    _control.dispose();
    super.dispose();
  }

  Future<void> _guardarEvento(EventoVibracion evento) async {
    final eventos = await _registro.agregar(evento);
    if (!mounted) return;
    setState(() => _eventos = eventos);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Vibración registrada: intensidad estimada ${evento.intensidad.romano} '
          '(${evento.intensidad.descripcion.toLowerCase()}).',
        ),
      ),
    );
  }

  /// Guarda la sensibilidad cuando cambia, para usarla la próxima vez.
  void _recordarSensibilidad() {
    final actual = _control.sensibilidad;
    if (actual == _sensibilidadGuardada) return;
    _sensibilidadGuardada = actual;
    _preferencias.guardarSensibilidad(actual).catchError((_) {});
  }

  void _mantenerPantalla(bool encendida) {
    // No es crítico: si falla, la app sigue funcionando.
    WakelockPlus.toggle(enable: encendida).catchError((_) {});
  }

  void _iniciar({required bool demostracion}) {
    _control.iniciar(demostracion ? fuenteDemostracion() : fuenteAcelerometro(), simulado: demostracion);
    _mantenerPantalla(true);
  }

  void _detener() {
    _control.detener();
    _mantenerPantalla(false);
  }

  Future<void> _copiarCsv() async {
    await Clipboard.setData(ClipboardData(text: eventosACsv(_eventos)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Registro copiado como CSV. Puedes pegarlo en Excel o Google Sheets.')),
    );
  }

  Future<void> _borrarRegistro() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Borrar el registro?'),
        content: const Text('Se borrarán todas las vibraciones guardadas en este celular.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmar != true) return;
    await _registro.borrarTodo();
    if (mounted) setState(() => _eventos = []);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sismógrafo Perú')),
      body: ListenableBuilder(
        listenable: _control,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const _AvisoOficial(),
            const SizedBox(height: 12),
            _PanelLectura(control: _control),
            const SizedBox(height: 12),
            GraficoSenal(
              x: _control.ejeX.valores(),
              y: _control.ejeY.valores(),
              z: _control.ejeZ.valores(),
              capacidad: _control.ejeX.capacidad,
            ),
            const SizedBox(height: 6),
            const _Leyenda(),
            const SizedBox(height: 12),
            _Controles(
              control: _control,
              alIniciar: () => _iniciar(demostracion: false),
              alDemostrar: () => _iniciar(demostracion: true),
              alDetener: _detener,
            ),
            if (_control.error != null) ...[
              const SizedBox(height: 8),
              Text(_control.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            _ListaEventos(eventos: _eventos, alCopiar: _copiarCsv, alBorrar: _borrarRegistro),
          ],
        ),
      ),
    );
  }
}

class _AvisoOficial extends StatelessWidget {
  const _AvisoOficial();

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: esquema.errorContainer, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: esquema.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Herramienta educativa. No reemplaza las alertas oficiales del IGP ni del SISMATE.',
              style: TextStyle(color: esquema.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelLectura extends StatelessWidget {
  const _PanelLectura({required this.control});

  final ControladorSismografo control;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final intensidad = control.intensidadReciente;
    final (texto, icono, color) = switch (control.estado) {
      EstadoSismografo.detenido => ('Detenido', Icons.pause_circle_outline, tema.colorScheme.outline),
      EstadoSismografo.calibrando => ('Calibrando…', Icons.tune, const Color(0xFF2563EB)),
      EstadoSismografo.enReposo => ('En reposo', Icons.check_circle_outline, const Color(0xFF16A34A)),
      EstadoSismografo.vibracion => ('¡Vibración detectada!', Icons.vibration, const Color(0xFFDC2626)),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, color: color, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w600),
                  ),
                ),
                if (control.simulado && control.enMarcha)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: tema.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Demostración',
                      style: tema.textTheme.labelSmall?.copyWith(
                        color: tema.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Dato(
                    titulo: 'Aceleración',
                    valor: control.aceleracionActual.toStringAsFixed(3),
                    unidad: 'm/s²',
                  ),
                ),
                Expanded(
                  child: _Dato(
                    titulo: 'Pico (10 s)',
                    valor: control.picoReciente.toStringAsFixed(3),
                    unidad: 'm/s²',
                  ),
                ),
                Expanded(
                  child: _Dato(
                    titulo: 'Intensidad',
                    valor: intensidad.romano,
                    unidad: intensidad.descripcion,
                    color: colorIntensidad(intensidad),
                  ),
                ),
              ],
            ),
            if (control.golpesDescartados > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Golpes ignorados: ${control.golpesDescartados} (sacudidas muy cortas que no son sismos)',
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.titulo, required this.valor, required this.unidad, this.color});

  final String titulo;
  final String valor;
  final String unidad;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(titulo, style: tema.textTheme.labelMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(
          valor,
          style: tema.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        Text(unidad, style: tema.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    Widget punto(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(t, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Wrap(
      spacing: 14,
      children: [
        punto(colorEjeX, 'Eje X'),
        punto(colorEjeY, 'Eje Y'),
        punto(colorEjeZ, 'Eje Z'),
        Text('Últimos 10 s', style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _Controles extends StatelessWidget {
  const _Controles({
    required this.control,
    required this.alIniciar,
    required this.alDemostrar,
    required this.alDetener,
  });

  final ControladorSismografo control;
  final VoidCallback alIniciar;
  final VoidCallback alDemostrar;
  final VoidCallback alDetener;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (control.enMarcha)
          FilledButton.icon(
            onPressed: alDetener,
            icon: const Icon(Icons.stop_rounded),
            label: const Text('Detener'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          )
        else ...[
          FilledButton.icon(
            onPressed: alIniciar,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Iniciar medición'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: alDemostrar,
            icon: const Icon(Icons.science_outlined),
            label: const Text('Probar con un sismo simulado'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
        ],
        const SizedBox(height: 16),
        Text('Sensibilidad', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 6),
        SegmentedButton<Sensibilidad>(
          segments: [for (final s in Sensibilidad.values) ButtonSegment(value: s, label: Text(s.etiqueta))],
          selected: {control.sensibilidad},
          onSelectionChanged: (v) => control.sensibilidad = v.first,
        ),
        const SizedBox(height: 10),
        Text(
          'Para medir mejor, deja el celular sobre una superficie firme y plana, sin tocarlo.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _ListaEventos extends StatelessWidget {
  const _ListaEventos({required this.eventos, required this.alCopiar, required this.alBorrar});

  final List<EventoVibracion> eventos;
  final VoidCallback alCopiar;
  final VoidCallback alBorrar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Vibraciones registradas', style: tema.textTheme.titleMedium)),
            IconButton(
              tooltip: 'Copiar como CSV',
              onPressed: eventos.isEmpty ? null : alCopiar,
              icon: const Icon(Icons.copy_all_outlined),
            ),
            IconButton(
              tooltip: 'Borrar registro',
              onPressed: eventos.isEmpty ? null : alBorrar,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        if (eventos.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Aún no hay vibraciones. Cuando el celular detecte una, aparecerá aquí.',
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final e in eventos.take(20))
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: colorIntensidad(e.intensidad),
                      foregroundColor: Colors.white,
                      child: Text(e.intensidad.romano, style: const TextStyle(fontSize: 13)),
                    ),
                    title: Text('${fechaHoraPeru(e.inicio)}${e.simulado ? ' · simulado' : ''}'),
                    subtitle: Text(
                      'Pico ${e.picoMs2.toStringAsFixed(3)} m/s² · '
                      '${(e.duracion.inMilliseconds / 1000).toStringAsFixed(1)} s · '
                      '${e.intensidad.descripcion}',
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
