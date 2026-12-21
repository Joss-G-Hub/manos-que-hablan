// Dice un texto en voz alta en español, con la voz del propio teléfono.

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class Voz {
  final FlutterTts _tts = FlutterTts();

  /// Devuelve false si el teléfono no tiene una voz en español.
  Future<bool> preparar() async {
    try {
      for (final idioma in ['es-US', 'es-MX', 'es-ES']) {
        if (await _tts.isLanguageAvailable(idioma) == true) {
          await _tts.setLanguage(idioma);
          await _tts.setSpeechRate(0.5);
          return true;
        }
      }
    } catch (e) {
      debugPrint('Error al preparar la voz: $e');
    }
    return false;
  }

  Future<void> decir(String texto) async {
    try {
      await _tts.stop();
      await _tts.speak(texto);
    } catch (e) {
      debugPrint('Error al hablar: $e');
    }
  }

  Future<void> callar() async {
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('Error al detener la voz: $e');
    }
  }
}
