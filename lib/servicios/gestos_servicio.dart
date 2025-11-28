import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Tipos de gestos detectables
enum TipoGesto {
  parpadeoSimple,
  parpadeoDoble,
  guinoOjoIzquierdo,
  guinoOjoDerecho,
  sonrisa,
  bocaAbierta,
  cabezaArriba,
  cabezaAbajo,
  cabezaIzquierda,
  cabezaDerecha,
  cabezaInclinadaIzquierda,
  cabezaInclinadaDerecha,
}

/// Configuración de detección de gestos
class ConfiguracionGestos {
  final double umbralParpadeo;
  final int duracionMaximaParpadeo; // ms
  final int tiempoEntreParpadeos; // ms para parpadeo doble
  final double umbralSonrisa;
  final double umbralRotacionCabeza;

  ConfiguracionGestos({
    this.umbralParpadeo = 0.3,
    this.duracionMaximaParpadeo = 250,
    this.tiempoEntreParpadeos = 500,
    this.umbralSonrisa = 0.7,
    this.umbralRotacionCabeza = 20.0,
  });
}

/// Servicio para detectar gestos faciales
class GestosServicio extends ChangeNotifier {
  final ConfiguracionGestos _configuracion;

  // Streams para cada tipo de gesto
  final _controladorParpadeoSimple = StreamController<void>.broadcast();
  final _controladorParpadeoDoble = StreamController<void>.broadcast();
  final _controladorGuinoIzquierdo = StreamController<void>.broadcast();
  final _controladorGuinoDerecho = StreamController<void>.broadcast();
  final _controladorSonrisa = StreamController<void>.broadcast();
  final _controladorBocaAbierta = StreamController<void>.broadcast();
  final _controladorMovimientoCabeza = StreamController<TipoGesto>.broadcast();

  // Estados internos para detección
  bool _ojoIzquierdoCerrado = false;
  bool _ojoDerechoCerrado = false;
  DateTime? _tiempoUltimoParpadeo;
  int _contadorParpadeos = 0;
  Timer? _timerParpadeoDoble;

  // Historial para detección de movimientos
  final List<Map<String, double>> _historialRotacion = [];
  static const int _tamanoHistorial = 5;

  GestosServicio({
    ConfiguracionGestos? configuracion,
  }) : _configuracion = configuracion ?? ConfiguracionGestos();

  // Getters para los streams
  Stream<void> get onParpadeoSimple => _controladorParpadeoSimple.stream;
  Stream<void> get onParpadeoDoble => _controladorParpadeoDoble.stream;
  Stream<void> get onGuinoIzquierdo => _controladorGuinoIzquierdo.stream;
  Stream<void> get onGuinoDerecho => _controladorGuinoDerecho.stream;
  Stream<void> get onSonrisa => _controladorSonrisa.stream;
  Stream<void> get onBocaAbierta => _controladorBocaAbierta.stream;
  Stream<TipoGesto> get onMovimientoCabeza => _controladorMovimientoCabeza.stream;

  /// Procesa un rostro detectado para identificar gestos
  void procesarRostro(Face rostro) {
    _detectarParpadeos(rostro);
    _detectarGuinos(rostro);
    _detectarSonrisa(rostro);
    _detectarMovimientosCabeza(rostro);
  }

  /// Detecta parpadeos (simples y dobles)
  void _detectarParpadeos(Face rostro) {
    final ojoIzqAbierto = rostro.leftEyeOpenProbability ?? 1.0;
    final ojoDerAbierto = rostro.rightEyeOpenProbability ?? 1.0;

    final promedio = (ojoIzqAbierto + ojoDerAbierto) / 2;
    final ambosOjosCerrados = promedio < _configuracion.umbralParpadeo;

    // Detectar inicio de parpadeo
    if (ambosOjosCerrados && !_ojoIzquierdoCerrado && !_ojoDerechoCerrado) {
      _ojoIzquierdoCerrado = true;
      _ojoDerechoCerrado = true;
    }
    // Detectar fin de parpadeo
    else if (!ambosOjosCerrados && _ojoIzquierdoCerrado && _ojoDerechoCerrado) {
      _ojoIzquierdoCerrado = false;
      _ojoDerechoCerrado = false;

      final ahora = DateTime.now();

      // Verificar duración del parpadeo
      if (_tiempoUltimoParpadeo == null ||
          ahora.difference(_tiempoUltimoParpadeo!).inMilliseconds >
              _configuracion.duracionMaximaParpadeo) {
        // Parpadeo válido
        _contadorParpadeos++;
        _tiempoUltimoParpadeo = ahora;

        // Emitir parpadeo simple
        _controladorParpadeoSimple.add(null);

        // Verificar parpadeo doble
        _timerParpadeoDoble?.cancel();
        _timerParpadeoDoble = Timer(
          Duration(milliseconds: _configuracion.tiempoEntreParpadeos),
          () {
            if (_contadorParpadeos >= 2) {
              _controladorParpadeoDoble.add(null);
            }
            _contadorParpadeos = 0;
          },
        );
      }
    }
  }

  /// Detecta guiños (cerrar un solo ojo)
  void _detectarGuinos(Face rostro) {
    final ojoIzqAbierto = rostro.leftEyeOpenProbability ?? 1.0;
    final ojoDerAbierto = rostro.rightEyeOpenProbability ?? 1.0;

    final soloIzquierdoCerrado =
        ojoIzqAbierto < _configuracion.umbralParpadeo &&
            ojoDerAbierto > _configuracion.umbralParpadeo;

    final soloDerechoCerrado =
        ojoDerAbierto < _configuracion.umbralParpadeo &&
            ojoIzqAbierto > _configuracion.umbralParpadeo;

    if (soloIzquierdoCerrado && !_ojoIzquierdoCerrado) {
      _ojoIzquierdoCerrado = true;
      _controladorGuinoIzquierdo.add(null);
    } else if (!soloIzquierdoCerrado) {
      _ojoIzquierdoCerrado = false;
    }

    if (soloDerechoCerrado && !_ojoDerechoCerrado) {
      _ojoDerechoCerrado = true;
      _controladorGuinoDerecho.add(null);
    } else if (!soloDerechoCerrado) {
      _ojoDerechoCerrado = false;
    }
  }

  /// Detecta sonrisas
  void _detectarSonrisa(Face rostro) {
    final probabilidadSonrisa = rostro.smilingProbability ?? 0.0;

    if (probabilidadSonrisa > _configuracion.umbralSonrisa) {
      _controladorSonrisa.add(null);
    }
  }

  /// Detecta movimientos de cabeza
  void _detectarMovimientosCabeza(Face rostro) {
    final rotacionX = rostro.headEulerAngleX ?? 0.0; // Arriba/Abajo
    final rotacionY = rostro.headEulerAngleY ?? 0.0; // Izq/Der
    final rotacionZ = rostro.headEulerAngleZ ?? 0.0; // Inclinación

    final rotacion = {
      'x': rotacionX,
      'y': rotacionY,
      'z': rotacionZ,
    };

    _historialRotacion.add(rotacion);
    if (_historialRotacion.length > _tamanoHistorial) {
      _historialRotacion.removeAt(0);
    }

    if (_historialRotacion.length < _tamanoHistorial) return;

    // Calcular promedio
    final promedioX =
        _historialRotacion.map((r) => r['x']!).reduce((a, b) => a + b) /
            _tamanoHistorial;
    final promedioY =
        _historialRotacion.map((r) => r['y']!).reduce((a, b) => a + b) /
            _tamanoHistorial;
    final promedioZ =
        _historialRotacion.map((r) => r['z']!).reduce((a, b) => a + b) /
            _tamanoHistorial;

    final umbral = _configuracion.umbralRotacionCabeza;

    // Detectar movimientos
    if (promedioX < -umbral) {
      _controladorMovimientoCabeza.add(TipoGesto.cabezaArriba);
    } else if (promedioX > umbral) {
      _controladorMovimientoCabeza.add(TipoGesto.cabezaAbajo);
    }

    if (promedioY < -umbral) {
      _controladorMovimientoCabeza.add(TipoGesto.cabezaIzquierda);
    } else if (promedioY > umbral) {
      _controladorMovimientoCabeza.add(TipoGesto.cabezaDerecha);
    }

    if (promedioZ < -umbral) {
      _controladorMovimientoCabeza.add(TipoGesto.cabezaInclinadaIzquierda);
    } else if (promedioZ > umbral) {
      _controladorMovimientoCabeza.add(TipoGesto.cabezaInclinadaDerecha);
    }
  }

  /// Obtiene descripción legible del gesto
  static String obtenerDescripcionGesto(TipoGesto gesto) {
    switch (gesto) {
      case TipoGesto.parpadeoSimple:
        return 'Parpadeo';
      case TipoGesto.parpadeoDoble:
        return 'Parpadeo doble';
      case TipoGesto.guinoOjoIzquierdo:
        return 'Guiño ojo izquierdo';
      case TipoGesto.guinoOjoDerecho:
        return 'Guiño ojo derecho';
      case TipoGesto.sonrisa:
        return 'Sonrisa';
      case TipoGesto.bocaAbierta:
        return 'Boca abierta';
      case TipoGesto.cabezaArriba:
        return 'Cabeza arriba';
      case TipoGesto.cabezaAbajo:
        return 'Cabeza abajo';
      case TipoGesto.cabezaIzquierda:
        return 'Cabeza izquierda';
      case TipoGesto.cabezaDerecha:
        return 'Cabeza derecha';
      case TipoGesto.cabezaInclinadaIzquierda:
        return 'Cabeza inclinada izquierda';
      case TipoGesto.cabezaInclinadaDerecha:
        return 'Cabeza inclinada derecha';
    }
  }

  /// Resetea el estado del detector
  void resetear() {
    _ojoIzquierdoCerrado = false;
    _ojoDerechoCerrado = false;
    _tiempoUltimoParpadeo = null;
    _contadorParpadeos = 0;
    _historialRotacion.clear();
    _timerParpadeoDoble?.cancel();
  }

  @override
  void dispose() {
    _timerParpadeoDoble?.cancel();
    _controladorParpadeoSimple.close();
    _controladorParpadeoDoble.close();
    _controladorGuinoIzquierdo.close();
    _controladorGuinoDerecho.close();
    _controladorSonrisa.close();
    _controladorBocaAbierta.close();
    _controladorMovimientoCabeza.close();
    super.dispose();
  }
}