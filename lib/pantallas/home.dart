import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:my_paint/pantallas/calibracion_pantalla.dart';
import 'package:my_paint/pantallas/configuracion_pantalla.dart';
import 'package:my_paint/widgets/herramientas.dart';
import 'package:my_paint/widgets/puntos.dart';
import '../modelos/modelo_punto.dart';
import '../servicios/camara_servicio.dart';
import '../servicios/seguimiento_ocular_servicio.dart';
class Dibujo extends CustomPainter {
  final double width;
  final double height;

  Dibujo({required this.width, required this.height});

  @override
  void paint(Canvas canvas, Size size) {
    // No default drawing here; this painter acts as the background layer.
    // You can customize this to draw a background, grid, etc.
    // Example (optional): draw a subtle white background
    // final paint = Paint()..color = Colors.white;
    // canvas.drawRect(Rect.fromLTWH(0, 0, width, height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  // Variables de dibujo existentes
  double x = 0, y = 0;
  List<ModeloPunto> vPunto = [];
  Color colorActual = Colors.blue;
  double grosorActual = 10.0;
  bool isBorrando = false;
  bool mostrarRegla = false;
  Offset inicioRegla = Offset.zero;
  Offset finRegla = Offset.zero;
  bool usandoRegla = false;

  // Nuevas variables para seguimiento ocular
  late CamaraServicio _camaraServicio;
  late SeguimientoOcularServicio _seguimientoServicio;
  bool _seguimientoActivo = false;
  bool _dibujandoConOjos = false;
  Offset? _posicionOjo;
  bool _mostrarCamara = false;
  StreamSubscription? _streamSubscription;

  @override
  void initState() {
    super.initState();
    _camaraServicio = CamaraServicio();
    _seguimientoServicio = SeguimientoOcularServicio();
    
    // Escuchar parpadeos para acciones
    _streamSubscription = _seguimientoServicio.onParpadeo.listen((_) {
      _onParpadeo();
    });
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    _camaraServicio.dispose();
    _seguimientoServicio.dispose();
    super.dispose();
  }

  /// Inicializa el seguimiento ocular
  Future<void> _inicializarSeguimiento() async {
    final inicializado = await _camaraServicio.inicializar();
    
    if (!inicializado) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_camaraServicio.error ?? 'Error al inicializar cámara'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Mostrar pantalla de calibración
    if (mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => CalibracionPantalla(
            onPuntoCalibracion: (pantalla, ojo) {
              _seguimientoServicio.agregarPuntoCalibracion(pantalla, ojo);
            },
            onCompletado: () {
              setState(() {
                _seguimientoActivo = true;
              });
              _seguimientoServicio.iniciar();
              _iniciarProcesamiento();
            },
          ),
        ),
      );
    }
  }

  /// Abre la pantalla de configuración
  void _abrirConfiguracion() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ConfiguracionPantalla(
          configuracionActual: _seguimientoServicio.configuracion,
          onGuardarConfiguracion: (nuevaConfig) {
            _seguimientoServicio.actualizarConfiguracion(nuevaConfig);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('✅ Configuración guardada'),
                duration: Duration(seconds: 2),
                backgroundColor: Colors.green,
              ),
            );
          },
        ),
      ),
    );
  }

  /// Inicia el procesamiento de imágenes de la cámara
  void _iniciarProcesamiento() {
    if (!_camaraServicio.isInitialized) return;

    _camaraServicio.controller?.startImageStream((CameraImage image) async {
      if (_seguimientoActivo && !_camaraServicio.isProcessing) {
        _camaraServicio.setProcessing(true);
        
        final modeloOjo = await _seguimientoServicio.procesarImagen(
          image,
          MediaQuery.of(context).size,
        );

        if (modeloOjo != null && mounted) {
          setState(() {
            _posicionOjo = modeloOjo.posicion;
            
            // Si está en modo dibujo con ojos, agregar puntos
            if (_dibujandoConOjos && !modeloOjo.parpadeando) {
              vPunto.add(ModeloPunto(
                x: modeloOjo.posicion.dx,
                y: modeloOjo.posicion.dy,
                color: colorActual,
                grosor: grosorActual,
              ));
            }
          });
        }
        
        _camaraServicio.setProcessing(false);
      }
    });
  }

  /// Maneja el evento de parpadeo
  void _onParpadeo() {
    setState(() {
      _dibujandoConOjos = !_dibujandoConOjos;
    });

    // Feedback visual
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _dibujandoConOjos ? '🎨 Modo dibujo activado' : '⏸️ Modo dibujo pausado',
        ),
        duration: const Duration(milliseconds: 500),
        backgroundColor: _dibujandoConOjos ? Colors.green : Colors.orange,
      ),
    );
  }

  /// Detiene el seguimiento ocular
  void _detenerSeguimiento() {
    setState(() {
      _seguimientoActivo = false;
      _dibujandoConOjos = false;
    });
    _seguimientoServicio.detener();
    _camaraServicio.detenerStream();
  }

  @override
  Widget build(BuildContext context) {
    var screen = MediaQuery.of(context).size;
    
    return Scaffold(
      body: Stack(
        children: [
          // Capa de fondo (dibujo)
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

          // Cursor del ojo (cuando el seguimiento está activo)
          if (_seguimientoActivo && _posicionOjo != null)
            Positioned(
              left: _posicionOjo!.dx - 15,
              top: _posicionOjo!.dy - 15,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _dibujandoConOjos 
                      ? colorActual.withOpacity(0.7)
                      : Colors.white.withOpacity(0.5),
                  border: Border.all(
                    color: _dibujandoConOjos ? Colors.white : Colors.blue,
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (_dibujandoConOjos ? colorActual : Colors.blue)
                          .withOpacity(0.5),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: _dibujandoConOjos
                    ? const Icon(
                        Icons.brush,
                        color: Colors.white,
                        size: 16,
                      )
                    : null,
              ),
            ),

          // Preview de la cámara (opcional)
          if (_mostrarCamara && _camaraServicio.isInitialized)
            Positioned(
              bottom: 80,
              right: 20,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 2),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CameraPreview(_camaraServicio.controller!),
                ),
              ),
            ),

          // Detector de gestos táctiles (modo manual)
          if (!_seguimientoActivo)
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

          // Toolbar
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

          // Botones de control de seguimiento ocular
          Positioned(
            bottom: 20,
            left: 20,
            child: Column(
              children: [
                // Botón para activar/desactivar seguimiento
                FloatingActionButton.extended(
                  onPressed: _seguimientoActivo 
                      ? _detenerSeguimiento 
                      : _inicializarSeguimiento,
                  icon: Icon(
                    _seguimientoActivo ? Icons.visibility_off : Icons.visibility,
                  ),
                  label: Text(
                    _seguimientoActivo ? 'Detener Ojos' : 'Usar Ojos',
                  ),
                  backgroundColor: _seguimientoActivo ? Colors.red : Colors.green,
                ),
                
                const SizedBox(height: 10),
                
                // Botón de configuración (solo visible cuando está activo)
                if (_seguimientoActivo)
                  FloatingActionButton(
                    mini: true,
                    onPressed: _abrirConfiguracion,
                    backgroundColor: Colors.orange,
                    child: const Icon(Icons.settings),
                    tooltip: 'Configuración',
                  ),
                
                const SizedBox(height: 10),
                
                // Botón para mostrar/ocultar cámara
                if (_seguimientoActivo)
                  FloatingActionButton(
                    mini: true,
                    onPressed: () {
                      setState(() {
                        _mostrarCamara = !_mostrarCamara;
                      });
                    },
                    backgroundColor: Colors.blue,
                    child: Icon(
                      _mostrarCamara ? Icons.videocam : Icons.videocam_off,
                    ),
                    tooltip: 'Mostrar/Ocultar cámara',
                  ),
              ],
            ),
          ),

          // Indicador de estado
          if (_seguimientoActivo)
            Positioned(
              top: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _dibujandoConOjos 
                      ? Colors.green.withOpacity(0.9)
                      : Colors.orange.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _dibujandoConOjos ? Icons.brush : Icons.pause,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _dibujandoConOjos 
                          ? 'Dibujando con ojos' 
                          : 'Parpadea para dibujar',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _borrarPuntosCercanos(double x, double y) {
    vPunto.removeWhere((punto) {
      final distancia = _calcularDistancia(punto.x, punto.y, x, y);
      return distancia < grosorActual * 1.5;
    });
  }

  void _trazarLineaRecta() {
    if (inicioRegla == Offset.zero || finRegla == Offset.zero) return;
    
    final distancia = _calcularDistancia(
      inicioRegla.dx, inicioRegla.dy, 
      finRegla.dx, finRegla.dy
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
}