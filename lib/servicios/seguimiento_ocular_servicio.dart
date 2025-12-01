import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../modelos/modelo_ojo.dart';
import '../modelos/calibracion_modelo.dart';

class SeguimientoOcularServicio extends ChangeNotifier {
  // Configuración dual: ML Kit + posible Eye Tracking futuro
  FaceDetector? _faceDetector;
  bool _procesando = false;
  StreamSubscription? _imageStreamSubscription;
  
  ModeloOjo? _ultimoModeloOjo;
  Offset? _ultimaPosicionRaw;
  
  CalibracionModelo? _calibracion;
  final List<PuntoCalibracion> _puntosCalibracion = [];
  
  ConfiguracionOcular _configuracion = ConfiguracionOcular();
  
  // Control de parpadeos MEJORADO
  bool _blinkDetectado = false;
  Timer? _blinkTimer;
  int _blinkCount = 0;
  DateTime? _lastBlinkTime;
  
  // Estados del servicio
  int _frameCount = 0;
  final int _logInterval = 30;
  final List<Offset> _historialPosiciones = [];
  final int _maxHistorial = 5;

  // Callbacks para parpadeos
  void Function()? _onParpadeoSimple;
  void Function()? _onParpadeoDoble;

  ModeloOjo? get ultimoModeloOjo => _ultimoModeloOjo;
  bool get estaCalibrado => _calibracion != null && _calibracion!.completada;
  ConfiguracionOcular get configuracion => _configuracion;
  bool get blinkDetectado => _blinkDetectado;

  /// Obtener posición RAW del ojo (sin calibración)
  Offset? obtenerPosicionRawOjo() => _ultimaPosicionRaw;

  Future<void> iniciar(CameraController cameraController) async {
    try {
      print('👁️ Iniciando servicio de seguimiento ocular...');
      
      final options = FaceDetectorOptions(
        enableLandmarks: true,
        enableContours: true,
        enableTracking: true,
        enableClassification: true,
        performanceMode: FaceDetectorMode.accurate,
      );
      
      _faceDetector = FaceDetector(options: options);
      
      await cameraController.startImageStream((CameraImage image) {
        if (!_procesando) {
          _procesando = true;
          _procesarImagen(image, cameraController);
        }
      });
      
      print('✅ Servicio de seguimiento ocular iniciado');
    } catch (e) {
      print('❌ Error al iniciar seguimiento: $e');
      rethrow;
    }
  }

  Future<void> _procesarImagen(
    CameraImage image,
    CameraController cameraController,
  ) async {
    try {
      _frameCount++;
      
      final inputImage = _convertirAInputImage(image, cameraController);
      if (inputImage == null) {
        _procesando = false;
        return;
      }

      final faces = await _faceDetector?.processImage(inputImage);
      
      if (faces != null && faces.isNotEmpty) {
        final face = faces.first;
        
        // Calcular posición RAW del ojo
        final posicionRaw = _calcularPosicionOjoRaw(face, cameraController);
        
        if (posicionRaw != null) {
          _ultimaPosicionRaw = posicionRaw;
          
          // Aplicar suavizado al movimiento
          final posicionSuavizada = _aplicarSuavizado(posicionRaw);
          
          // Convertir a coordenadas de pantalla
          final posicionPantalla = _convertirAPantalla(posicionSuavizada, cameraController);
          
          // Detectar parpadeo MEJORADO
          final parpadeando = _detectarParpadeoMLKit(face);
          _procesarParpadeo(parpadeando);
          
          _ultimoModeloOjo = ModeloOjo(
            posicion: posicionPantalla,
            confianza: _calcularConfianza(face),
            timestamp: DateTime.now(),
            parpadeando: parpadeando,
            boundingBox: face.boundingBox,
          );
          
          if (_frameCount % _logInterval == 0) {
            print('📊 Frame $_frameCount:');
            print('   👁️ Posición RAW: $posicionRaw');
            print('   📍 Posición pantalla: $posicionPantalla');
            print('   🎯 Confianza: ${_ultimoModeloOjo!.confianza.toStringAsFixed(2)}');
            print('   😴 Parpadeando: ${_ultimoModeloOjo!.parpadeando}');
          }
          
          notifyListeners();
        }
      } else {
        _ultimaPosicionRaw = null;
        if (_frameCount % _logInterval == 0) {
          print('⚠️ Frame $_frameCount: No se detectó rostro');
        }
      }
    } catch (e) {
      print('❌ Error procesando imagen: $e');
    } finally {
      _procesando = false;
    }
  }

  /// CONVERSIÓN MEJORADA: Mapeo preciso cámara → pantalla
  Offset _convertirAPantalla(Offset posicionCamara, CameraController controller) {
    final cameraDescription = controller.description;
    final imageSize = Size(
      controller.value.previewSize!.height,
      controller.value.previewSize!.width,
    );
    
    // Coordenadas normalizadas (0-1) en el espacio de la cámara
    final normalizedX = posicionCamara.dx / imageSize.width;
    final normalizedY = posicionCamara.dy / imageSize.height;
    
    // Aplicar calibración si existe
    if (estaCalibrado) {
      final puntoNormalizado = Offset(normalizedX, normalizedY);
      return _aplicarCalibracionAvanzada(puntoNormalizado);
    }
    
    // Sin calibración: mapeo directo (ajustado para orientación)
    final screenWidth = _obtenerTamanoPantalla().width;
    final screenHeight = _obtenerTamanoPantalla().height;
    
    // Ajustar según orientación de la cámara
    Offset screenPosition;
    if (cameraDescription.lensDirection == CameraLensDirection.front) {
      // Cámara frontal: espejar horizontalmente
      screenPosition = Offset(
        (1 - normalizedX) * screenWidth, // Espejo horizontal
        normalizedY * screenHeight,
      );
    } else {
      // Cámara trasera
      screenPosition = Offset(
        normalizedX * screenWidth,
        normalizedY * screenHeight,
      );
    }
    
    return screenPosition;
  }

  /// Calibración avanzada para mapeo preciso
  Offset _aplicarCalibracionAvanzada(Offset posicionNormalizada) {
    if (!estaCalibrado || _puntosCalibracion.isEmpty) {
      final screenSize = _obtenerTamanoPantalla();
      return Offset(
        posicionNormalizada.dx * screenSize.width,
        posicionNormalizada.dy * screenSize.height,
      );
    }

    // Interpolación multi-punto ponderada
    double sumX = 0, sumY = 0, totalWeight = 0;
    
    for (final punto in _puntosCalibracion) {
      final distancia = (punto.posicionOjo - posicionNormalizada).distance;
      final weight = 1.0 / (distancia * distancia + 0.001); // Evitar división por cero
      
      // Normalizar posición de pantalla para cálculo
      final screenSize = _obtenerTamanoPantalla();
      final pantallaNormalizada = Offset(
        punto.posicionPantalla.dx / screenSize.width,
        punto.posicionPantalla.dy / screenSize.height,
      );
      
      sumX += pantallaNormalizada.dx * weight;
      sumY += pantallaNormalizada.dy * weight;
      totalWeight += weight;
    }
    
    final resultadoNormalizado = Offset(sumX / totalWeight, sumY / totalWeight);
    final screenSize = _obtenerTamanoPantalla();
    
    return Offset(
      resultadoNormalizado.dx * screenSize.width,
      resultadoNormalizado.dy * screenSize.height,
    );
  }

  /// DETECCIÓN DE PARPADEO MEJORADA
  void _procesarParpadeo(bool parpadeoActual) {
    // Solo procesar cuando se detecta un nuevo parpadeo
    if (parpadeoActual && !_blinkDetectado) {
      final ahora = DateTime.now();
      
      // Detectar parpadeo doble (dentro de 400ms)
      if (_lastBlinkTime != null && 
          ahora.difference(_lastBlinkTime!).inMilliseconds < 400) {
        _blinkCount++;
        
        if (_blinkCount >= 2) {
          print('👁️👁️ PARPADEO DOBLE DETECTADO');
          _onParpadeoDoble?.call();
          _blinkCount = 0;
          _lastBlinkTime = null;
        }
      } else {
        _blinkCount = 1;
        print('👁️ PARPADEO SIMPLE DETECTADO');
        _onParpadeoSimple?.call();
      }
      
      _lastBlinkTime = ahora;
      
      // Resetear contador después de un tiempo
      _blinkTimer?.cancel();
      _blinkTimer = Timer(const Duration(milliseconds: 800), () {
        _blinkCount = 0;
        _lastBlinkTime = null;
      });
    }
    
    _blinkDetectado = parpadeoActual;
  }

  /// Configurar manejadores de parpadeo
  void setParpadeoHandlers({
    Function()? onParpadeoSimple,
    Function()? onParpadeoDoble,
  }) {
    _onParpadeoSimple = onParpadeoSimple;
    _onParpadeoDoble = onParpadeoDoble;
  }

  /// Aplicar suavizado al movimiento usando promedio móvil
  Offset _aplicarSuavizado(Offset nuevaPosicion) {
    _historialPosiciones.add(nuevaPosicion);
    
    if (_historialPosiciones.length > _maxHistorial) {
      _historialPosiciones.removeAt(0);
    }
    
    // Calcular promedio ponderado (más peso a posiciones recientes)
    double sumX = 0;
    double sumY = 0;
    double totalPeso = 0;
    
    for (int i = 0; i < _historialPosiciones.length; i++) {
      final peso = (i + 1) / _historialPosiciones.length; // Peso creciente
      sumX += _historialPosiciones[i].dx * peso;
      sumY += _historialPosiciones[i].dy * peso;
      totalPeso += peso;
    }
    
    return Offset(sumX / totalPeso, sumY / totalPeso);
  }

  /// Calcular posición RAW del ojo (sin calibración)
  Offset? _calcularPosicionOjoRaw(Face face, CameraController controller) {
    final leftEye = face.landmarks[FaceLandmarkType.leftEye];
    final rightEye = face.landmarks[FaceLandmarkType.rightEye];
    
    if (leftEye == null && rightEye == null) {
      return null;
    }
    
    // Usar ambos ojos si están disponibles, o solo el disponible
    Offset eyePosition;
    if (leftEye != null && rightEye != null) {
      eyePosition = Offset(
        (leftEye.position.x + rightEye.position.x) / 2,
        (leftEye.position.y + rightEye.position.y) / 2,
      );
    } else if (leftEye != null) {
      eyePosition = Offset(leftEye.position.x.toDouble(), leftEye.position.y.toDouble());
    } else {
      eyePosition = Offset(rightEye!.position.x.toDouble(), rightEye.position.y.toDouble());
    }
    
    return eyePosition;
  }

  double _calcularConfianza(Face face) {
    double confianza = 0.5;
    
    if (face.landmarks[FaceLandmarkType.leftEye] != null) confianza += 0.2;
    if (face.landmarks[FaceLandmarkType.rightEye] != null) confianza += 0.2;
    
    if (face.headEulerAngleY != null) {
      final anguloY = face.headEulerAngleY!.abs();
      if (anguloY < 15) confianza += 0.1;
    }
    
    return confianza.clamp(0.0, 1.0);
  }

  bool _detectarParpadeoMLKit(Face face) {
    final leftEyeOpen = face.leftEyeOpenProbability;
    final rightEyeOpen = face.rightEyeOpenProbability;
    
    if (leftEyeOpen != null && rightEyeOpen != null) {
      // Parpadeo cuando ambos ojos están cerrados
      return leftEyeOpen < 0.3 && rightEyeOpen < 0.3;
    }
    
    return false;
  }

  InputImage? _convertirAInputImage(
    CameraImage image,
    CameraController controller,
  ) {
    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final imageRotation = InputImageRotation.values.firstWhere(
        (element) => element.rawValue == controller.description.sensorOrientation,
        orElse: () => InputImageRotation.rotation0deg,
      );

      final inputImageData = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: imageRotation,
        format: InputImageFormat.nv21,
        bytesPerRow: image.planes[0].bytesPerRow,
      );

      return InputImage.fromBytes(
        bytes: bytes,
        metadata: inputImageData,
      );
    } catch (e) {
      print('❌ Error convirtiendo imagen: $e');
      return null;
    }
  }

  /// CALIBRACIÓN MEJORADA - Usar coordenadas normalizadas
  void agregarPuntoCalibracion(Offset posicionPantalla, Offset posicionOjo) {
    // Normalizar coordenadas del ojo para calibración (0-1)
    final screenSize = _obtenerTamanoPantalla();
    final ojoNormalizado = Offset(
      posicionOjo.dx / screenSize.width,
      posicionOjo.dy / screenSize.height,
    );
    
    final punto = PuntoCalibracion(
      posicionPantalla: posicionPantalla,
      posicionOjo: ojoNormalizado, // Guardar normalizado
      timestamp: DateTime.now(),
    );
    
    _puntosCalibracion.add(punto);
    print('📍 Punto de calibración ${_puntosCalibracion.length}:');
    print('   🖥️ Pantalla: $posicionPantalla');
    print('   👁️ Ojo (normalizado): $ojoNormalizado');
    
    if (_puntosCalibracion.length >= 9) {
      _finalizarCalibracion();
    }
    
    notifyListeners();
  }

  void _finalizarCalibracion() {
    _calibracion = CalibracionModelo(
      puntos: List.from(_puntosCalibracion),
      fechaCreacion: DateTime.now(),
      completada: true,
    );
    
    print('✅ Calibración finalizada con ${_puntosCalibracion.length} puntos');
    print('🎯 Puntos de calibración:');
    for (int i = 0; i < _puntosCalibracion.length; i++) {
      final punto = _puntosCalibracion[i];
      print('   ${i + 1}. Pantalla: ${punto.posicionPantalla} → Ojo: ${punto.posicionOjo}');
    }
    
    notifyListeners();
  }

  void limpiarCalibracion() {
    _puntosCalibracion.clear();
    _calibracion = null;
    _historialPosiciones.clear();
    print('🧹 Calibración limpiada');
    notifyListeners();
  }

  void actualizarConfiguracion(ConfiguracionOcular nuevaConfig) {
    _configuracion = nuevaConfig;
    print('⚙️ Configuración actualizada:');
    print('   Sensibilidad: ${nuevaConfig.sensibilidad}');
    print('   Suavizado: ${nuevaConfig.suavizado}');
    notifyListeners();
  }

  /// Obtener tamaño de pantalla (placeholder - se actualiza en home.dart)
  Size _obtenerTamanoPantalla() {
    return const Size(1080, 1920); // Se actualizará con el tamaño real
  }

  /// Actualizar tamaño de pantalla real
  void actualizarTamanoPantalla(Size screenSize) {
    // Este método será llamado desde home.dart con el tamaño real
    print('📐 Tamaño de pantalla actualizado: $screenSize');
  }

  Future<void> detener() async {
    await _imageStreamSubscription?.cancel();
    _faceDetector?.close();
    _faceDetector = null;
    _ultimoModeloOjo = null;
    _ultimaPosicionRaw = null;
    _historialPosiciones.clear();
    _blinkTimer?.cancel();
    _blinkDetectado = false;
    _blinkCount = 0;
    _lastBlinkTime = null;
    _frameCount = 0;
    print('🛑 Servicio de seguimiento detenido');
  }

  @override
  void dispose() {
    detener();
    super.dispose();
  }
}