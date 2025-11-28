import 'package:flutter/material.dart';

/// Modelo para representar la información del ojo detectado
class ModeloOjo {
  final Offset posicion; // Posición de la pupila en la pantalla
  final double confianza; // Nivel de confianza de la detección (0.0 - 1.0)
  final bool parpadeando; // Estado del parpadeo
  final Rect boundingBox; // Área del ojo detectado
  final DateTime timestamp; // Momento de la detección

  ModeloOjo({
    required this.posicion,
    required this.confianza,
    required this.parpadeando,
    required this.boundingBox,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  /// Crea una copia con valores modificados
  ModeloOjo copyWith({
    Offset? posicion,
    double? confianza,
    bool? parpadeando,
    Rect? boundingBox,
    DateTime? timestamp,
  }) {
    return ModeloOjo(
      posicion: posicion ?? this.posicion,
      confianza: confianza ?? this.confianza,
      parpadeando: parpadeando ?? this.parpadeando,
      boundingBox: boundingBox ?? this.boundingBox,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  @override
  String toString() {
    return 'ModeloOjo(posicion: $posicion, confianza: $confianza, parpadeando: $parpadeando)';
  }
}

/// Estado del seguimiento ocular
enum EstadoSeguimiento {
  inactivo,
  inicializando,
  calibrando,
  activo,
  error,
}

/// Configuración del seguimiento ocular
class ConfiguracionOcular {
  final double sensibilidad; // 0.0 - 1.0
  final double suavizado; // Suavizado del movimiento (0.0 - 1.0)
  final int duracionParpadeo; // Milisegundos para detectar parpadeo
  final double umbralConfianza; // Confianza mínima para considerar válida la detección
  final bool usarAmbosOjos; // true: promedio de ambos ojos, false: solo ojo dominante

  ConfiguracionOcular({
    this.sensibilidad = 0.7,
    this.suavizado = 0.3,
    this.duracionParpadeo = 200,
    this.umbralConfianza = 0.6,
    this.usarAmbosOjos = true,
  });

  ConfiguracionOcular copyWith({
    double? sensibilidad,
    double? suavizado,
    int? duracionParpadeo,
    double? umbralConfianza,
    bool? usarAmbosOjos,
  }) {
    return ConfiguracionOcular(
      sensibilidad: sensibilidad ?? this.sensibilidad,
      suavizado: suavizado ?? this.suavizado,
      duracionParpadeo: duracionParpadeo ?? this.duracionParpadeo,
      umbralConfianza: umbralConfianza ?? this.umbralConfianza,
      usarAmbosOjos: usarAmbosOjos ?? this.usarAmbosOjos,
    );
  }
}