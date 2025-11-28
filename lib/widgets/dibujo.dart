import 'package:flutter/material.dart';

class Dibujo extends CustomPainter{
  final double width, height;

  Dibujo({super.repaint, required this.width, required this.height});
  
  @override
  void paint(Canvas canvas, Size size) {
    // Descomenta estas líneas cuando quieras usar el fondo dibujado
    
    // Paint paint = Paint()
    // ..color = const Color.fromARGB(255, 149, 255, 49)
    // ..style = PaintingStyle.fill;

    // Paint pincel = Paint()
    // ..color = Colors.indigo.shade300
    // ..style = PaintingStyle.stroke
    // ..strokeWidth = 5;

    // Paint pincelLinea = Paint()
    // ..color = Colors.pink
    // ..style = PaintingStyle.stroke
    // ..strokeWidth = 3;

    // canvas.drawCircle(Offset(100, 300), 100, paint);
    // canvas.drawLine(Offset(0,0), Offset(width, height), pincel);
    // canvas.drawLine(Offset(width,0), Offset(0, height), pincel);

    // canvas.drawLine(Offset(width/2,0), Offset(width/2, height), pincelLinea);
    // canvas.drawLine(Offset(0,height/2), Offset(width, height/2), pincelLinea);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}