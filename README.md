# Manos que hablan 🤟

App para Android hecha con **Flutter** que reconoce **señas de la mano** con la cámara del teléfono y las convierte en **texto** y en **voz** (en español).

Funciona **sin internet**: los modelos de detección de manos van dentro de la app.

## ¿Qué hace?

1. Abre la **cámara** (la frontal, si hay; se puede cambiar a la trasera).
2. Detecta **una mano** y sus **21 puntos** (muñeca, nudillos y puntas de los dedos).
3. Compara esa mano con ejemplos guardados usando **KNN** (los vecinos más cercanos).
4. Cuando la seña se mantiene quieta unos instantes, muestra el **texto** en pantalla y lo **dice en voz alta**.

También tiene un modo **"Enseñar señas"**: grabas 20 ejemplos de una seña con tu propia mano y la app aprende a reconocerla mejor. Los ejemplos se guardan en el teléfono.

## Las 11 señas

| Seña | Pista | Seña | Pista |
|---|---|---|---|
| Hola | 🖐️ | Tres | 3️⃣ |
| Bien | 👍 | Cuatro | 4️⃣ |
| Mal | 👎 | Perfecto | 👌 |
| Te quiero | 🤟 | Llámame | 🤙 |
| Uno | ☝️ | Ayuda | ✊ |
| Dos | ✌️ | | |

Son señas **quietas** (la mano no se mueve). La lista está en `lib/senas.dart`.

## ¿Cómo funciona por dentro?

- **Detección de la mano:** paquete [`hand_detection`](https://pub.dev/packages/hand_detection) con dos modelos TensorFlow Lite (`assets/hand_detection/models/`).
- **Convertir la mano en números** (`lib/reconocedor.dart`): los 21 puntos se pasan a 42 números. Se resta la posición de la muñeca (no importa dónde esté la mano en la imagen), se divide por el tamaño de la mano (no importa si está cerca o lejos) y se voltea la mano izquierda (sirve con las dos manos).
- **KNN:** busca los 5 ejemplos más parecidos; si al menos 4 son de la misma seña y están lo bastante cerca, gana esa seña. Si no, la app dice que no la conoce.
- **Estabilizador:** solo acepta una seña si se repite en 5 imágenes seguidas, para evitar parpadeos.
- **Voz:** [`flutter_tts`](https://pub.dev/packages/flutter_tts), con la voz en español del propio teléfono (`lib/voz.dart`).
- **Ejemplos iniciales:** `assets/senas_iniciales.json` trae ejemplos de las 11 señas para que funcione desde el primer momento. Lo que enseñes se guarda en el teléfono (`lib/almacen.dart`).

## Estructura

```
lib/
  main.dart         Pantalla principal: cámara, reconocer y enseñar
  senas.dart        Lista de las 11 señas
  reconocedor.dart  Números de la mano, KNN y estabilizador
  voz.dart          Texto a voz en español
  almacen.dart      Guardar y cargar los ejemplos
assets/
  hand_detection/models/  Modelos de detección de manos (.tflite)
  senas_iniciales.json    Ejemplos iniciales de las señas
test/
  reconocedor_test.dart   Pruebas del reconocedor
```

## Cómo compilarla

Necesitas: [Flutter](https://docs.flutter.dev/get-started/install) (probado con 3.47), Android SDK y un teléfono Android con cámara.

```bash
git clone https://github.com/Joss-G-Hub/manos-que-hablan.git
cd manos-que-hablan
flutter pub get
flutter run                      # con el teléfono conectado por USB
```

Para crear el APK que se instala en cualquier teléfono:

```bash
flutter build apk --release --target-platform android-arm64
```

El APK queda en `build/app/outputs/flutter-apk/app-release.apk`.

> **Nota:** la primera compilación tarda bastante (unos 20 minutos) porque compila OpenCV para Android. Se necesita **CMake** instalado desde el SDK Manager de Android. Las siguientes compilaciones tardan alrededor de 1 minuto.

## Descargar la app

El APK listo para instalar está en [Releases](https://github.com/Joss-G-Hub/manos-que-hablan/releases/latest): descarga `manos-que-hablan.apk` y ábrelo en un teléfono Android.

## Consejos de uso

- Buena luz y la mano completa dentro de la imagen.
- Mantén la seña quieta un momento.
- Si una seña no se reconoce bien, enséñala con tu mano en el modo "Enseñar señas".
