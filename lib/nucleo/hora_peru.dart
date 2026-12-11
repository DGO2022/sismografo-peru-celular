/// Perú usa UTC−5 todo el año (no tiene horario de verano).
const Duration desfasePeru = Duration(hours: -5);

String _dos(int n) => n.toString().padLeft(2, '0');

/// Convierte un instante a la hora de Perú.
DateTime aHoraPeru(DateTime instante) => instante.toUtc().add(desfasePeru);

/// "11/12/2026 15:20" en hora de Perú.
String fechaHoraPeru(DateTime instante) {
  final p = aHoraPeru(instante);
  return '${_dos(p.day)}/${_dos(p.month)}/${p.year} ${_dos(p.hour)}:${_dos(p.minute)}';
}

/// "15:20:07" en hora de Perú.
String horaPeru(DateTime instante) {
  final p = aHoraPeru(instante);
  return '${_dos(p.hour)}:${_dos(p.minute)}:${_dos(p.second)}';
}

/// "hace 5 min", "hace 3 h", "hace 2 días".
String hace(DateTime instante, {DateTime? ahora}) {
  final diferencia = (ahora ?? DateTime.now()).difference(instante);
  if (diferencia.inMinutes < 1) return 'hace un momento';
  if (diferencia.inMinutes < 60) return 'hace ${diferencia.inMinutes} min';
  if (diferencia.inHours < 24) return 'hace ${diferencia.inHours} h';
  final dias = diferencia.inDays;
  return dias == 1 ? 'hace 1 día' : 'hace $dias días';
}
