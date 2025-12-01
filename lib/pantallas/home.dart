import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math' as math;
import '../modelos/modelo_punto.dart';
import '../modelos/modelo_ojo.dart';
import '../servicios/camara_servicio.dart';
import '../servicios/seguimiento_ocular_servicio.dart';
import '../pantallas/calibracion_pantalla.dart';
import '../pantallas/configuracion_pantalla.dart';
import '../widgets/puntos.dart';
import '../widgets/dibujo.dart';
import '../widgets/herramientas.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  // Variables de dibujo
  double x = 0, y = 0;
  List<ModeloPunto> vPunto = [];
  Color colorActual = Colors.blue;
  double grosorActual = 10.0;
  bool isBorrando = false;
  bool mostrarRegla = false;
  Offset inicioRegla = Offset.zero;
  Offset finRegla = Offset.zero;
  bool usandoRegla = false;

  // Variables de seguimiento ocular
  late CamaraServicio _camaraServicio;
  late SeguimientoOcularServicio _seguimientoServicio;
  bool _usandoOjos = false;
  bool _calibrado = false;
  ModeloOjo? _ultimoModeloOjo;
  bool _dibujandoConOjos = false;

  @override
  void initState() {
    super.initState();
    _camaraServicio = CamaraServicio();
    _seguimientoServicio = SeguimientoOcularServicio();
    
    // Configurar manejadores de parpadeo PRIMERO
    _seguimientoServicio.setParpadeoHandlers(
      onParpadeoSimple: _onParpadeoSimple,
      onParpadeoDoble: _onParpadeoDoble,
    );
    
    // Luego el listener normal
    _seguimientoServicio.addListener(_onModeloOjoActualizado);
  }

  /// MANEJADOR DE PARPADEO SIMPLE - Pausar/reanudar dibujo
  void _onParpadeoSimple() {
    print('👁️ Parpadeo simple detectado - Alternar dibujo');
    if (!_usandoOjos || !_calibrado) return;
    
    setState(() {
      _dibujandoConOjos = !_dibujandoConOjos;
    });
    
    _mostrarMensaje(_dibujandoConOjos ? '🎨 Dibujando con ojos' : '⏸️ Dibujo pausado');
  }

  /// MANEJADOR DE PARPADEO DOBLE - Cambiar herramienta
  void _onParpadeoDoble() {
    print('👁️👁️ Parpadeo doble detectado - Cambiar herramienta');
    if (!_usandoOjos) return;
    
    setState(() {
      // Ciclo de herramientas: Pincel → Borrador → Regla → Pincel
      if (isBorrando) {
        // Cambiar de borrador a regla
        isBorrando = false;
        mostrarRegla = true;
        _mostrarMensaje('📏 Modo regla activado');
      } else if (mostrarRegla) {
        // Cambiar de regla a pincel
        mostrarRegla = false;
        _mostrarMensaje('🖌️ Modo pincel activado');
      } else {
        // Cambiar de pincel a borrador
        isBorrando = true;
        _mostrarMensaje('🧽 Modo borrador activado');
      }
    });
  }

  void _onModeloOjoActualizado() {
    if (!mounted) return;
    
    final modelo = _seguimientoServicio.ultimoModeloOjo;
    if (modelo != null && _calibrado && _usandoOjos) {
      setState(() {
        // Actualizar posición del cursor
        x = modelo.posicion.dx;
        y = modelo.posicion.dy;
        
        // Solo dibujar si está activo el modo dibujo Y no está parpadeando
        if (_dibujandoConOjos && !modelo.parpadeando) {
          vPunto.add(ModeloPunto(
            x: x,
            y: y,
            color: colorActual,
            grosor: grosorActual,
          ));
        }
        
        _ultimoModeloOjo = modelo;
      });
    }
  }

  @override
  void dispose() {
    _seguimientoServicio.removeListener(_onModeloOjoActualizado);
    _camaraServicio.dispose();
    _seguimientoServicio.dispose();
    super.dispose();
  }

  Future<void> _toggleModoOjos() async {
    if (!_usandoOjos) {
      await _iniciarSeguimientoOcular();
    } else {
      await _detenerSeguimientoOcular();
    }
  }

  Future<void> _iniciarSeguimientoOcular() async {
    try {
      print('🎥 Iniciando seguimiento ocular...');
      
      await _camaraServicio.inicializar();
      
      if (_camaraServicio.controlador == null) {
        throw Exception('No se pudo inicializar la cámara');
      }

      // Actualizar tamaño de pantalla en el servicio
      final screenSize = MediaQuery.of(context).size;
      _seguimientoServicio.actualizarTamanoPantalla(screenSize);

      await _seguimientoServicio.iniciar(_camaraServicio.controlador!);
      
      setState(() {
        _usandoOjos = true;
        _dibujandoConOjos = false; // No dibujar automáticamente
      });

      print('✅ Seguimiento ocular iniciado');

      // Iniciar calibración si no está calibrado
      if (!_calibrado) {
        await _iniciarCalibracion();
      }

    } catch (e) {
      print('❌ Error al iniciar seguimiento ocular: $e');
      _mostrarError('Error al iniciar cámara: $e');
      await _detenerSeguimientoOcular();
    }
  }

  Future<void> _detenerSeguimientoOcular() async {
    await _seguimientoServicio.detener();
    await _camaraServicio.detener();
    
    setState(() {
      _usandoOjos = false;
      _dibujandoConOjos = false;
      _ultimoModeloOjo = null;
    });
    
    print('🛑 Seguimiento ocular detenido');
  }

  Future<void> _iniciarCalibracion() async {
    print('🎯 Iniciando calibración...');
    
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CalibracionPantalla(
          seguimientoServicio: _seguimientoServicio,
          onPuntoCalibracion: (pantalla, ojo) {
            print('📍 Punto calibración: Pantalla($pantalla) -> Ojo($ojo)');
            _seguimientoServicio.agregarPuntoCalibracion(pantalla, ojo);
          },
          onCompletado: () {
            print('✅ Calibración completada');
          },
        ),
      ),
    );

    if (result == true) {
      setState(() {
        _calibrado = true;
      });
      print('✅ Sistema calibrado correctamente');
      _mostrarMensaje('¡Calibración completada! Ahora puedes dibujar con tus ojos\n'
          '👁️ Parpadeo simple: Pausar/Reanudar\n'
          '👁️👁️ Parpadeo doble: Cambiar herramienta');
    } else {
      print('⚠️ Calibración cancelada');
      await _detenerSeguimientoOcular();
    }
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _mostrarMensaje(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _abrirConfiguracion() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ConfiguracionPantalla(
          configuracionActual: _seguimientoServicio.configuracion,
          onConfiguracionCambiada: (nuevaConfig) {
            _seguimientoServicio.actualizarConfiguracion(nuevaConfig);
          },
        ),
      ),
    );
  }

  void _recalibrar() async {
    setState(() {
      _calibrado = false;
      _dibujandoConOjos = false;
    });
    _seguimientoServicio.limpiarCalibracion();
    await _iniciarCalibracion();
  }

  // Métodos de dibujo manual (sin cambios)
  void _borrarPuntosCercanos(double x, double y) {
    vPunto.removeWhere((punto) {
      final distancia = _calcularDistancia(punto.x, punto.y, x, y);
      return distancia < grosorActual * 1.5;
    });
  }

  void _trazarLineaRecta() {
    if (inicioRegla == Offset.zero || finRegla == Offset.zero) return;

    final distancia = _calcularDistancia(
      inicioRegla.dx,
      inicioRegla.dy,
      finRegla.dx,
      finRegla.dy,
    );

    final pasos = distancia ~/ (grosorActual / 3);

    if (pasos > 0) {
      for (int i = 0; i <= pasos; i++) {
        final t = i / pasos;
        final puntoX = inicioRegla.dx + t * (finRegla.dx - inicioRegla.dx);
        final puntoY = inicioRegla.dy + t * (finRegla.dy - inicioRegla.dy);

        vPunto.add(ModeloPunto(
          x: puntoX,
          y: puntoY,
          color: colorActual,
          grosor: grosorActual,
        ));
      }
    }
  }

  double _calcularDistancia(double x1, double y1, double x2, double y2) {
    return math.sqrt(math.pow(x2 - x1, 2) + math.pow(y2 - y1, 2));
  }

  @override
  Widget build(BuildContext context) {
    var screen = MediaQuery.of(context).size;

    return Scaffold(
      body: Stack(
        children: [
          // Capa de fondo
          CustomPaint(
            painter: Dibujo(width: screen.width, height: screen.height),
          ),

          // Capa de puntos dibujados
          CustomPaint(
            painter: Punto(vPunto: vPunto),
          ),

          // Capa de herramientas (regla)
          if (mostrarRegla && inicioRegla != Offset.zero && finRegla != Offset.zero)
            CustomPaint(
              painter: HerramientasPainter(
                mostrarRegla: mostrarRegla,
                inicioRegla: inicioRegla,
                finRegla: finRegla,
                width: screen.width,
                height: screen.height,
              ),
            ),

          // 🎯 CURSOR DE SEGUIMIENTO OCULAR MEJORADO
          if (_usandoOjos && _ultimoModeloOjo != null)
            Positioned(
              left: _ultimoModeloOjo!.posicion.dx - 15,
              top: _ultimoModeloOjo!.posicion.dy - 15,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _dibujandoConOjos ? Colors.green : Colors.blue,
                    width: 3,
                  ),
                  color: _dibujandoConOjos 
                    ? Colors.green.withOpacity(0.3)
                    : Colors.blue.withOpacity(0.3),
                ),
                child: Center(
                  child: _ultimoModeloOjo!.parpadeando 
                    ? const Icon(Icons.visibility_off, size: 15, color: Colors.red)
                    : Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _dibujandoConOjos ? Colors.green : Colors.blue,
                        ),
                      ),
                ),
              ),
            ),

          // Gestor de toques (solo para modo manual - cuando ojos no están activos)
          if (!_usandoOjos)
            GestureDetector(
              onPanStart: (details) {
                setState(() {
                  x = details.globalPosition.dx;
                  y = details.globalPosition.dy;

                  if (mostrarRegla && !usandoRegla) {
                    inicioRegla = Offset(x, y);
                    finRegla = Offset(x, y);
                    usandoRegla = true;
                  } else if (!isBorrando && !mostrarRegla) {
                    vPunto.add(ModeloPunto(
                      x: x,
                      y: y,
                      color: colorActual,
                      grosor: grosorActual,
                    ));
                  } else if (isBorrando) {
                    _borrarPuntosCercanos(x, y);
                  }
                });
              },
              onPanUpdate: (details) {
                setState(() {
                  x = details.globalPosition.dx;
                  y = details.globalPosition.dy;

                  if (mostrarRegla && usandoRegla) {
                    finRegla = Offset(x, y);
                  } else if (!isBorrando && !mostrarRegla) {
                    vPunto.add(ModeloPunto(
                      x: x,
                      y: y,
                      color: colorActual,
                      grosor: grosorActual,
                    ));
                  } else if (isBorrando) {
                    _borrarPuntosCercanos(x, y);
                  }
                });
              },
              onPanEnd: (details) {
                setState(() {
                  if (mostrarRegla && usandoRegla) {
                    _trazarLineaRecta();
                    usandoRegla = false;
                    inicioRegla = Offset.zero;
                    finRegla = Offset.zero;
                  }
                });
              },
            ),

          // Toolbar de herramientas
          ToolBar(
            onColorChanged: (color) {
              setState(() {
                colorActual = color;
              });
            },
            onGrosorChanged: (grosor) {
              setState(() {
                grosorActual = grosor;
              });
            },
            onReglaChanged: (mostrar) {
              setState(() {
                mostrarRegla = mostrar;
                if (!mostrar) {
                  inicioRegla = Offset.zero;
                  finRegla = Offset.zero;
                  usandoRegla = false;
                }
              });
            },
            onBorrarChanged: (borrando) {
              setState(() {
                isBorrando = borrando;
                if (borrando) {
                  mostrarRegla = false;
                  usandoRegla = false;
                }
              });
            },
            onLimpiarTodo: () {
              setState(() {
                vPunto.clear();
                inicioRegla = Offset.zero;
                finRegla = Offset.zero;
              });
            },
            isBorrando: isBorrando,
            colorActual: colorActual,
            grosorActual: grosorActual,
            mostrarRegla: mostrarRegla,
          ),

          // INDICADORES DE ESTADO MEJORADOS
          Positioned(
            top: 20,
            right: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Panel de estado ocular
                if (_usandoOjos)
                  Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.8),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '👁️ Ojos: ${_calibrado ? 'CALIBRADO' : 'SIN CALIBRAR'}',
                          style: TextStyle(
                            color: _calibrado ? Colors.green : Colors.orange,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '🎨 Dibujo: ${_dibujandoConOjos ? 'ACTIVO' : 'PAUSADO'}',
                          style: TextStyle(
                            color: _dibujandoConOjos ? Colors.green : Colors.grey,
                            fontSize: 10,
                          ),
                        ),
                        Text(
                          '🛠️ Herramienta: ${isBorrando ? 'BORRAR' : mostrarRegla ? 'REGLA' : 'PINCEL'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Botón principal de modo ojos
                FloatingActionButton(
                  heroTag: 'btn_ojos',
                  onPressed: _toggleModoOjos,
                  backgroundColor: _usandoOjos ? Colors.green : Colors.grey,
                  child: Icon(
                    _usandoOjos ? Icons.visibility : Icons.visibility_off,
                    color: Colors.white,
                  ),
                ),
                
                const SizedBox(height: 10),

                // Botón de dibujo con ojos (solo visible si está calibrado)
                if (_usandoOjos && _calibrado)
                  FloatingActionButton(
                    heroTag: 'btn_dibujar',
                    onPressed: () {
                      setState(() {
                        _dibujandoConOjos = !_dibujandoConOjos;
                      });
                      _mostrarMensaje(_dibujandoConOjos 
                        ? '🎨 Dibujando con ojos' 
                        : '⏸️ Dibujo pausado');
                    },
                    backgroundColor: _dibujandoConOjos ? Colors.green : Colors.orange,
                    child: Icon(
                      _dibujandoConOjos ? Icons.pause : Icons.play_arrow,
                      color: Colors.white,
                    ),
                  ),

                const SizedBox(height: 10),

                // Botón de recalibración
                if (_usandoOjos)
                  FloatingActionButton.small(
                    heroTag: 'btn_recalibrar',
                    onPressed: _recalibrar,
                    backgroundColor: Colors.purple,
                    child: const Icon(Icons.settings_backup_restore, 
                      size: 20, color: Colors.white),
                  ),

                const SizedBox(height: 10),

                // Botón de configuración
                if (_usandoOjos)
                  FloatingActionButton.small(
                    heroTag: 'btn_config',
                    onPressed: _abrirConfiguracion,
                    backgroundColor: Colors.blueGrey,
                    child: const Icon(Icons.settings, size: 20, color: Colors.white),
                  ),
              ],
            ),
          ),

          // INSTRUCCIONES DE PARPADEO
          if (_usandoOjos && _calibrado)
            Positioned(
              bottom: 20,
              left: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Controles por Parpadeo:',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '👁️ Simple: Pausar/Reanudar',
                      style: TextStyle(color: Colors.white, fontSize: 10),
                    ),
                    Text(
                      '👁️👁️ Doble: Cambiar herramienta',
                      style: TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ),

          // Preview de cámara (opcional, para debugging)
          if (_usandoOjos && _camaraServicio.controlador != null)
            Positioned(
              bottom: 20,
              right: 20,
              child: Container(
                width: 120,
                height: 160,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: CameraPreview(_camaraServicio.controlador!),
                ),
              ),
            ),
        ],
      ),
    );
  }
}