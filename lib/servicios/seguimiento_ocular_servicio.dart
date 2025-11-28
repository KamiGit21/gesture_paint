import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../modelos/modelo_ojo.dart';
import '../modelos/calibracion_modelo.dart';

/// Servicio principal de seguimiento ocular
class SeguimientoOcularServicio extends ChangeNotifier {
  final FaceDetector _faceDetector;
  CalibracionModelo _calibracion;
  ConfiguracionOcular _configuracion;
  EstadoSeguimiento _estado = EstadoSeguimiento.inactivo;
  ModeloOjo? _ultimaPosicion;
  
  // Para suavizado de movimiento
  final List<Offset> _historiaPosiciones = [];
  static const int _tamanoHistoria = 5;

  // Para detección de parpadeos
  DateTime? _inicioParpadeo;
  bool _estabaParpadeando = false;
  final _controladorParpadeos = StreamController<void>.broadcast();

  SeguimientoOcularServicio({
    CalibracionModelo? calibracion,
    ConfiguracionOcular? configuracion,
  })  : _calibracion = calibracion ?? CalibracionModelo(),
        _configuracion = configuracion ?? ConfiguracionOcular(),
        _faceDetector = FaceDetector(
          options: FaceDetectorOptions(
            enableContours: true,
            enableClassification: true,
            enableLandmarks: true,
            enableTracking: true,
            minFaceSize: 0.15,
            performanceMode: FaceDetectorMode.accurate,
          ),
        );

  EstadoSeguimiento get estado => _estado;
  ModeloOjo? get ultimaPosicion => _ultimaPosicion;
  CalibracionModelo get calibracion => _calibracion;
  ConfiguracionOcular get configuracion => _configuracion;
  Stream<void> get onParpadeo => _controladorParpadeos.stream;

  /// Actualiza la configuración
  void actualizarConfiguracion(ConfiguracionOcular nuevaConfig) {
    _configuracion = nuevaConfig;
    notifyListeners();
  }

  /// Inicia el seguimiento ocular
  void iniciar() {
    _estado = EstadoSeguimiento.activo;
    notifyListeners();
  }

  /// Detiene el seguimiento ocular
  void detener() {
    _estado = EstadoSeguimiento.inactivo;
    _historiaPosiciones.clear();
    notifyListeners();
  }

  /// Procesa una imagen de la cámara y detecta la posición del ojo
  Future<ModeloOjo?> procesarImagen(
    CameraImage image,
    Size screenSize,
  ) async {
    if (_estado != EstadoSeguimiento.activo) return null;

    try {
      // Convertir CameraImage a InputImage
      final inputImage = _convertirAInputImage(image);
      if (inputImage == null) return null;

      // Detectar rostros
      final faces = await _faceDetector.processImage(inputImage);
      
      if (faces.isEmpty) {
        return null;
      }

      // Usar el primer rostro detectado
      final face = faces.first;

      // Detectar parpadeo
      final parpadeando = _detectarParpadeo(face);

      // Obtener posición de los ojos
      final posicionOjo = _obtenerPosicionOjo(face, image, screenSize);
      
      if (posicionOjo == null) return null;

      // Aplicar calibración
      final posicionCalibrada = _calibracion.completada
          ? _calibracion.calcularOffset(posicionOjo)
          : posicionOjo;

      // Aplicar suavizado
      final posicionSuavizada = _aplicarSuavizado(posicionCalibrada);

      // Crear modelo de ojo
      final modeloOjo = ModeloOjo(
        posicion: posicionSuavizada,
        confianza: face.trackingId != null ? 0.9 : 0.7,
        parpadeando: parpadeando,
        boundingBox: face.boundingBox,
      );

      _ultimaPosicion = modeloOjo;
      notifyListeners();

      return modeloOjo;

    } catch (e) {
      debugPrint('Error procesando imagen: $e');
      return null;
    }
  }

  /// Obtiene la posición del ojo del rostro detectado
  Offset? _obtenerPosicionOjo(Face face, CameraImage image, Size screenSize) {
    final leftEye = face.landmarks[FaceLandmarkType.leftEye];
    final rightEye = face.landmarks[FaceLandmarkType.rightEye];

    if (leftEye == null || rightEye == null) return null;

    Offset posicion;
    
    if (_configuracion.usarAmbosOjos) {
      // Promedio de ambos ojos
      posicion = Offset(
        (leftEye.position.x + rightEye.position.x) / 2,
        (leftEye.position.y + rightEye.position.y) / 2,
      );
    } else {
      // Usar solo ojo derecho (o izquierdo según preferencia)
      posicion = Offset(rightEye.position.x.toDouble(), rightEye.position.y.toDouble());
    }

    // Mapear coordenadas de imagen a coordenadas de pantalla
    final x = (posicion.dx / image.width) * screenSize.width;
    final y = (posicion.dy / image.height) * screenSize.height;

    // Aplicar sensibilidad
    final centerX = screenSize.width / 2;
    final centerY = screenSize.height / 2;
    final offsetX = (x - centerX) * _configuracion.sensibilidad;
    final offsetY = (y - centerY) * _configuracion.sensibilidad;

    return Offset(centerX + offsetX, centerY + offsetY);
  }

  /// Detecta parpadeos
  bool _detectarParpadeo(Face face) {
    final leftEyeOpen = face.leftEyeOpenProbability ?? 1.0;
    final rightEyeOpen = face.rightEyeOpenProbability ?? 1.0;
    
    final promedio = (leftEyeOpen + rightEyeOpen) / 2;
    final parpadeando = promedio < 0.3; // Umbral de parpadeo

    // Detectar parpadeo completo
    if (parpadeando && !_estabaParpadeando) {
      _inicioParpadeo = DateTime.now();
    } else if (!parpadeando && _estabaParpadeando && _inicioParpadeo != null) {
      final duracion = DateTime.now().difference(_inicioParpadeo!).inMilliseconds;
      if (duracion > 50 && duracion < _configuracion.duracionParpadeo) {
        _controladorParpadeos.add(null);
      }
      _inicioParpadeo = null;
    }

    _estabaParpadeando = parpadeando;
    return parpadeando;
  }

  /// Aplica suavizado al movimiento
  Offset _aplicarSuavizado(Offset posicion) {
    _historiaPosiciones.add(posicion);
    
    if (_historiaPosiciones.length > _tamanoHistoria) {
      _historiaPosiciones.removeAt(0);
    }

    if (_historiaPosiciones.isEmpty) return posicion;

    // Promedio ponderado (más peso a posiciones recientes)
    double totalX = 0, totalY = 0, totalPeso = 0;
    
    for (int i = 0; i < _historiaPosiciones.length; i++) {
      final peso = (i + 1).toDouble(); // Peso creciente
      totalX += _historiaPosiciones[i].dx * peso;
      totalY += _historiaPosiciones[i].dy * peso;
      totalPeso += peso;
    }

    final suavizado = _configuracion.suavizado;
    final promedioX = totalX / totalPeso;
    final promedioY = totalY / totalPeso;

    // Interpolar entre posición actual y promedio
    return Offset(
      posicion.dx * (1 - suavizado) + promedioX * suavizado,
      posicion.dy * (1 - suavizado) + promedioY * suavizado,
    );
  }

  /// Agrega un punto de calibración
  void agregarPuntoCalibracion(Offset pantalla, Offset ojo) {
    _calibracion = _calibracion.agregarPunto(
      PuntoCalibracion(
        posicionPantalla: pantalla,
        posicionOjo: ojo,
      ),
    );
    notifyListeners();
  }

  /// Limpia la calibración
  void limpiarCalibracion() {
    _calibracion = _calibracion.limpiar();
    notifyListeners();
  }

  /// Convierte CameraImage a InputImage para ML Kit
  InputImage? _convertirAInputImage(CameraImage image) {
    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final imageSize = Size(image.width.toDouble(), image.height.toDouble());

      const imageRotation = InputImageRotation.rotation0deg;

      const inputImageFormat = InputImageFormat.yuv420;

      final planeData = image.planes.map((Plane plane) {
        return InputImageMetadata(
          bytesPerRow: plane.bytesPerRow,
          size: Size(plane.width?.toDouble() ?? 0, plane.height?.toDouble() ?? 0),
          rotation: imageRotation,
          format: inputImageFormat,
        );
      }).toList();

      final inputImageData = InputImageMetadata(
        size: imageSize,
        rotation: imageRotation,
        format: inputImageFormat,
        bytesPerRow: image.planes.first.bytesPerRow,
      );

      return InputImage.fromBytes(
        bytes: bytes,
        metadata: inputImageData,
      );
    } catch (e) {
      debugPrint('Error convirtiendo imagen: $e');
      return null;
    }
  }

  @override
  void dispose() {
    _faceDetector.close();
    _controladorParpadeos.close();
    super.dispose();
  }
}