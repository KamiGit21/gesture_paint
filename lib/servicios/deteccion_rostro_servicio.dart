import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Servicio especializado en la detección de rostros usando ML Kit
class DeteccionRostroServicio extends ChangeNotifier {
  final FaceDetector _faceDetector;
  Face? _rostroDetectado;
  bool _procesando = false;

  Face? get rostroDetectado => _rostroDetectado;
  bool get procesando => _procesando;

  DeteccionRostroServicio({
    FaceDetectorMode mode = FaceDetectorMode.accurate,
  }) : _faceDetector = FaceDetector(
          options: FaceDetectorOptions(
            enableContours: true,
            enableClassification: true,
            enableLandmarks: true,
            enableTracking: true,
            minFaceSize: 0.15,
            performanceMode: mode,
          ),
        );

  /// Detecta rostros en una imagen de la cámara
  Future<Face?> detectarRostro(CameraImage image) async {
    if (_procesando) return _rostroDetectado;

    _procesando = true;

    try {
      final inputImage = _convertirAInputImage(image);
      if (inputImage == null) {
        _procesando = false;
        return null;
      }

      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isNotEmpty) {
        _rostroDetectado = faces.first;
        notifyListeners();
        return _rostroDetectado;
      } else {
        _rostroDetectado = null;
        notifyListeners();
        return null;
      }
    } catch (e) {
      debugPrint('Error detectando rostro: $e');
      return null;
    } finally {
      _procesando = false;
    }
  }

  /// Obtiene la posición de un landmark específico
  Offset? obtenerPosicionLandmark(FaceLandmarkType tipo) {
    if (_rostroDetectado == null) return null;

    final landmark = _rostroDetectado!.landmarks[tipo];
    if (landmark == null) return null;

    return Offset(
      landmark.position.x.toDouble(),
      landmark.position.y.toDouble(),
    );
  }

  /// Obtiene el centro entre dos ojos
  Offset? obtenerCentroOjos() {
    final ojoIzq = obtenerPosicionLandmark(FaceLandmarkType.leftEye);
    final ojoDer = obtenerPosicionLandmark(FaceLandmarkType.rightEye);

    if (ojoIzq == null || ojoDer == null) return null;

    return Offset(
      (ojoIzq.dx + ojoDer.dx) / 2,
      (ojoIzq.dy + ojoDer.dy) / 2,
    );
  }

  /// Calcula la rotación de la cabeza
  Map<String, double>? obtenerRotacionCabeza() {
    if (_rostroDetectado == null) return null;

    return {
      'x': _rostroDetectado!.headEulerAngleX ?? 0.0, // Arriba/Abajo
      'y': _rostroDetectado!.headEulerAngleY ?? 0.0, // Izq/Der
      'z': _rostroDetectado!.headEulerAngleZ ?? 0.0, // Inclinación
    };
  }

  /// Obtiene la probabilidad de que los ojos estén abiertos
  Map<String, double>? obtenerEstadoOjos() {
    if (_rostroDetectado == null) return null;

    return {
      'izquierdo': _rostroDetectado!.leftEyeOpenProbability ?? 1.0,
      'derecho': _rostroDetectado!.rightEyeOpenProbability ?? 1.0,
    };
  }

  /// Obtiene la probabilidad de sonrisa
  double? obtenerProbabilidadSonrisa() {
    return _rostroDetectado?.smilingProbability;
  }

  /// Obtiene el bounding box del rostro
  Rect? obtenerBoundingBox() {
    return _rostroDetectado?.boundingBox;
  }

  /// Verifica si el rostro está mirando al frente
  bool estaMirandoAlFrente({double umbral = 15.0}) {
    final rotacion = obtenerRotacionCabeza();
    if (rotacion == null) return false;

    final estaFrontal = rotacion['y']!.abs() < umbral;
    final estaRecto = rotacion['x']!.abs() < umbral;

    return estaFrontal && estaRecto;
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
    super.dispose();
  }
}