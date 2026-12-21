// El "cerebro" de la app: convierte la mano en números y busca a qué
// ejemplos guardados se parece más (KNN).

import 'dart:math';

/// Convierte los 21 puntos de la mano en 42 números comparables.
///
/// - Resta la muñeca (punto 0): no importa en qué parte de la imagen está.
/// - Divide por el tamaño de la mano: no importa si está cerca o lejos.
/// - Voltea la mano izquierda: sirve para las dos manos.
///
/// Devuelve null si no están los 21 puntos.
List<double>? caracteristicas(
  List<(double, double)> puntos, {
  bool izquierda = false,
}) {
  if (puntos.length != 21) return null;
  final (mx, my) = puntos[0];

  var tamano = 0.0;
  for (final (x, y) in puntos) {
    tamano = max(tamano, sqrt(pow(x - mx, 2) + pow(y - my, 2)));
  }
  if (tamano == 0) return null;

  final lado = izquierda ? -1 : 1;
  return [
    for (final (x, y) in puntos) ...[
      lado * (x - mx) / tamano,
      (y - my) / tamano,
    ],
  ];
}

/// KNN: mira los [k] ejemplos más parecidos y gana la seña con más votos.
class ClasificadorKnn {
  ClasificadorKnn({this.k = 5, this.votosMinimos = 4, this.distanciaMaxima = 0.2});

  final int k;

  /// Cuántos de los [k] vecinos deben estar de acuerdo.
  final int votosMinimos;

  /// Si un ejemplo está más lejos que esto, no vota. Así la app puede
  /// decir "no conozco esta seña". Más bajo = más estricta.
  final double distanciaMaxima;

  /// Ejemplos guardados: id de la seña -> lista de ejemplos.
  final Map<String, List<List<double>>> ejemplos = {};

  int cantidad(String id) => ejemplos[id]?.length ?? 0;

  /// Devuelve el id de la seña, o null si no se parece a ninguna.
  String? clasificar(List<double> mano) {
    final vecinos = <(double, String)>[
      for (final MapEntry(key: id, value: lista) in ejemplos.entries)
        for (final ejemplo in lista) (_distancia(mano, ejemplo), id),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    final votos = <String, int>{};
    for (final (distancia, id) in vecinos.take(k)) {
      if (distancia > distanciaMaxima) break;
      votos[id] = (votos[id] ?? 0) + 1;
    }
    for (final MapEntry(key: id, value: n) in votos.entries) {
      if (n >= votosMinimos) return id;
    }
    return null;
  }

  // Separación promedio entre los puntos de las dos manos.
  double _distancia(List<double> a, List<double> b) {
    var suma = 0.0;
    for (var i = 0; i < a.length; i++) {
      suma += pow(a[i] - b[i], 2);
    }
    return sqrt(suma / (a.length / 2));
  }
}

/// Evita parpadeos: acepta una seña solo si se repite varias imágenes seguidas.
class Estabilizador {
  Estabilizador({this.repeticiones = 5});

  final int repeticiones;
  String? _candidata;
  int _veces = 0;

  /// La seña confirmada en este momento (null = ninguna).
  String? actual;

  /// Recibe el resultado de una imagen. Devuelve true solo cuando se
  /// confirma una seña nueva, que es el momento de decirla en voz alta.
  bool agregar(String? id) {
    if (id == _candidata) {
      _veces++;
    } else {
      _candidata = id;
      _veces = 1;
    }
    if (_veces < repeticiones || id == actual) return false;
    actual = id;
    return id != null;
  }

  void reiniciar() {
    _candidata = null;
    _veces = 0;
    actual = null;
  }
}
