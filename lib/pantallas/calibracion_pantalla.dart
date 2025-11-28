import 'package:flutter/material.dart';
import 'dart:async';

/// Pantalla de calibración del seguimiento ocular
class CalibracionPantalla extends StatefulWidget {
  final Function(Offset pantalla, Offset ojo) onPuntoCalibracion;
  final Function() onCompletado;

  const CalibracionPantalla({
    super.key,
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
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  // Posiciones de calibración (en porcentaje de pantalla)
  final List<Offset> _posicionesCalibracion = [
    const Offset(0.5, 0.5),   // Centro
    const Offset(0.1, 0.1),   // Esquina superior izquierda
    const Offset(0.9, 0.1),   // Esquina superior derecha
    const Offset(0.1, 0.9),   // Esquina inferior izquierda
    const Offset(0.9, 0.9),   // Esquina inferior derecha
    const Offset(0.5, 0.1),   // Centro superior
    const Offset(0.5, 0.9),   // Centro inferior
    const Offset(0.1, 0.5),   // Centro izquierda
    const Offset(0.9, 0.5),   // Centro derecha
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

    _iniciarCaptura();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _iniciarCaptura() {
    setState(() {
      _capturando = true;
    });

    // Esperar 2 segundos antes de capturar el punto
    Timer(const Duration(seconds: 2), () {
      if (mounted) {
        _capturarPunto();
      }
    });
  }

  void _capturarPunto() {
    final screen = MediaQuery.of(context).size;
    final posicionPantalla = Offset(
      _posicionesCalibracion[_puntoActual].dx * screen.width,
      _posicionesCalibracion[_puntoActual].dy * screen.height,
    );

    // Aquí deberías obtener la posición real del ojo desde el servicio
    // Por ahora, usamos la misma posición como ejemplo
    widget.onPuntoCalibracion(posicionPantalla, posicionPantalla);

    setState(() {
      _capturando = false;
      _puntoActual++;
    });

    if (_puntoActual >= _totalPuntos) {
      // Calibración completada
      widget.onCompletado();
      Navigator.of(context).pop();
    } else {
      // Siguiente punto después de una pausa
      Timer(const Duration(milliseconds: 500), () {
        if (mounted) {
          _iniciarCaptura();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    
    return Scaffold(
      backgroundColor: Colors.black87,
      body: Stack(
        children: [
          // Instrucciones
          Positioned(
            top: 50,
            left: 0,
            right: 0,
            child: Column(
              children: [
                const Text(
                  'Calibración del Seguimiento Ocular',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Mira fijamente el punto ${_puntoActual + 1} de $_totalPuntos',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: LinearProgressIndicator(
                    value: _puntoActual / _totalPuntos,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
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
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
                label: const Text('Cancelar Calibración'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 30,
                    vertical: 15,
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
      left: x - 25,
      top: y - 25,
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) {
          return Transform.scale(
            scale: esActual && _capturando ? _scaleAnimation.value : 1.0,
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: completado
                    ? Colors.green.withOpacity(0.5)
                    : esActual
                        ? Colors.blue
                        : Colors.white24,
                border: Border.all(
                  color: esActual ? Colors.white : Colors.white38,
                  width: esActual ? 3 : 2,
                ),
                boxShadow: esActual
                    ? [
                        BoxShadow(
                          color: Colors.blue.withOpacity(0.5),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ]
                    : null,
              ),
              child: completado
                  ? const Icon(
                      Icons.check,
                      color: Colors.white,
                      size: 30,
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }
}