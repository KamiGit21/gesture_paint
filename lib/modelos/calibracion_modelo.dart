import 'package:flutter/material.dart';

/// Modelo para los datos de calibración del seguimiento ocular
class CalibracionModelo {
  final List<PuntoCalibracion> puntos;
  final DateTime fechaCreacion;
  final bool completada;

  CalibracionModelo({
    List<PuntoCalibracion>? puntos,
    DateTime? fechaCreacion,
    this.completada = false,
  })  : puntos = puntos ?? [],
        fechaCreacion = fechaCreacion ?? DateTime.now();

  /// Agrega un punto de calibración
  CalibracionModelo agregarPunto(PuntoCalibracion punto) {
    return CalibracionModelo(
      puntos: [...puntos, punto],
      fechaCreacion: fechaCreacion,
      completada: puntos.length + 1 >= 9, // 9 puntos mínimos para calibración
    );
  }

  /// Calcula el offset de mapeo entre coordenadas del ojo y la pantalla
  Offset calcularOffset(Offset posicionOjo) {
    if (puntos.isEmpty) return Offset.zero;

    // Encontrar los 4 puntos más cercanos para interpolación
    final puntosOrdenados = List<PuntoCalibracion>.from(puntos)
      ..sort((a, b) {
        final distA = (a.posicionOjo - posicionOjo).distance;
        final distB = (b.posicionOjo - posicionOjo).distance;
        return distA.compareTo(distB);
      });

    if (puntosOrdenados.isEmpty) return Offset.zero;

    // Interpolación simple usando los 4 puntos más cercanos
    final int numPuntos = puntosOrdenados.length < 4 ? puntosOrdenados.length : 4;
    double totalX = 0, totalY = 0;
    double totalPeso = 0;

    for (int i = 0; i < numPuntos; i++) {
      final punto = puntosOrdenados[i];
      final distancia = (punto.posicionOjo - posicionOjo).distance;
      final peso = distancia == 0 ? 1.0 : 1.0 / (distancia + 0.1);

      totalX += punto.posicionPantalla.dx * peso;
      totalY += punto.posicionPantalla.dy * peso;
      totalPeso += peso;
    }

    return Offset(totalX / totalPeso, totalY / totalPeso);
  }

  /// Limpia todos los puntos de calibración
  CalibracionModelo limpiar() {
    return CalibracionModelo(
      puntos: [],
      fechaCreacion: DateTime.now(),
      completada: false,
    );
  }
}

/// Punto individual de calibración
class PuntoCalibracion {
  final Offset posicionPantalla; // Donde debía mirar el usuario
  final Offset posicionOjo; // Donde detectó el sistema que miraba
  final DateTime timestamp;

  PuntoCalibracion({
    required this.posicionPantalla,
    required this.posicionOjo,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  @override
  String toString() {
    return 'PuntoCalibracion(pantalla: $posicionPantalla, ojo: $posicionOjo)';
  }
}