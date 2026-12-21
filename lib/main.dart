// Manos que hablan: reconoce señas quietas y las convierte en texto y voz.
//
// Tiene dos modos (se cambian con el botón de arriba):
// - Reconocer: muestras una seña y la app la escribe y la dice.
// - Enseñar: tocas una seña y la app guarda ejemplos de tu mano.
 
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hand_detection/hand_detection.dart';

import 'almacen.dart';
import 'reconocedor.dart';
import 'senas.dart';
import 'voz.dart';
 
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // La app se usa solo en vertical.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const ManosApp());
}
 
class ManosApp extends StatelessWidget {
  const ManosApp({super.key});
 
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Manos que hablan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: const PruebaCamara(),
    );
  }
}
 
class PruebaCamara extends StatefulWidget {
  const PruebaCamara({super.key});
 
  @override
  State<PruebaCamara> createState() => _PruebaCamaraState();
}
 
class _PruebaCamaraState extends State<PruebaCamara> {
  HandDetector? _detector;
  CameraController? _camara;
  List<CameraDescription> _camaras = [];
  int _indice = 0;
 
  List<Hand> _manos = [];
  bool _ocupado = false; // true mientras se analiza una imagen
  bool _cambiando = false; // true mientras se cambia de cámara
  int _milisegundos = 0;
  String? _error;

  // Reconocer
  final _knn = ClasificadorKnn();
  final _estable = Estabilizador();
  final _voz = Voz();
  bool _hayVoz = true;

  // Enseñar
  static const _ejemplosPorSena = 20;
  bool _ensenando = false;
  Sena? _grabando; // la seña que se está enseñando
  int _cuenta = 0; // 3, 2, 1... antes de empezar a guardar
  int _intento = 0; // cambia al cancelar, para detener la cuenta anterior
  List<List<double>> _nuevos = [];
 
  bool get _esFrontal =>
      _camara?.description.lensDirection == CameraLensDirection.front;
 
  @override
  void initState() {
    super.initState();
    _iniciar();
  }
 
  // 1. Carga el modelo que detecta manos y abre la cámara.
  Future<void> _iniciar() async {
    _voz.preparar().then((hay) {
      if (mounted) setState(() => _hayVoz = hay);
    });
    try {
      _knn.ejemplos.addAll(await cargarEjemplos());
    } catch (e) {
      debugPrint('No se pudieron leer los ejemplos guardados: $e');
    }
    try {
       _detector = await HandDetector.create(
        models: HandModels.bundled(), // van dentro de la app: no necesita internet
        maxDetections: 1,
      );
      _camaras = await availableCameras();
      if (_camaras.isEmpty) {
        throw Exception('Este dispositivo no tiene cámara.');
      }
      final frontal = _camaras.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      _indice = frontal >= 0 ? frontal : 0;
      await _abrirCamara();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }
 
  Future<void> _abrirCamara() async {
    final camara = CameraController(
      _camaras[_indice],
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    await camara.initialize();
    if (!mounted) {
      await camara.dispose();
      return;
    }
    setState(() => _camara = camara);
    await camara.startImageStream(_analizar);
  }
 
  // 2. Recibe cada imagen de la cámara. Si todavía está analizando la
  //    anterior, se salta la nueva para que la app no se trabe.
  Future<void> _analizar(CameraImage imagen) async {
    final camara = _camara;
    final detector = _detector;
    if (_ocupado || _cambiando || camara == null || detector == null) return;
 
    _ocupado = true;
    final reloj = Stopwatch()..start();
    try {
      final manos = await detector.detectFromCameraImage(
        imagen,
        rotation: rotationForFrame(
          width: imagen.width,
          height: imagen.height,
          sensorOrientation: camara.description.sensorOrientation,
          isFrontCamera: _esFrontal,
          deviceOrientation: DeviceOrientation.portraitUp,
        ),
        maxDim: 640,
      );
      if (mounted && !_cambiando) {
        setState(() {
          _manos = manos;
          _milisegundos = reloj.elapsedMilliseconds;
          _usarMano(manos.isEmpty ? null : manos.first);
        });
      }
    } catch (e) {
      debugPrint('Error al analizar la imagen: $e');
    } finally {
      _ocupado = false;
    }
  }
 
  // 3. Con la mano ya detectada: guarda un ejemplo o reconoce la seña.
  void _usarMano(Hand? mano) {
    final numeros = mano == null
        ? null
        : caracteristicas([
            for (final p in mano.landmarks) (p.x, p.y),
          ], izquierda: mano.handedness == Handedness.left);

    if (_ensenando) {
      if (_grabando != null && _cuenta == 0 && numeros != null) {
        _nuevos.add(numeros);
        if (_nuevos.length >= _ejemplosPorSena) _terminarGrabacion();
      }
      return;
    }

    final id = numeros == null ? null : _knn.clasificar(numeros);
    if (_estable.agregar(id)) {
      final sena = buscarSena(id);
      if (sena != null) _voz.decir(sena.texto);
    }
  }

  // 4. Enseñar: cuenta 3, 2, 1 y después _usarMano guarda los ejemplos.
  Future<void> _grabar(Sena sena) async {
    if (_grabando != null) return;
    final intento = ++_intento;
    setState(() {
      _grabando = sena;
      _nuevos = [];
      _cuenta = 3;
    });
    while (_cuenta > 0) {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted || intento != _intento) return;
      setState(() => _cuenta--);
    }
  }

  // Los ejemplos nuevos reemplazan a los anteriores de esa seña.
  Future<void> _terminarGrabacion() async {
    final sena = _grabando!;
    _knn.ejemplos[sena.id] = _nuevos;
    _cancelarGrabacion();
    var mensaje = 'Aprendí "${sena.texto}"';
    try {
      await guardarEjemplos(_knn.ejemplos);
    } catch (e) {
      mensaje = 'No se pudo guardar "${sena.texto}": $e';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mensaje)));
  }

  void _cancelarGrabacion() {
    _intento++;
    _grabando = null;
    _cuenta = 0;
    _nuevos = [];
  }

  void _cambiarModo() {
    _voz.callar();
    setState(() {
      _cancelarGrabacion();
      _estable.reiniciar();
      _ensenando = !_ensenando;
    });
  }

  Future<void> _cambiarCamara() async {
    if (_camaras.length < 2 || _cambiando) return;
    final anterior = _camara;
    setState(() {
      _cambiando = true;
      _camara = null;
      _manos = [];
      _cancelarGrabacion();
      _estable.reiniciar();
    });
    try {
      await anterior?.dispose();
      _indice = (_indice + 1) % _camaras.length;
      await _abrirCamara();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _cambiando = false);
    }
  }
 
  @override
  void dispose() {
    _camara?.dispose();
    _detector?.dispose();
    _voz.callar();
    super.dispose();
  }
 
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(_ensenando ? 'Enseñar señas' : 'Manos que hablan'),
        actions: [
          IconButton(
            tooltip: _ensenando ? 'Volver a reconocer' : 'Enseñar señas',
            icon: Icon(_ensenando ? Icons.check : Icons.school),
            onPressed: _cambiarModo,
          ),
          IconButton(
            tooltip: 'Cambiar de cámara',
            icon: const Icon(Icons.cameraswitch),
            onPressed: _cambiarCamara,
          ),
        ],
      ),
      body: _contenido(),
    );
  }
 
  Widget _contenido() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SelectableText(
            'No se pudo iniciar:\n\n$_error',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }
 
    final camara = _camara;
    if (camara == null || !camara.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
 
    return Column(
      children: [
        Expanded(
          child: Center(
            child: CameraPreview(
              camara,
              child: CustomPaint(
                painter: PintorMano(manos: _manos, espejo: _esFrontal),
              ),
            ),
          ),
        ),
        _ensenando ? _panelEnsenar() : _panelReconocer(),
      ],
    );
  }

  Widget _panel({required Color color, required List<Widget> hijos}) {
    return Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.all(16),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: hijos),
      ),
    );
  }

  // Panel de abajo en modo Reconocer: la seña en texto grande.
  Widget _panelReconocer() {
    final sena = buscarSena(_estable.actual);
    final String detalle;
    if (_knn.ejemplos.isEmpty) {
      detalle = 'Primero enséñame las señas: toca el birrete de arriba';
    } else if (_manos.isEmpty) {
      detalle = 'Muestra tu mano a la cámara';
    } else {
      detalle = 'Mano detectada ($_milisegundos ms)';
    }
    return _panel(
      color: sena != null ? Colors.teal : Colors.grey.shade800,
      hijos: [
        Text(
          sena == null ? '...' : '${sena.pista} ${sena.texto}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 40,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          detalle,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        if (!_hayVoz)
          const Text(
            'Este teléfono no tiene una voz en español instalada',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.amber, fontSize: 14),
          ),
      ],
    );
  }

  // Panel de abajo en modo Enseñar: un botón por cada seña.
  Widget _panelEnsenar() {
    final sena = _grabando;
    final String mensaje;
    if (sena == null) {
      mensaje = 'Toca una seña y hazla frente a la cámara';
    } else if (_cuenta > 0) {
      mensaje = 'Prepara ${sena.pista} ${sena.texto}: $_cuenta';
    } else {
      mensaje =
          'Mueve un poco la mano, sin cambiar la seña: '
          '${_nuevos.length} de $_ejemplosPorSena';
    }
    return _panel(
      color: sena != null ? Colors.teal : Colors.grey.shade800,
      hijos: [
        Text(
          mensaje,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            for (final s in senas)
              ActionChip(
                // El visto indica que esa seña ya tiene ejemplos.
                label: Text(
                  '${s.pista} ${s.texto}${_knn.cantidad(s.id) > 0 ? ' ✓' : ''}',
                ),
                onPressed: sena == null ? () => _grabar(s) : null,
              ),
          ],
        ),
      ],
    );
  }
}
 
// 5. Dibuja los 21 puntos y las líneas sobre la imagen de la cámara.
class PintorMano extends CustomPainter {
  PintorMano({required this.manos, required this.espejo});
 
  final List<Hand> manos;
  final bool espejo; // la cámara frontal se ve como un espejo
 
  @override
  void paint(Canvas canvas, Size size) {
    final linea = Paint()
      ..color = Colors.tealAccent
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final punto = Paint()..color = Colors.white;
 
    for (final mano in manos) {
      // Convierte la posición en la imagen a la posición en la pantalla.
      Offset ubicar(HandLandmark p) {
        final x = p.x / mano.imageWidth * size.width;
        final y = p.y / mano.imageHeight * size.height;
        return Offset(espejo ? size.width - x : x, y);
      }
 
      for (final union in handLandmarkConnections) {
        final a = mano.getLandmark(union[0]);
        final b = mano.getLandmark(union[1]);
        if (a != null && b != null) {
          canvas.drawLine(ubicar(a), ubicar(b), linea);
        }
      }
      for (final p in mano.landmarks) {
        canvas.drawCircle(ubicar(p), 6, punto);
      }
    }
  }
 
  @override
  bool shouldRepaint(PintorMano anterior) => true;
}