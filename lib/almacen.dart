// Guarda los ejemplos en un archivo del teléfono, para no tener que
// enseñar las señas cada vez que se abre la app.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

Future<File> _archivo() async {
  final carpeta = await getApplicationDocumentsDirectory();
  return File('${carpeta.path}/ejemplos.json');
}

Future<void> guardarEjemplos(Map<String, List<List<double>>> ejemplos) async {
  await (await _archivo()).writeAsString(jsonEncode(ejemplos), flush: true);
}

Future<Map<String, List<List<double>>>> cargarEjemplos() async {
  final archivo = await _archivo();
  // Sin señas propias todavía: usa las que vienen incluidas en la app.
  final texto = await archivo.exists()
      ? await archivo.readAsString()
      : await rootBundle.loadString('assets/senas_iniciales.json');
  final datos = jsonDecode(texto) as Map<String, dynamic>;
  return {
    for (final MapEntry(key: id, value: lista) in datos.entries)
      id: [
        for (final ejemplo in lista as List)
          [for (final n in ejemplo as List) (n as num).toDouble()],
      ],
  };
}
