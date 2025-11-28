import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'dart:math' as math;

class HerramientasPainter extends CustomPainter {
  final bool mostrarRegla;
  final Offset inicioRegla;
  final Offset finRegla;
  final double width;
  final double height;

  HerramientasPainter({
    required this.mostrarRegla,
    required this.inicioRegla,
    required this.finRegla,
    required this.width,
    required this.height,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (mostrarRegla && inicioRegla != Offset.zero && finRegla != Offset.zero) {
      Paint reglaPaint = Paint()
        ..color = Colors.blue.withOpacity(0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;

      // Dibujar línea de regla principal
      canvas.drawLine(inicioRegla, finRegla, reglaPaint);

      // Dibujar puntos en los extremos
      Paint puntoPaint = Paint()
        ..color = Colors.blue
        ..style = PaintingStyle.fill;

      canvas.drawCircle(inicioRegla, 8, puntoPaint);
      canvas.drawCircle(finRegla, 8, puntoPaint);

      // Dibujar líneas auxiliares para mejor visualización
      Paint auxiliarPaint = Paint()
        ..color = Colors.blue.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;

      // Líneas perpendiculares en los extremos
      final dx = finRegla.dx - inicioRegla.dx;
      final dy = finRegla.dy - inicioRegla.dy;
      final length = math.sqrt(dx * dx + dy * dy);
      
      if (length > 0) {
        final perpX = -dy / length * 20;
        final perpY = dx / length * 20;

        canvas.drawLine(
          Offset(inicioRegla.dx - perpX, inicioRegla.dy - perpY),
          Offset(inicioRegla.dx + perpX, inicioRegla.dy + perpY),
          auxiliarPaint,
        );

        canvas.drawLine(
          Offset(finRegla.dx - perpX, finRegla.dy - perpY),
          Offset(finRegla.dx + perpX, finRegla.dy + perpY),
          auxiliarPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}

class ToolBar extends StatefulWidget {
  final Function(Color) onColorChanged;
  final Function(double) onGrosorChanged;
  final Function(bool) onReglaChanged;
  final Function(bool) onBorrarChanged;
  final Function() onLimpiarTodo;
  final bool isBorrando;
  final Color colorActual;
  final double grosorActual;
  final bool mostrarRegla;

  const ToolBar({
    Key? key,
    required this.onColorChanged,
    required this.onGrosorChanged,
    required this.onReglaChanged,
    required this.onBorrarChanged,
    required this.onLimpiarTodo,
    required this.isBorrando,
    required this.colorActual,
    required this.grosorActual,
    required this.mostrarRegla,
  }) : super(key: key);

  @override
  State<ToolBar> createState() => _ToolBarState();
}

class _ToolBarState extends State<ToolBar> {
  bool _mostrarOpciones = false;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 20,
      left: 20,
      child: Column(
        children: [
          // Botón principal para desplegar/ocultar toolbar
          FloatingActionButton(
            onPressed: () {
              setState(() {
                _mostrarOpciones = !_mostrarOpciones;
              });
            },
            child: Icon(_mostrarOpciones ? Icons.close : Icons.brush),
            backgroundColor: Colors.blue,
          ),
          
          const SizedBox(height: 10),
          
          // Toolbar desplegable
          if (_mostrarOpciones)
            Container(
              width: 60,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Selector de color profesional
                  _buildToolButton(
                    icon: Icons.color_lens,
                    isActive: false,
                    onTap: _mostrarSelectorColor,
                    tooltip: 'Selector de color',
                    color: widget.colorActual,
                  ),
                  
                  // Gomita para borrar
                  _buildToolButton(
                    icon: Icons.cleaning_services,
                    isActive: widget.isBorrando,
                    onTap: () => widget.onBorrarChanged(!widget.isBorrando),
                    tooltip: 'Borrar',
                  ),
                  
                  // Regla
                  _buildToolButton(
                    icon: Icons.straighten,
                    isActive: widget.mostrarRegla,
                    onTap: () => widget.onReglaChanged(!widget.mostrarRegla),
                    tooltip: 'Regla',
                  ),
                  
                  // Limpiar todo
                  _buildToolButton(
                    icon: Icons.delete_sweep,
                    isActive: false,
                    onTap: widget.onLimpiarTodo,
                    tooltip: 'Limpiar todo',
                  ),
                  
                  // Separador
                  Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    color: Colors.grey,
                  ),
                  
                  // Slider de grosor
                  Container(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Grosor',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          height: 100,
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: Slider(
                              value: widget.grosorActual,
                              min: 1,
                              max: 50,
                              divisions: 49,
                              onChanged: widget.onGrosorChanged,
                              activeColor: widget.colorActual,
                            ),
                          ),
                        ),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: widget.colorActual,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.grey),
                          ),
                          child: Center(
                            child: Text(
                              '${widget.grosorActual.toInt()}',
                              style: TextStyle(
                                fontSize: 8,
                                color: widget.colorActual.computeLuminance() > 0.5 
                                    ? Colors.black 
                                    : Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildToolButton({
    required IconData icon,
    required bool isActive,
    required Function onTap,
    required String tooltip,
    Color? color,
  }) {
    return Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isActive ? Colors.blue.withOpacity(0.2) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: isActive ? Border.all(color: Colors.blue) : null,
      ),
      child: IconButton(
        icon: color != null 
            ? Container(
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: color.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                ),
              )
            : Icon(icon, size: 20),
        onPressed: () => onTap(),
        tooltip: tooltip,
      ),
    );
  }

  void _mostrarSelectorColor() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar color'),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: widget.colorActual,
            onColorChanged: widget.onColorChanged,
            colorPickerWidth: 300,
            pickerAreaHeightPercent: 0.7,
            enableAlpha: false,
            displayThumbColor: true,
            showLabel: true,
            paletteType: PaletteType.hsvWithHue,
            pickerAreaBorderRadius: BorderRadius.circular(20),
            hexInputBar: false,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }
}