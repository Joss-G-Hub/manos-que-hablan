// Las señas que la app puede aprender. Deben ser señas QUIETAS.
//
// Para cambiar una seña, edita esta lista. El "id" identifica los ejemplos
// guardados: si cambias la forma de la mano, vuelve a enseñar esa seña.

class Sena {
  const Sena({required this.id, required this.texto, required this.pista});

  final String id;
  final String texto; // lo que se muestra y se dice en voz alta
  final String pista; // dibujo que recuerda la forma de la mano
}

const List<Sena> senas = [
  Sena(id: 'hola', texto: 'Hola', pista: '🖐️'),
  Sena(id: 'bien', texto: 'Bien', pista: '👍'),
  Sena(id: 'mal', texto: 'Mal', pista: '👎'),
  Sena(id: 'te_quiero', texto: 'Te quiero', pista: '🤟'),
  Sena(id: 'uno', texto: 'Uno', pista: '☝️'),
  Sena(id: 'dos', texto: 'Dos', pista: '✌️'),
  Sena(id: 'tres', texto: 'Tres', pista: '3️⃣'),
  Sena(id: 'cuatro', texto: 'Cuatro', pista: '4️⃣'),
  Sena(id: 'perfecto', texto: 'Perfecto', pista: '👌'),
  Sena(id: 'llamame', texto: 'Llámame', pista: '🤙'),
  Sena(id: 'ayuda', texto: 'Ayuda', pista: '✊'),
];

Sena? buscarSena(String? id) {
  for (final s in senas) {
    if (s.id == id) return s;
  }
  return null;
}
