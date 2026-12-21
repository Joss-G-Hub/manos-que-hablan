import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:manos_que_hablan/reconocedor.dart';

typedef Puntos = List<(double, double)>;

// Mano inventada: la muñeca y cinco dedos, cada uno con su largo.
// [giro] en radianes: pi deja la mano boca abajo.
Puntos mano(List<double> largos, {double giro = 0, Random? ruido}) {
  double r() => ruido == null ? 0 : (ruido.nextDouble() - 0.5) * 4;
  return [
    (0.0, 0.0),
    for (var d = 0; d < 5; d++)
      for (var j = 1; j <= 4; j++)
        () {
          final angulo = -pi / 2 + (d - 2) * 0.3 + giro;
          final largo = 40 + largos[d] * j / 4;
          return (cos(angulo) * largo + r(), sin(angulo) * largo + r());
        }(),
  ];
}

const abierta = [60.0, 80.0, 90.0, 80.0, 60.0];
const pulgar = [80.0, 5.0, 5.0, 5.0, 5.0];
const dos = [5.0, 80.0, 90.0, 5.0, 5.0];

ClasificadorKnn entrenado() {
  final azar = Random(1);
  final knn = ClasificadorKnn();
  for (final (id, largos, giro) in [
    ('hola', abierta, 0.0),
    ('bien', pulgar, 0.0),
    ('mal', pulgar, pi),
    ('dos', dos, 0.0),
  ]) {
    knn.ejemplos[id] = [
      for (var i = 0; i < 20; i++)
        caracteristicas(mano(largos, giro: giro, ruido: azar))!,
    ];
  }
  return knn;
}

void main() {
  test('la posición y el tamaño de la mano no cambian los números', () {
    final a = caracteristicas(mano(abierta))!;
    final b = caracteristicas([
      for (final (x, y) in mano(abierta)) (x * 3 + 200, y * 3 + 50),
    ])!;
    for (var i = 0; i < a.length; i++) {
      expect(b[i], closeTo(a[i], 1e-9));
    }
  });

  test('la mano izquierda equivale a la derecha volteada', () {
    final derecha = caracteristicas(mano(pulgar))!;
    final izquierda = caracteristicas([
      for (final (x, y) in mano(pulgar)) (-x, y),
    ], izquierda: true)!;
    for (var i = 0; i < derecha.length; i++) {
      expect(izquierda[i], closeTo(derecha[i], 1e-9));
    }
  });

  test('sin los 21 puntos no hay resultado', () {
    expect(caracteristicas([]), isNull);
  });

  test('KNN reconoce cada seña, también pulgar arriba y pulgar abajo', () {
    final knn = entrenado();
    final azar = Random(2);
    String? ver(List<double> largos, [double giro = 0]) => knn.clasificar(
      caracteristicas(mano(largos, giro: giro, ruido: azar))!,
    );
    expect(ver(abierta), 'hola');
    expect(ver(pulgar), 'bien');
    expect(ver(pulgar, pi), 'mal');
    expect(ver(dos), 'dos');
  });

  test('KNN no inventa: desconocida o sin ejemplos da null', () {
    final rara = caracteristicas(mano(abierta, giro: pi / 2))!;
    expect(entrenado().clasificar(rara), isNull);
    expect(ClasificadorKnn().clasificar(rara), isNull);
  });

  test('el estabilizador avisa una sola vez por seña', () {
    final e = Estabilizador(repeticiones: 3);
    expect([for (var i = 0; i < 6; i++) e.agregar('hola')],
        [false, false, true, false, false, false]);
    // Un parpadeo de una imagen no la cambia.
    expect(e.agregar(null), isFalse);
    expect(e.actual, 'hola');
    // Al bajar la mano se olvida, y se puede repetir la misma seña.
    for (var i = 0; i < 3; i++) {
      e.agregar(null);
    }
    expect(e.actual, isNull);
    expect([for (var i = 0; i < 3; i++) e.agregar('hola')].last, isTrue);
  });
}
