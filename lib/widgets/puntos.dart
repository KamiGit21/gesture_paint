import 'package:flutter/material.dart';
import 'package:my_paint/modelos/modelo_punto.dart';

class Punto extends CustomPainter{
  final List<ModeloPunto> vPunto;

  Punto({super.repaint, required this.vPunto});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < vPunto.length; i++) {
      final punto = vPunto[i];
      
      Paint brocha = Paint()
        ..color = punto.color
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
        Offset(punto.x, punto.y), 
        punto.grosor / 2, 
        brocha
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}