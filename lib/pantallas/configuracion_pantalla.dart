import 'package:flutter/material.dart';
import '../modelos/modelo_ojo.dart';

/// Pantalla de configuración del seguimiento ocular
class ConfiguracionPantalla extends StatefulWidget {
  final ConfiguracionOcular configuracionActual;
  final Function(ConfiguracionOcular) onGuardarConfiguracion;

  const ConfiguracionPantalla({
    super.key,
    required this.configuracionActual,
    required this.onGuardarConfiguracion,
  });

  @override
  State<ConfiguracionPantalla> createState() => _ConfiguracionPantallaState();
}

class _ConfiguracionPantallaState extends State<ConfiguracionPantalla> {
  late double _sensibilidad;
  late double _suavizado;
  late int _duracionParpadeo;
  late double _umbralConfianza;
  late bool _usarAmbosOjos;

  @override
  void initState() {
    super.initState();
    _sensibilidad = widget.configuracionActual.sensibilidad;
    _suavizado = widget.configuracionActual.suavizado;
    _duracionParpadeo = widget.configuracionActual.duracionParpadeo;
    _umbralConfianza = widget.configuracionActual.umbralConfianza;
    _usarAmbosOjos = widget.configuracionActual.usarAmbosOjos;
  }

  void _guardarYSalir() {
    final nuevaConfig = ConfiguracionOcular(
      sensibilidad: _sensibilidad,
      suavizado: _suavizado,
      duracionParpadeo: _duracionParpadeo,
      umbralConfianza: _umbralConfianza,
      usarAmbosOjos: _usarAmbosOjos,
    );

    widget.onGuardarConfiguracion(nuevaConfig);
    Navigator.of(context).pop();
  }

  void _restaurarDefecto() {
    setState(() {
      _sensibilidad = 0.7;
      _suavizado = 0.3;
      _duracionParpadeo = 200;
      _umbralConfianza = 0.6;
      _usarAmbosOjos = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuración de Seguimiento Ocular'),
        backgroundColor: Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.restore),
            onPressed: _restaurarDefecto,
            tooltip: 'Restaurar valores por defecto',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Sección: Movimiento
          _buildSeccionTitulo('Movimiento del Cursor', Icons.touch_app),
          const SizedBox(height: 10),

          _buildSliderCard(
            titulo: 'Sensibilidad',
            descripcion: 'Qué tan rápido se mueve el cursor con tus ojos',
            valor: _sensibilidad,
            minimo: 0.1,
            maximo: 2.0,
            divisiones: 19,
            onChanged: (value) => setState(() => _sensibilidad = value),
            formatoValor: (v) => v.toStringAsFixed(1),
            icono: Icons.speed,
          ),

          _buildSliderCard(
            titulo: 'Suavizado',
            descripcion: 'Reduce el temblor del cursor (más suave pero menos preciso)',
            valor: _suavizado,
            minimo: 0.0,
            maximo: 0.9,
            divisiones: 9,
            onChanged: (value) => setState(() => _suavizado = value),
            formatoValor: (v) => '${(v * 100).toInt()}%',
            icono: Icons.waves,
          ),

          const Divider(height: 40),

          // Sección: Detección
          _buildSeccionTitulo('Detección de Gestos', Icons.visibility),
          const SizedBox(height: 10),

          _buildSliderCard(
            titulo: 'Duración del Parpadeo',
            descripcion: 'Tiempo máximo para considerar un parpadeo válido',
            valor: _duracionParpadeo.toDouble(),
            minimo: 100,
            maximo: 500,
            divisiones: 8,
            onChanged: (value) => setState(() => _duracionParpadeo = value.toInt()),
            formatoValor: (v) => '${v.toInt()} ms',
            icono: Icons.timer,
          ),

          _buildSliderCard(
            titulo: 'Confianza Mínima',
            descripcion: 'Nivel mínimo de certeza para aceptar la detección',
            valor: _umbralConfianza,
            minimo: 0.3,
            maximo: 0.95,
            divisiones: 13,
            onChanged: (value) => setState(() => _umbralConfianza = value),
            formatoValor: (v) => '${(v * 100).toInt()}%',
            icono: Icons.check_circle_outline,
          ),

          const Divider(height: 40),

          // Sección: Ojos
          _buildSeccionTitulo('Configuración de Ojos', Icons.remove_red_eye),
          const SizedBox(height: 10),

          _buildSwitchCard(
            titulo: 'Usar ambos ojos',
            descripcion: _usarAmbosOjos
                ? 'Usando el promedio de ambos ojos (más preciso)'
                : 'Usando solo el ojo dominante (más rápido)',
            valor: _usarAmbosOjos,
            onChanged: (value) => setState(() => _usarAmbosOjos = value),
            icono: Icons.visibility,
          ),

          const SizedBox(height: 40),

          // Botón de guardar
          SizedBox(
            height: 60,
            child: ElevatedButton.icon(
              onPressed: _guardarYSalir,
              icon: const Icon(Icons.save, size: 28),
              label: const Text(
                'Guardar Configuración',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Información adicional
          Card(
            color: Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue.shade700),
                      const SizedBox(width: 10),
                      Text(
                        'Consejos',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '• Aumenta la sensibilidad si el cursor se mueve muy lento\n'
                    '• Aumenta el suavizado si el cursor tiembla mucho\n'
                    '• Ajusta la duración del parpadeo si no se detecta bien\n'
                    '• Usa buena iluminación para mejor detección',
                    style: TextStyle(fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeccionTitulo(String titulo, IconData icono) {
    return Row(
      children: [
        Icon(icono, color: Colors.blue, size: 28),
        const SizedBox(width: 10),
        Text(
          titulo,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.blue,
          ),
        ),
      ],
    );
  }

  Widget _buildSliderCard({
    required String titulo,
    required String descripcion,
    required double valor,
    required double minimo,
    required double maximo,
    required int divisiones,
    required Function(double) onChanged,
    required String Function(double) formatoValor,
    required IconData icono,
  }) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono, color: Colors.grey.shade700),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        descripcion,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    formatoValor(valor),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue.shade700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Slider(
              value: valor,
              min: minimo,
              max: maximo,
              divisions: divisiones,
              onChanged: onChanged,
              activeColor: Colors.blue,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchCard({
    required String titulo,
    required String descripcion,
    required bool valor,
    required Function(bool) onChanged,
    required IconData icono,
  }) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: SwitchListTile(
        value: valor,
        onChanged: onChanged,
        title: Row(
          children: [
            Icon(icono, color: Colors.grey.shade700),
            const SizedBox(width: 10),
            Text(
              titulo,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8, left: 34),
          child: Text(descripcion),
        ),
        activeColor: Colors.blue,
      ),
    );
  }
}