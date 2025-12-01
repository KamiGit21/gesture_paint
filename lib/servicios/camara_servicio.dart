import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// Servicio para manejar la cámara frontal
class CamaraServicio extends ChangeNotifier {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  bool _isInitialized = false;
  bool _isProcessing = false;
  String? _error;

  CameraController? get controller => _controller;
  bool get isInitialized => _isInitialized;
  bool get isProcessing => _isProcessing;
  String? get error => _error;

  get controlador => null;

  /// Inicializa la cámara frontal
  Future<bool> inicializar() async {
    try {
      // Solicitar permisos
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        _error = 'Permiso de cámara denegado';
        notifyListeners();
        return false;
      }

      // Obtener cámaras disponibles
      _cameras = await availableCameras();
      
      if (_cameras == null || _cameras!.isEmpty) {
        _error = 'No se encontraron cámaras';
        notifyListeners();
        return false;
      }

      // Buscar cámara frontal
      CameraDescription? camaraFrontal;
      try {
        camaraFrontal = _cameras!.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.front,
        );
      } catch (e) {
        // Si no hay cámara frontal, usar la primera disponible
        camaraFrontal = _cameras!.first;
      }

      // Inicializar controlador con resolución media para mejor rendimiento
      _controller = CameraController(
        camaraFrontal,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await _controller!.initialize();
      
      // REMOVIDO: Los métodos setFocusMode y setExposureMode causan problemas
      // en algunas plataformas. La cámara usará configuración automática por defecto.

      _isInitialized = true;
      _error = null;
      notifyListeners();
      return true;

    } catch (e) {
      _error = 'Error al inicializar cámara: $e';
      _isInitialized = false;
      notifyListeners();
      debugPrint('Error detallado: $e');
      return false;
    }
  }

  /// Detiene el procesamiento de imágenes
  Future<void> detenerStream() async {
    try {
      if (_controller != null && 
          _controller!.value.isInitialized && 
          _controller!.value.isStreamingImages) {
        await _controller!.stopImageStream();
      }
    } catch (e) {
      debugPrint('Error al detener stream: $e');
    }
    _isProcessing = false;
  }

Future<void> detener() async {
  try {
    print('🛑 Deteniendo cámara...');
    await _controller?.dispose();
    _controller = null;
    _isInitialized = false;
    notifyListeners();
    print('✅ Cámara detenida');
  } catch (e) {
    print('⚠️ Error al detener cámara: $e');
  }
}
  /// Libera los recursos de la cámara
 @override
Future<void> dispose() async {
  await detener();
  super.dispose();
}

  /// Cambia entre cámara frontal y trasera
  Future<void> cambiarCamara() async {
    if (_cameras == null || _cameras!.length < 2) return;

    try {
      final camaraActual = _controller?.description;
      final nuevaCamara = _cameras!.firstWhere(
        (camera) => camera.lensDirection != camaraActual?.lensDirection,
        orElse: () => _cameras!.first,
      );

      await detenerStream();
      await _controller?.dispose();
      
      _controller = CameraController(
        nuevaCamara,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await _controller!.initialize();
      
      _isInitialized = true;
      notifyListeners();
    } catch (e) {
      _error = 'Error al cambiar cámara: $e';
      debugPrint('Error al cambiar cámara: $e');
    }
  }

  /// Marca que el procesamiento está en curso
  void setProcessing(bool value) {
    _isProcessing = value;
  }
}