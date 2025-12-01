import 'package:flutter/material.dart';
import 'package:my_paint/modelos/modelo_ojo.dart';
import 'dart:async';
import '../servicios/seguimiento_ocular_servicio.dart';

/// Pantalla de calibración del seguimiento ocular MEJORADA
class CalibracionPantalla extends StatefulWidget {
  final SeguimientoOcularServicio seguimientoServicio;
  final Function(Offset pantalla, Offset ojo) onPuntoCalibracion;
  final Function() onCompletado;

  const CalibracionPantalla({
    super.key,
    required this.seguimientoServicio,
    required this.onPuntoCalibracion,
    required this.onCompletado,
  });

  @override
  State<CalibracionPantalla> createState() => _CalibracionPantallaState();
}

class _CalibracionPantallaState extends State<CalibracionPantalla>
    with SingleTickerProviderStateMixin {
  int _puntoActual = 0;
  final int _totalPuntos = 9;
  bool _capturando = false;
  bool _ojoDetectado = false;
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  
  // Buffer para estabilizar la detección
  List<Offset> _muestrasOjo = [];
  final int _muestrasNecesarias = 20; // Aumentado para más precisión
  Timer? _timerCaptura;
  int _countdown = 3;
  
  ModeloOjo? _ultimoModeloOjo;

  // Posiciones de calibración (en porcentaje de pantalla) - Grid 3x3
  final List<Offset> _posicionesCalibracion = [
    const Offset(0.5, 0.5),   // 1. Centro (empezar aquí es más fácil)
    const Offset(0.1, 0.1),   // 2. Esquina superior izquierda
    const Offset(0.5, 0.1),   // 3. Centro superior
    const Offset(0.9, 0.1),   // 4. Esquina superior derecha
    const Offset(0.9, 0.5),   // 5. Centro derecha
    const Offset(0.9, 0.9),   // 6. Esquina inferior derecha
    const Offset(0.5, 0.9),   // 7. Centro inferior
    const Offset(0.1, 0.9),   // 8. Esquina inferior izquierda
    const Offset(0.1, 0.5),   // 9. Centro izquierda
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    // Escuchar actualizaciones del seguimiento ocular
    widget.seguimientoServicio.addListener(_onActualizacionOjo);
    
    _iniciarCaptura();
  }

  @override
  void dispose() {
    widget.seguimientoServicio.removeListener(_onActualizacionOjo);
    _timerCaptura?.cancel();
    _animController.dispose();
    super.dispose();
  }

  void _onActualizacionOjo() {
    if (!mounted || !_capturando) return;

    final modelo = widget.seguimientoServicio.ultimoModeloOjo;
    
    if (modelo != null && modelo.confianza > 0.7) {
      setState(() {
        _ultimoModeloOjo = modelo;
        _ojoDetectado = true;
      });

      // Agregar muestra al buffer (usar coordenadas RAW del ojo)
      if (_capturando && _muestrasOjo.length < _muestrasNecesarias) {
        final posicionRaw = widget.seguimientoServicio.obtenerPosicionRawOjo();
        if (posicionRaw != null) {
          _muestrasOjo.add(posicionRaw);
          print('📊 Muestra ${_muestrasOjo.length}/$_muestrasNecesarias: $posicionRaw');
          
          // Actualizar progreso en tiempo real
          setState(() {});
        }
      }
    } else {
      setState(() {
        _ojoDetectado = false;
      });
    }
  }

  void _iniciarCaptura() {
    print('\n🎯 Iniciando captura del punto ${_puntoActual + 1}/$_totalPuntos');
    
    setState(() {
      _capturando = true;
      _muestrasOjo.clear();
      _countdown = 3;
      _ojoDetectado = false;
    });

    // Countdown de 3 segundos
    _timerCaptura = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        _countdown--;
      });

      print('⏳ Countdown: $_countdown segundos - Ojos detectados: $_ojoDetectado');

      if (_countdown <= 0) {
        timer.cancel();
        _verificarYCapturarPunto();
      }
    });
  }

  void _verificarYCapturarPunto() {
    print('🔍 Verificando captura: ${_muestrasOjo.length} muestras recolectadas');

    if (_muestrasOjo.length < 15) { // Aumentado el mínimo requerido
      // No hay suficientes muestras válidas
      print('⚠️ Insuficientes muestras (${_muestrasOjo.length}), reintentando...');
      
      _mostrarError('No se detectaron suficientes muestras. Asegúrate de:\n'
          '• Tener buena iluminación\n'
          '• Mirar directamente el punto azul\n'
          '• Mantener tu rostro estable y visible');
      
      // Reintentar captura del mismo punto
      _reiniciarCaptura();
      return;
    }

    // Promediar las muestras para obtener posición estable
    final posicionPromedioOjo = _promediarMuestras(_muestrasOjo);
    
    // Obtener posición en pantalla del punto de calibración
    final screen = MediaQuery.of(context).size;
    final posicionPantalla = Offset(
      _posicionesCalibracion[_puntoActual].dx * screen.width,
      _posicionesCalibracion[_puntoActual].dy * screen.height,
    );

    print('✅ Punto ${_puntoActual + 1} capturado exitosamente:');
    print('   🖥️ Posición en pantalla: $posicionPantalla');
    print('   👁️  Posición del ojo: $posicionPromedioOjo');
    print('   📊 Muestras utilizadas: ${_muestrasOjo.length}');

    // Enviar el punto de calibración (ojo en coordenadas normalizadas)
    widget.onPuntoCalibracion(posicionPantalla, posicionPromedioOjo);

    _avanzarSiguientePunto();
  }

  void _avanzarSiguientePunto() {
    setState(() {
      _capturando = false;
      _puntoActual++;
      _muestrasOjo.clear();
    });

    if (_puntoActual >= _totalPuntos) {
      // Calibración completada
      print('🎉 ¡CALIBRACIÓN COMPLETA! $_totalPuntos puntos capturados');
      _finalizarCalibracion();
    } else {
      // Siguiente punto después de una pausa
      print('➡️ Avanzando al punto ${_puntoActual + 1}/$_totalPuntos\n');
      Timer(const Duration(milliseconds: 1000), () {
        if (mounted) {
          _iniciarCaptura();
        }
      });
    }
  }

  void _reiniciarCaptura() {
    _timerCaptura?.cancel();
    Timer(const Duration(seconds: 2), () {
      if (mounted) {
        _iniciarCaptura();
      }
    });
  }

  Offset _promediarMuestras(List<Offset> muestras) {
    if (muestras.isEmpty) return Offset.zero;
    
    double sumX = 0;
    double sumY = 0;
    
    for (var muestra in muestras) {
      sumX += muestra.dx;
      sumY += muestra.dy;
    }
    
    return Offset(sumX / muestras.length, sumY / muestras.length);
  }

  void _finalizarCalibracion() {
    widget.onCompletado();
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 30),
            SizedBox(width: 10),
            Text('¡Calibración Completada!'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'El sistema ha sido calibrado correctamente.\n',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('Ahora puedes usar tus ojos para dibujar:\n'),
            SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.visibility, size: 20, color: Colors.blue),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Mira donde quieras dibujar'),
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.play_arrow, size: 20, color: Colors.green),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Presiona ▶️ para activar el dibujo'),
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.remove_red_eye, size: 20, color: Colors.orange),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Parpadea 1 vez: Pausar/Reanudar'),
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.remove_red_eye, size: 20, color: Colors.purple),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Parpadea 2 veces: Cambiar herramienta'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // Cerrar diálogo
              Navigator.of(context).pop(true); // Volver a home con éxito
            },
            child: const Text(
              'Comenzar a Dibujar',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _cancelarCalibracion() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cancelar calibración?'),
        content: const Text(
          'Si cancelas, no podrás usar el seguimiento ocular hasta que completes la calibración.\n\n'
          'Asegúrate de tener buena iluminación y mirar directamente cada punto.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Continuar calibrando'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // Cerrar diálogo
              Navigator.of(context).pop(false); // Volver a home sin calibrar
            },
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final progresoDecimal = _puntoActual / _totalPuntos;
    
    return Scaffold(
      backgroundColor: Colors.black87,
      body: Stack(
        children: [
          // Instrucciones superiores
          Positioned(
            top: 50,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.8),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  ),
                  child: Column(
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.remove_red_eye, color: Colors.blue, size: 30),
                          SizedBox(width: 10),
                          Text(
                            'Calibración del Seguimiento Ocular',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Text(
                        'Punto ${_puntoActual + 1} de $_totalPuntos',
                        style: const TextStyle(
                          color: Colors.blue,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Mira fijamente el círculo azul\nhasta que cambie a verde',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 15),
                      
                      // Progreso de captura actual
                      if (_capturando)
                        Column(
                          children: [
                            Text(
                              'Capturando... ${_muestrasOjo.length}/$_muestrasNecesarias',
                              style: const TextStyle(
                                color: Colors.blue,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: _muestrasOjo.length / _muestrasNecesarias,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                            ),
                          ],
                        ),
                      
                      const SizedBox(height: 10),
                      
                      // Estado de detección de ojos
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _ojoDetectado 
                              ? Colors.green.withOpacity(0.3)
                              : Colors.red.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _ojoDetectado ? Colors.green : Colors.red,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _ojoDetectado ? Icons.check_circle : Icons.warning,
                              color: _ojoDetectado ? Colors.green : Colors.red,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _ojoDetectado 
                                  ? 'Ojos detectados ✓' 
                                  : 'Buscando tus ojos...',
                              style: TextStyle(
                                color: _ojoDetectado ? Colors.green : Colors.red,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // Barra de progreso general
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: progresoDecimal,
                          minHeight: 12,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${(progresoDecimal * 100).toInt()}% completado',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Puntos de calibración
          for (int i = 0; i < _totalPuntos; i++)
            _buildPuntoCalibracion(
              screen,
              _posicionesCalibracion[i],
              i == _puntoActual,
              i < _puntoActual,
            ),

          // Botón de cancelar
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Center(
              child: ElevatedButton.icon(
                onPressed: _cancelarCalibracion,
                icon: const Icon(Icons.close),
                label: const Text('Cancelar Calibración'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 30,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPuntoCalibracion(
    Size screen,
    Offset posicion,
    bool esActual,
    bool completado,
  ) {
    final x = posicion.dx * screen.width;
    final y = posicion.dy * screen.height;

    return Positioned(
      left: x - 30,
      top: y - 30,
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) {
          return Transform.scale(
            scale: esActual && _capturando ? _scaleAnimation.value : 1.0,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Anillo exterior pulsante
                if (esActual && _capturando)
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.blue.withOpacity(0.3),
                        width: 2,
                      ),
                    ),
                  ),
                
                // Círculo principal
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: completado
                        ? Colors.green
                        : esActual
                            ? Colors.blue
                            : Colors.white.withOpacity(0.2),
                    border: Border.all(
                      color: esActual ? Colors.white : Colors.white38,
                      width: esActual ? 3 : 2,
                    ),
                    boxShadow: esActual
                        ? [
                            BoxShadow(
                              color: Colors.blue.withOpacity(0.6),
                              blurRadius: 25,
                              spreadRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: Center(
                    child: completado
                        ? const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 35,
                          )
                        : esActual && _capturando
                            ? Text(
                                '$_countdown',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}