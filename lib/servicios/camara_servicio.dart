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
      
      // Buscar cámara frontal
      final camaraFrontal = _cameras?.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras!.first,
      );

      if (camaraFrontal == null) {
        _error = 'No se encontró cámara frontal';
        notifyListeners();
        return false;
      }

      // Inicializar controlador con resolución media para mejor rendimiento
      _controller = CameraController(
        camaraFrontal,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await _controller!.initialize();
      
      // Configurar para baja latencia
      await _controller!.setFocusMode(FocusMode.auto);
      await _controller!.setExposureMode(ExposureMode.auto);

      _isInitialized = true;
      _error = null;
      notifyListeners();
      return true;

    } catch (e) {
      _error = 'Error al inicializar cámara: $e';
      _isInitialized = false;
      notifyListeners();
      return false;
    }
  }

  /// Detiene el procesamiento de imágenes
  Future<void> detenerStream() async {
    if (_controller != null && _controller!.value.isStreamingImages) {
      await _controller!.stopImageStream();
    }
    _isProcessing = false;
  }

  /// Libera los recursos de la cámara
  @override
  Future<void> dispose() async {
    await detenerStream();
    await _controller?.dispose();
    _controller = null;
    _isInitialized = false;
    super.dispose();
  }

  /// Cambia entre cámara frontal y trasera
  Future<void> cambiarCamara() async {
    if (_cameras == null || _cameras!.length < 2) return;

    final camaraActual = _controller?.description;
    final nuevaCamara = _cameras!.firstWhere(
      (camera) => camera.lensDirection != camaraActual?.lensDirection,
      orElse: () => _cameras!.first,
    );

    await _controller?.dispose();
    
    _controller = CameraController(
      nuevaCamara,
      ResolutionPreset.medium,
      enableAudio: false,
    );

    await _controller!.initialize();
    notifyListeners();
  }

  /// Marca que el procesamiento está en curso
  void setProcessing(bool value) {
    _isProcessing = value;
  }
}