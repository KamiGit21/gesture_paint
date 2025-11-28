import 'package:flutter/material.dart';

class ModeloPunto {
  final double x, y;
  final Color color;
  final double grosor;

  ModeloPunto({
    required this.x, 
    required this.y, 
    required this.color,
    this.grosor = 10.0,
  });
}