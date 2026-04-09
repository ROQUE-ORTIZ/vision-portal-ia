import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;

void main() => runApp(const MaterialApp(
      home: PortalIA(),
      debugShowCheckedModeBanner: false,
    ));

class PortalIA extends StatefulWidget {
  const PortalIA({super.key});

  @override
  State<PortalIA> createState() => _PortalIAState();
}

class _PortalIAState extends State<PortalIA> with TickerProviderStateMixin {
  // --- VARIABLES DE ESTADO ---
  bool _puertaAbierta = false;
  bool _escaneando = false;
  bool _mostrarMapa = false;
  XFile? _imagenSeleccionada;
  String _estadoTexto = "INICIALIZANDO LENTE...";
  String _objetoDetectado = "IDENTIFICANDO...";
  
  // --- CONFIGURACIÓN DEL MAPA ---
  LatLng _centroMapa = const LatLng(-25.2865, -57.6470); // Ubicación por defecto
  List<Marker> _marcadoresSimulados = [];

  late AnimationController _laserController;

  // --- DICCIONARIO DE LOCALIZACIONES SIMULADAS (HARDCODEO INTELIGENTE) ---
  // Esto hace que la app "sepa" dónde ir según el objeto
  final Map<String, List<LatLng>> _baseDeDatosTiendas = {
    "BOTTLE": [const LatLng(-25.2850, -57.6460), const LatLng(-25.2890, -57.6490)],
    "PHONE": [const LatLng(-25.2810, -57.6350), const LatLng(-25.2820, -57.6380)],
    "CUP": [const LatLng(-25.2885, -57.6465)],
    "COMPUTER": [const LatLng(-25.2900, -57.6410)],
  };

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _laserController.dispose();
    super.dispose();
  }

  // --- LÓGICA DE NEGOCIO ---

  Future<void> _seleccionarImagen() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.camera);

    if (image != null) {
      setState(() {
        _imagenSeleccionada = image;
        _puertaAbierta = true;
      });

      Future.delayed(const Duration(milliseconds: 1200), () {
        setState(() => _escaneando = true);
        _iniciarProcesoIA(image);
      });
    }
  }

  void _configurarMapaSegunObjeto(String objeto) {
    // Limpiamos marcadores previos
    _marcadoresSimulados.clear();
    
    // Buscamos si tenemos tiendas para ese objeto, si no, usamos una por defecto
    List<LatLng> coordenadas = _baseDeDatosTiendas[objeto] ?? [const LatLng(-25.2865, -57.6470)];
    
    _centroMapa = coordenadas.first;

    for (var pos in coordenadas) {
      _marcadoresSimulados.add(
        Marker(
          point: pos,
          child: const Icon(Icons.shopping_cart, color: Colors.cyan, size: 40),
        ),
      );
    }
  }

  Future<void> _iniciarProcesoIA(XFile image) async {
    // Simulamos carga visual
    setState(() => _estadoTexto = "EXTRAYENDO VECTORES...");
    await Future.delayed(const Duration(seconds: 1));

    if (kIsWeb) {
      _objetoDetectado = "CUP"; // Simulación para pruebas web
    } else {
      final inputImage = InputImage.fromFilePath(image.path);
      final labeler = ImageLabeler(options: ImageLabelerOptions(confidenceThreshold: 0.5));
      
      try {
        final List<ImageLabel> labels = await labeler.processImage(inputImage);
        if (labels.isNotEmpty) {
          _objetoDetectado = labels.first.label.toUpperCase();
        } else {
          _objetoDetectado = "OBJETO";
        }
      } catch (e) {
        _objetoDetectado = "ERROR";
      } finally {
        labeler.close();
      }
    }

    // ACTUALIZAMOS EL MAPA ANTES DE MOSTRARLO
    _configurarMapaSegunObjeto(_objetoDetectado);

    setState(() {
      _estadoTexto = "¡$_objetoDetectado IDENTIFICADO!";
    });
    
    await Future.delayed(const Duration(seconds: 1));

    setState(() {
      _escaneando = false;
      _mostrarMapa = true;
    });
  }

  // --- INTERFAZ DE USUARIO (UI) ---

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (_mostrarMapa) _buildResultado(),
          if (_escaneando) _buildScanner(),
          if (!_mostrarMapa) _buildPuertas(),
          if (!_puertaAbierta) _buildInterfaceInicial(),
        ],
      ),
    );
  }

  Widget _buildInterfaceInicial() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.remove_red_eye_outlined, color: Colors.cyan, size: 80),
          const SizedBox(height: 10),
          const Text("VISION ARTIFICIAL", 
            style: TextStyle(color: Colors.cyan, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 4)),
          const SizedBox(height: 50),
          ElevatedButton.icon(
            icon: const Icon(Icons.center_focus_strong),
            label: const Text("ESCANEAR"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyan,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20),
            ),
            onPressed: _seleccionarImagen,
          ),
        ],
      ),
    );
  }

  Widget _buildPuertas() {
    double width = MediaQuery.of(context).size.width;
    return Stack(
      children: [
        AnimatedPositioned(
          duration: const Duration(milliseconds: 1000),
          left: _puertaAbierta ? -width / 2 : 0,
          child: _partePuerta(width / 2),
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 1000),
          right: _puertaAbierta ? -width / 2 : 0,
          child: _partePuerta(width / 2),
        ),
      ],
    );
  }

  Widget _partePuerta(double w) {
    return Container(
      width: w,
      height: MediaQuery.of(context).size.height,
      decoration: BoxDecoration(
        color: Colors.grey[900],
        border: Border.all(color: Colors.cyan.withOpacity(0.3), width: 0.5)
      ),
      child: const Center(child: Icon(Icons.qr_code_scanner, color: Colors.white10, size: 100)),
    );
  }

  Widget _buildScanner() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            children: [
              Container(
                width: 280, height: 350,
                decoration: BoxDecoration(border: Border.all(color: Colors.cyan)),
                child: kIsWeb 
                  ? Image.network(_imagenSeleccionada!.path, fit: BoxFit.cover)
                  : Image.file(File(_imagenSeleccionada!.path), fit: BoxFit.cover),
              ),
              AnimatedBuilder(
                animation: _laserController,
                builder: (context, _) => Positioned(
                  top: 350 * _laserController.value,
                  child: Container(width: 280, height: 2, color: Colors.cyan, 
                    boxShadow: [BoxShadow(color: Colors.cyan, blurRadius: 10, spreadRadius: 2)]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(_estadoTexto, style: const TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildResultado() {
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(initialCenter: _centroMapa, initialZoom: 16),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'),
            MarkerLayer(markers: _marcadoresSimulados),
          ],
        ),
        _buildPanelInferior(),
      ],
    );
  }

  Widget _buildPanelInferior() {
    return Positioned(
      bottom: 20, left: 20, right: 20,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: Colors.cyan),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("RESULTADO DEL ANÁLISIS", style: TextStyle(color: Colors.cyan[200], fontSize: 10)),
            Text(_objetoDetectado, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            const Divider(color: Colors.cyan),
            const Text("Tiendas cercanas con stock disponible marcadas.", style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 15),
            ElevatedButton(
              onPressed: () => setState(() => _puertaAbierta = _mostrarMapa = false),
              child: const Text("NUEVO ESCANEO"),
            )
          ],
        ),
      ),
    );
  }
}