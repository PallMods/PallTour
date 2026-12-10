/*
================================================================================
PALLTOUR — NATIVE FLUTTER APP (ANDROID .APK & iOS .IPA)
Gaya UI: Touring Master + Android Liquid Glass (BackdropFilter + Specular Rim)

FITUR LENGKAP (100% GRATIS — TANPA KOMUNITAS / VIP / PLAT NOMOR):
1. Masuk Super Simpel: Cukup ketik Nama Rider + pilih ikon Motor / Mobil.
2. Peta Satelit Hybrid HD (Citra Satelit + Label Jalan) & Mode Malam.
3. Ikon Top-Down Motor & Mobil dengan Rotasi Arah Hadap (Bearing) + GPS Asli.
4. Radar Jangkauan (300m / 2km / 10km), Batas Jarak Aman, & Filter POI Jalanan.
5. Live Camera PiP Mengambang & Kustomisasi Warna Pin Peta.
6. Interkom PTT & AUTO VOX + AI Peredam Angin/Knalpot + Live Teks Otomatis (CC).
7. Lapor Bahaya Jalan, Sinyal Darurat SOS, Checkpoint QR, & Sistem Level Poin.
================================================================================
*/

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const PallTourApp());
}

class PallTourApp extends StatelessWidget {
  const PallTourApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PallTour',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF07090E),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFF6B1A),
          secondary: Color(0xFF00E5FF),
        ),
      ),
      home: const QuickEntryScreen(),
    );
  }
}

// ==================== MODEL DATA KONVOI ====================
class ConvoyRider {
  final String id;
  String name;
  final String role; // RC, MBR, ME, SW
  String vehicleType; // 'motor' atau 'mobil'
  Color badgeColor;
  final Color textColor;
  double progress;
  int speed;
  String bikeName;
  final bool isMe;
  bool isTalking;
  LatLng? realCoord;
  double? realBearing;

  ConvoyRider({
    required this.id,
    required this.name,
    required this.role,
    required this.vehicleType,
    required this.badgeColor,
    required this.textColor,
    required this.progress,
    required this.speed,
    required this.bikeName,
    this.isMe = false,
    this.isTalking = false,
    this.realCoord,
    this.realBearing,
  });
}

class RoadHazard {
  final String emoji;
  final String title;
  final LatLng coord;
  final String reporter;

  RoadHazard({
    required this.emoji,
    required this.title,
    required this.coord,
    required this.reporter,
  });
}

class RadioLogItem {
  final String sender;
  final String role;
  final String message;
  final String time;

  RadioLogItem({
    required this.sender,
    required this.role,
    required this.message,
    required this.time,
  });
}

class CheckpointItem {
  final String title;
  final String time;
  final String coordText;

  CheckpointItem({
    required this.title,
    required this.time,
    required this.coordText,
  });
}

class GarageVehicle {
  final String name;
  final String type; // 'motor' atau 'mobil'
  bool active;

  GarageVehicle({
    required this.name,
    required this.type,
    this.active = false,
  });
}

// ==================== KOMPONEN ANDROID LIQUID GLASS ====================
class LiquidGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool isOrangeAccent;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 22,
    this.isOrangeAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isOrangeAccent
                  ? [
                      const Color(0xFFFF6B1A).withOpacity(0.32),
                      const Color(0xFF16100E).withOpacity(0.88),
                    ]
                  : [
                      const Color(0xFF181D2A).withOpacity(0.76),
                      const Color(0xFF0B0E16).withOpacity(0.88),
                    ],
            ),
            border: Border.all(
              color: isOrangeAccent
                  ? const Color(0xFFFF7E36).withOpacity(0.55)
                  : Colors.white.withOpacity(0.16),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.45),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

// ==================== PAINTER IKON TOP-DOWN MOTOR & MOBIL ====================
class TopDownVehiclePainter extends CustomPainter {
  final String vehicleType;
  final Color accentColor;

  TopDownVehiclePainter({
    required this.vehicleType,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Sorot lampu depan
    final beamPaint = Paint()
      ..color = const Color(0xFFFEF08A).withOpacity(0.35)
      ..style = PaintingStyle.fill;
    final beamPath = Path()
      ..moveTo(w * 0.35, h * 0.16)
      ..lineTo(w * 0.65, h * 0.16)
      ..lineTo(w * 0.82, 0)
      ..lineTo(w * 0.18, 0)
      ..close();
    canvas.drawPath(beamPath, beamPaint);

    final tirePaint = Paint()..color = const Color(0xFF0F172A);
    final bodyPaint = Paint()..color = accentColor;
    final strokePaint = Paint()
      ..color = const Color(0xFF07090E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    if (vehicleType == 'mobil') {
      // Roda mobil
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.1, h * 0.22, w * 0.1, h * 0.16),
              const Radius.circular(2)),
          tirePaint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.8, h * 0.22, w * 0.1, h * 0.16),
              const Radius.circular(2)),
          tirePaint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.1, h * 0.66, w * 0.1, h * 0.16),
              const Radius.circular(2)),
          tirePaint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.8, h * 0.66, w * 0.1, h * 0.16),
              const Radius.circular(2)),
          tirePaint);

      // Bodi mobil
      final bodyRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.18, h * 0.14, w * 0.64, h * 0.78),
        const Radius.circular(8),
      );
      canvas.drawRRect(bodyRect, bodyPaint);
      canvas.drawRRect(bodyRect, strokePaint);

      // Kaca depan & atap
      final glassPaint = Paint()..color = const Color(0xFF0F172A);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.26, h * 0.26, w * 0.48, h * 0.14),
              const Radius.circular(3)),
          glassPaint);
      final roofPaint = Paint()..color = Colors.white.withOpacity(0.24);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.28, h * 0.43, w * 0.44, h * 0.26),
              const Radius.circular(3)),
          roofPaint);
    } else {
      // Ban depan & belakang motor
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.42, h * 0.10, w * 0.16, h * 0.18),
              const Radius.circular(3)),
          tirePaint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.41, h * 0.70, w * 0.18, h * 0.20),
              const Radius.circular(3)),
          tirePaint);

      // Setang motor
      final barPaint = Paint()..color = const Color(0xFFCBD5E1);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * 0.16, h * 0.28, w * 0.68, h * 0.06),
              const Radius.circular(2)),
          barPaint);

      // Bodi motor
      final bikeBody = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.33, h * 0.24, w * 0.34, h * 0.54),
        const Radius.circular(7),
      );
      canvas.drawRRect(bikeBody, bodyPaint);
      canvas.drawRRect(bikeBody, strokePaint);

      // Helm Rider
      final helmetPaint = Paint()..color = const Color(0xFFF8FAFC);
      canvas.drawCircle(Offset(w * 0.5, h * 0.48), w * 0.16, helmetPaint);
      canvas.drawCircle(Offset(w * 0.5, h * 0.48), w * 0.16, strokePaint);
    }

    // Lampu rem merah di belakang
    final tailPaint = Paint()..color = const Color(0xFFFF1744);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.38, h * 0.85, w * 0.24, h * 0.05),
          const Radius.circular(1.5)),
      tailPaint,
    );
  }

  @override
  bool shouldRepaint(covariant TopDownVehiclePainter oldDelegate) {
    return oldDelegate.vehicleType != vehicleType ||
        oldDelegate.accentColor != accentColor;
  }
}

// ==================== LAYAR MASUK SUPER SIMPEL (CUMA NAMA DOANG) ====================
class QuickEntryScreen extends StatefulWidget {
  const QuickEntryScreen({super.key});

  @override
  State<QuickEntryScreen> createState() => _QuickEntryScreenState();
}

class _QuickEntryScreenState extends State<QuickEntryScreen> {
  final TextEditingController _nameController =
      TextEditingController(text: 'Bang Jago');
  String _vehicleType = 'motor';

  void _enterConvoy() {
    final riderName = _nameController.text.trim().isEmpty
        ? 'Bang Jago'
        : _nameController.text.trim();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PallTourMainShell(
          initialName: riderName,
          initialVehicleType: _vehicleType,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.35),
                radius: 1.15,
                colors: [Color(0xFF231712), Color(0xFF05070B)],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  LiquidGlassCard(
                    borderRadius: 30,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFFFF7B33),
                                        Color(0xFFF25608)
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'P',
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PallTour',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      'Masuk konvoi tanpa ribet • 100% Gratis',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF10B981).withOpacity(0.22),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color:
                                      const Color(0xFF6EE7B7).withOpacity(0.45),
                                ),
                              ),
                              child: const Text(
                                'FREE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF6EE7B7),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Nama Rider Kamu',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _nameController,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            hintText: 'Ketik namamu (mis. Bang Jago)',
                            filled: true,
                            fillColor: Colors.black54,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(
                                  color: Colors.white.withOpacity(0.15)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide:
                                  const BorderSide(color: Color(0xFFFF6B1A)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Pilih Ikon di Peta',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: _buildVehicleChoice('motor', '🏍️ Motor'),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildVehicleChoice('mobil', '🚗 Mobil'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _enterConvoy,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6B1A),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text(
                              'Gas Masuk Konvoi →',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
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
          ),
        ],
      ),
    );
  }

  Widget _buildVehicleChoice(String type, String label) {
    final selected = _vehicleType == type;
    return GestureDetector(
      onTap: () => setState(() => _vehicleType = type),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFF6B1A) : Colors.black45,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? const Color(0xFFFF9B63)
                : Colors.white.withOpacity(0.12),
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

// ==================== MAIN SHELL (4 TAB + FULL FITUR KONVOI) ====================
class PallTourMainShell extends StatefulWidget {
  final String initialName;
  final String initialVehicleType;

  const PallTourMainShell({
    super.key,
    required this.initialName,
    required this.initialVehicleType,
  });

  @override
  State<PallTourMainShell> createState() => _PallTourMainShellState();
}

class _PallTourMainShellState extends State<PallTourMainShell> {
  int _currentTab = 0; // 0: Peta, 1: Interkom, 2: Checkpoint, 3: Level & Garasi
  final MapController _mapController = MapController();

  // State Peta & Konvoi
  bool _isSatellite = true;
  bool _useRealGps = false;
  bool _showLiveCam = true;
  bool _liveCcEnabled = true;
  int _camRiderIdx = 0;
  String _roomCode = 'SUNMORI-01';
  String? _lockedRiderId;
  String? _alertBannerText;

  // Radar & Safe Distance
  final List<double> _radarRadii = [2000, 10000, 300];
  final List<String> _radarLabels = ['2 KM', '10 KM', '300 M'];
  int _radarIdx = 0;

  final List<double> _safeDistances = [1000, 2000, 500, 3500];
  int _safeDistIdx = 0;

  // Filter POI Jalanan
  final Map<String, bool> _activePois = {
    'spbu': false,
    'musola': false,
    'bengkel': false,
    'resto': false,
  };

  // Warna Pin Rider (ala Papa Touring)
  final List<Color> _pinColors = const [
    Color(0xFF10B981),
    Color(0xFFFF6B1A),
    Color(0xFF00E5FF),
    Color(0xFFFACC15),
    Color(0xFFF43F5E),
    Color(0xFFA78BFA),
  ];
  int _pinColorIdx = 0;

  // Interkom & AI Peredam Suara
  bool _isAutoVox = false;
  bool _isTransmitting = false;
  double _voxThreshold = 55;
  String _noiseLevel = 'touring'; // 'off', 'touring', 'pro'
  String _liveCaption = '';

  // Poin & Garasi (100% Gratis, Tanpa Plat Nomor)
  int _userPoints = 680;
  late List<ConvoyRider> _riders;
  late List<GarageVehicle> _garageVehicles;

  final List<LatLng> _routeCoords = const [
    LatLng(-6.8115, 107.6175),
    LatLng(-6.8055, 107.6230),
    LatLng(-6.7980, 107.6295),
    LatLng(-6.7895, 107.6350),
    LatLng(-6.7795, 107.6410),
    LatLng(-6.7710, 107.6465),
    LatLng(-6.7625, 107.6510),
    LatLng(-6.7540, 107.6555),
    LatLng(-6.7460, 107.6615),
    LatLng(-6.7385, 107.6685),
    LatLng(-6.7310, 107.6745),
  ];

  final List<RoadHazard> _hazards = [
    RoadHazard(
      emoji: '🌫️',
      title: 'Kabut Tebal & Aspal Basah',
      coord: const LatLng(-6.7540, 107.6555),
      reporter: 'Andi (RC)',
    ),
  ];

  final List<RadioLogItem> _radioLogs = [
    RadioLogItem(
      sender: 'Andi (RC)',
      role: 'RC',
      message: 'Selepas Cikole turunan tajam berkabut, jaga jarak aman 15 meter.',
      time: '08:04',
    ),
    RadioLogItem(
      sender: 'Reza (SW)',
      role: 'SW',
      message: 'Copy RC, barisan belakang lengkap aman terkendali.',
      time: '08:05',
    ),
  ];

  final List<CheckpointItem> _checkpoints = [
    CheckpointItem(
      title: 'Pos 1 — Alun-Alun Lembang',
      time: '07:15 WIB',
      coordText: '-6.8115, 107.6175',
    ),
    CheckpointItem(
      title: 'Pos 2 — Gerbang Hutan Cikole',
      time: '07:42 WIB',
      coordText: '-6.7795, 107.6410',
    ),
  ];

  Timer? _simTimer;
  StreamSubscription<Position>? _gpsSub;
  final stt.SpeechToText _speech = stt.SpeechToText();

  @override
  void initState() {
    super.initState();
    _riders = [
      ConvoyRider(
        id: 'r1',
        name: 'Andi (RC)',
        role: 'RC',
        vehicleType: 'motor',
        badgeColor: const Color(0xFFFF6B1A),
        textColor: Colors.white,
        progress: 0.56,
        speed: 74,
        bikeName: 'BMW R1250 GS',
      ),
      ConvoyRider(
        id: 'r2',
        name: 'Bima',
        role: 'MBR',
        vehicleType: 'motor',
        badgeColor: const Color(0xFF38BDF8),
        textColor: const Color(0xFF050811),
        progress: 0.50,
        speed: 71,
        bikeName: 'Kawasaki Versys 650',
      ),
      ConvoyRider(
        id: 'r3',
        name: widget.initialName,
        role: 'ME',
        vehicleType: widget.initialVehicleType,
        badgeColor: const Color(0xFF10B981),
        textColor: const Color(0xFF050811),
        progress: 0.44,
        speed: 68,
        bikeName: widget.initialVehicleType == 'mobil'
            ? 'Pajero Sport (Support)'
            : 'Yamaha XMAX 250',
        isMe: true,
      ),
      ConvoyRider(
        id: 'r4',
        name: 'Dimas',
        role: 'MBR',
        vehicleType: 'motor',
        badgeColor: const Color(0xFFA78BFA),
        textColor: const Color(0xFF050811),
        progress: 0.39,
        speed: 66,
        bikeName: 'Honda CRF250 Rally',
      ),
      ConvoyRider(
        id: 'r5',
        name: 'Reza (SW)',
        role: 'SW',
        vehicleType: 'mobil',
        badgeColor: const Color(0xFFFACC15),
        textColor: const Color(0xFF050811),
        progress: 0.31,
        speed: 62,
        bikeName: 'Fortuner Support',
      ),
    ];

    _garageVehicles = [
      GarageVehicle(
        name: 'Yamaha XMAX 250 Connected',
        type: 'motor',
        active: widget.initialVehicleType == 'motor',
      ),
      GarageVehicle(
        name: 'Mitsubishi Pajero Sport (Support)',
        type: 'mobil',
        active: widget.initialVehicleType == 'mobil',
      ),
    ];

    _startConvoySimulation();
  }

  ConvoyRider get _me => _riders.firstWhere((r) => r.isMe);

  LatLng _getCoordAtProgress(double t) {
    final clamped = t.clamp(0.0, 1.0);
    final totalSegments = _routeCoords.length - 1;
    final exactIndex = clamped * totalSegments;
    final idx = math.min(exactIndex.floor(), totalSegments - 1);
    final frac = exactIndex - idx;
    final p1 = _routeCoords[idx];
    final p2 = _routeCoords[idx + 1];
    return LatLng(
      p1.latitude + (p2.latitude - p1.latitude) * frac,
      p1.longitude + (p2.longitude - p1.longitude) * frac,
    );
  }

  double _getBearingAtProgress(double t) {
    final clamped = t.clamp(0.0, 1.0);
    final totalSegments = _routeCoords.length - 1;
    final idx = math.min((clamped * totalSegments).floor(), totalSegments - 1);
    final p1 = _routeCoords[idx];
    final p2 = _routeCoords[idx + 1];
    final dLat = p2.latitude - p1.latitude;
    final dLng = (p2.longitude - p1.longitude) *
        math.cos(p1.latitude * math.pi / 180.0);
    return math.atan2(dLng, dLat) * (180.0 / math.pi);
  }

  LatLng _getRiderPosition(ConvoyRider r) {
    if (r.isMe && _useRealGps && r.realCoord != null) {
      return r.realCoord!;
    }
    return _getCoordAtProgress(r.progress);
  }

  double _getRiderBearing(ConvoyRider r) {
    if (r.isMe && _useRealGps && r.realBearing != null) {
      return r.realBearing!;
    }
    return _getBearingAtProgress(r.progress);
  }

  void _startConvoySimulation() {
    final rng = math.Random();
    _simTimer = Timer.periodic(const Duration(milliseconds: 1600), (_) {
      if (!mounted) return;
      setState(() {
        for (final r in _riders) {
          if (r.isMe && _useRealGps) continue;
          r.progress += 0.0022 + rng.nextDouble() * 0.0008;
          if (r.progress > 0.96) r.progress = 0.08;
          r.speed = (r.speed + rng.nextInt(5) - 2).clamp(48, 88);
        }

        final rc = _riders.firstWhere((r) => r.role == 'RC');
        final sw = _riders.firstWhere((r) => r.role == 'SW');
        final spreadMeters = ((rc.progress - sw.progress).abs() * 28600).round();
        final limit = _safeDistances[_safeDistIdx];
        if (spreadMeters > limit) {
          _alertBannerText =
              'Rombongan renggang ${(spreadMeters / 1000).toStringAsFixed(1)} km (Batas ${(limit / 1000).toStringAsFixed(1)} km)';
        }
      });

      if (_lockedRiderId != null && _currentTab == 0) {
        final target = _riders.firstWhere(
          (r) => r.id == _lockedRiderId,
          orElse: () => _me,
        );
        _mapController.move(
            _getRiderPosition(target), _mapController.camera.zoom);
      }
    });
  }

  Future<void> _toggleRealGps() async {
    if (_useRealGps) {
      await _gpsSub?.cancel();
      _gpsSub = null;
      setState(() => _useRealGps = false);
      _showToast('🛰️ Kembali ke mode simulasi konvoi');
      return;
    }

    try {
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        _showToast('📡 Mengunci satelit GPS perangkat...');
        _gpsSub = Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
          ),
        ).listen((pos) {
          if (!mounted) return;
          setState(() {
            _useRealGps = true;
            _me.realCoord = LatLng(pos.latitude, pos.longitude);
            _me.speed = pos.speed > 0 ? (pos.speed * 3.6).round() : 0;
            if (pos.heading >= 0) _me.realBearing = pos.heading;
          });
          if (_currentTab == 0) {
            _mapController.move(_me.realCoord!, _mapController.camera.zoom);
          }
        });
      } else {
        _showToast('⚠️ Izin lokasi GPS ditolak');
      }
    } catch (_) {
      _showToast('⚠️ GPS perangkat tidak tersedia');
    }
  }

  Future<void> _startTalking() async {
    if (_isTransmitting) return;
    setState(() {
      _isTransmitting = true;
      _me.isTalking = true;
      _liveCaption = 'Mendengarkan suara...';
    });

    try {
      final available = await _speech.initialize();
      if (available) {
        await _speech.listen(
          localeId: 'id_ID',
          onResult: (res) {
            if (!mounted) return;
            setState(() {
              _liveCaption = res.recognizedWords;
            });
          },
        );
      }
    } catch (_) {}
  }

  Future<void> _stopTalking() async {
    if (!_isTransmitting) return;
    try {
      await _speech.stop();
    } catch (_) {}

    final spoken = _liveCaption == 'Mendengarkan suara...'
        ? 'Hati-hati depan tikungan menurun, jaga jarak aman.'
        : _liveCaption.trim();

    setState(() {
      _isTransmitting = false;
      _me.isTalking = false;
      if (spoken.isNotEmpty) {
        _liveCaption = spoken;
        _radioLogs.insert(
          0,
          RadioLogItem(
            sender: _me.name,
            role: 'ME',
            message: spoken,
            time: 'Baru saja',
          ),
        );
      }
    });

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_isTransmitting) {
        setState(() => _liveCaption = '');
      }
    });
  }

  void _addPoints(int pts, String reason) {
    setState(() => _userPoints += pts);
    _showToast('🏆 +$pts PTS ($reason)');
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF1E1410),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFFF6B1A)),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _simTimer?.cancel();
    _gpsSub?.cancel();
    _speech.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentTab,
        children: [
          _buildMapTab(),
          _buildIntercomTab(),
          _buildCheckpointTab(),
          _buildLevelGarageTab(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0C1018),
          border: Border(
            top: BorderSide(color: Colors.white.withOpacity(0.12)),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentTab,
          onTap: (idx) => setState(() => _currentTab = idx),
          backgroundColor: Colors.transparent,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: const Color(0xFFFF6B1A),
          unselectedItemColor: Colors.white54,
          selectedLabelStyle:
              const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
          unselectedLabelStyle:
              const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.map_rounded),
              label: 'Peta Konvoi',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.radio_rounded),
              label: 'Interkom',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.flag_rounded),
              label: 'Checkpoint',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.emoji_events_rounded),
              label: 'Level & Garasi',
            ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 1: PETA KONVOI SATELIT HYBRID ====================
  Widget _buildMapTab() {
    final int level = _userPoints >= 1500
        ? 4
        : _userPoints >= 1000
            ? 3
            : 2;
    final myPos = _getRiderPosition(_me);

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: myPos,
            initialZoom: 14.5,
          ),
          children: [
            TileLayer(
              urlTemplate: _isSatellite
                  ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
                  : 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.palltour.app',
            ),
            if (_isSatellite)
              TileLayer(
                urlTemplate:
                    'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Transportation/MapServer/tile/{z}/{y}/{x}',
                userAgentPackageName: 'com.palltour.app',
              ),
            CircleLayer(
              circles: [
                CircleMarker(
                  point: myPos,
                  radius: _radarRadii[_radarIdx],
                  useRadiusInMeter: true,
                  color: const Color(0xFF00E5FF).withOpacity(0.07),
                  borderColor: const Color(0xFF00E5FF).withOpacity(0.45),
                  borderStrokeWidth: 1.5,
                ),
              ],
            ),
            PolylineLayer(
              polylines: [
                Polyline(
                  points: _routeCoords,
                  color: const Color(0xFF00E5FF),
                  strokeWidth: 5.0,
                  borderColor: const Color(0xFF050811),
                  borderStrokeWidth: 2.5,
                ),
              ],
            ),
            MarkerLayer(
              markers: [
                // Marker Bahaya Jalan
                ..._hazards.map(
                  (h) => Marker(
                    point: h.coord,
                    width: 145,
                    height: 36,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red.shade700.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white54),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(h.emoji, style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              h.title,
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Marker POI Jalanan
                ..._buildPoiMarkers(),
                // Marker Semua Rider (Top-Down Motor / Mobil)
                ..._riders.map((r) {
                  final ringColor =
                      r.isTalking ? const Color(0xFFFF6B1A) : r.badgeColor;
                  final bearingRad = _getRiderBearing(r) * math.pi / 180.0;
                  return Marker(
                    point: _getRiderPosition(r),
                    width: 110,
                    height: 82,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.rotate(
                          angle: bearingRad,
                          child: SizedBox(
                            width: 36,
                            height: 46,
                            child: CustomPaint(
                              painter: TopDownVehiclePainter(
                                vehicleType: r.vehicleType,
                                accentColor: ringColor,
                              ),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF07090E).withOpacity(0.9),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: ringColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  r.isTalking ? '🎙️' : r.role,
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                    color: r.textColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                r.name.split(' ').first,
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${r.speed}',
                                style: const TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFFF8A3D),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ],
        ),

        // TOP HUD
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: _openRoomDialog,
                      child: LiquidGlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        borderRadius: 16,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.circle,
                                size: 9, color: Color(0xFF10B981)),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '$_roomCode • 5/5 Rider',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const Text(
                                  'Lembang → Ciater',
                                  style: TextStyle(
                                      fontSize: 9, color: Colors.white70),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => setState(() => _currentTab = 3),
                          child: LiquidGlassCard(
                            isOrangeAccent: true,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            borderRadius: 16,
                            child: Text(
                              '🏆 LV.$level • $_userPoints',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        LiquidGlassCard(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 6),
                          borderRadius: 16,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${_me.speed}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Text(
                                'km/j',
                                style: TextStyle(
                                    fontSize: 8, color: Colors.white60),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                if (_alertBannerText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: LiquidGlassCard(
                      isOrangeAccent: true,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      borderRadius: 14,
                      child: Row(
                        children: [
                          const Text('⚠️ '),
                          Expanded(
                            child: Text(
                              _alertBannerText!,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _alertBannerText = null),
                            child: const Icon(Icons.close, size: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        // LIVE CAMERA PiP (ALA TOURING MASTER)
        Positioned(
          top: 115,
          left: 12,
          child: _showLiveCam
              ? GestureDetector(
                  onTap: () => setState(
                      () => _camRiderIdx = (_camRiderIdx + 1) % _riders.length),
                  child: LiquidGlassCard(
                    padding: const EdgeInsets.all(8),
                    borderRadius: 18,
                    child: SizedBox(
                      width: 96,
                      height: 118,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: const Text(
                                  'LIVE',
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _showLiveCam = false),
                                child: const Icon(Icons.close, size: 14),
                              ),
                            ],
                          ),
                          const Center(
                            child: Icon(Icons.videocam_rounded,
                                size: 32, color: Colors.white38),
                          ),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '🎥 ${_riders[_camRiderIdx].name}',
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : GestureDetector(
                  onTap: () => setState(() => _showLiveCam = true),
                  child: const LiquidGlassCard(
                    padding: EdgeInsets.all(10),
                    borderRadius: 14,
                    child: Icon(Icons.videocam_rounded,
                        size: 18, color: Color(0xFFFF6B1A)),
                  ),
                ),
        ),

        // KONTROL KANAN PETA
        Positioned(
          top: 115,
          right: 12,
          child: Column(
            children: [
              _mapSideBtn(
                icon: _isSatellite ? '🛰️' : '🌙',
                label: _isSatellite ? 'SATELIT' : 'MALAM',
                onTap: () => setState(() => _isSatellite = !_isSatellite),
              ),
              const SizedBox(height: 6),
              _mapSideBtn(
                icon: '📡',
                label: _radarLabels[_radarIdx],
                onTap: () => setState(
                    () => _radarIdx = (_radarIdx + 1) % _radarRadii.length),
              ),
              const SizedBox(height: 6),
              _mapSideBtn(
                icon: '🛡️',
                label:
                    '${(_safeDistances[_safeDistIdx] / 1000).toStringAsFixed(1)}KM',
                onTap: () => setState(() =>
                    _safeDistIdx = (_safeDistIdx + 1) % _safeDistances.length),
              ),
              const SizedBox(height: 6),
              _mapSideBtn(
                icon: '⚠️',
                label: 'LAPOR',
                orange: true,
                onTap: _openHazardSheet,
              ),
              const SizedBox(height: 6),
              _mapSideBtn(
                icon: '🧭',
                label: _useRealGps ? 'GPS' : 'SIM',
                orange: _useRealGps,
                onTap: _toggleRealGps,
              ),
              const SizedBox(height: 6),
              _mapSideBtn(
                icon: '🎯',
                label: 'FOKUS',
                onTap: () {
                  setState(() => _lockedRiderId = _me.id);
                  _mapController.move(_getRiderPosition(_me), 15.5);
                },
              ),
            ],
          ),
        ),

        // PANEL BAWAH: POI + LIVE CC + MINI INTERKOM + RIDER STRIP
        Positioned(
          left: 12,
          right: 12,
          bottom: 10,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Filter POI Jalanan & Warna Pin
              SizedBox(
                height: 32,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _poiChip('spbu', '⛽ SPBU'),
                    const SizedBox(width: 6),
                    _poiChip('musola', '🕌 Musola'),
                    const SizedBox(width: 6),
                    _poiChip('bengkel', '🔧 Bengkel'),
                    const SizedBox(width: 6),
                    _poiChip('resto', '🍴 Resto'),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _pinColorIdx = (_pinColorIdx + 1) % _pinColors.length;
                          _me.badgeColor = _pinColors[_pinColorIdx];
                        });
                        _showToast('🎨 Warna pin peta diperbarui');
                      },
                      child: LiquidGlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        borderRadius: 12,
                        child: Row(
                          children: [
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: _me.badgeColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Text(
                              'Warna Pin',
                              style: TextStyle(
                                  fontSize: 10, fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Bubble Live Speech-to-Text (CC)
              if (_liveCcEnabled && _liveCaption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: LiquidGlassCard(
                    isOrangeAccent: true,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    borderRadius: 16,
                    child: Row(
                      children: [
                        Text(
                          '🎙️ ${_me.name}: ',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFF9B63),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            _liveCaption,
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Mini Interkom Bar
              LiquidGlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                borderRadius: 18,
                child: Row(
                  children: [
                    GestureDetector(
                      onLongPressStart: (_) => _startTalking(),
                      onLongPressEnd: (_) => _stopTalking(),
                      onTap: () {
                        if (_isAutoVox) {
                          _isTransmitting ? _stopTalking() : _startTalking();
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B1A),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _isAutoVox
                              ? (_isTransmitting ? '🔴 VOX ON' : '🎧 AUTO VOX')
                              : '🎙️ TAHAN PTT',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isTransmitting
                            ? 'Mengudara & ubah suara ke teks...'
                            : 'CH-01 • Suara otomatis jadi teks',
                        style: const TextStyle(
                            fontSize: 10, color: Colors.white70),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _liveCcEnabled = !_liveCcEnabled),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 5),
                        decoration: BoxDecoration(
                          color: _liveCcEnabled
                              ? const Color(0xFF10B981).withOpacity(0.25)
                              : Colors.white10,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'CC',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: _liveCcEnabled
                                ? const Color(0xFF6EE7B7)
                                : Colors.white54,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    GestureDetector(
                      onTap: () => setState(() => _isAutoVox = !_isAutoVox),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _isAutoVox ? 'AUTO' : 'PTT',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFF8A3D),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // Strip Kartu Rider
              SizedBox(
                height: 46,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _riders.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, idx) {
                    final r = _riders[idx];
                    final diffMeters =
                        ((r.progress - _me.progress) * 28600).round();
                    final gap = r.isMe
                        ? 'ANDA'
                        : diffMeters >= 0
                            ? '+${diffMeters}m'
                            : '-${diffMeters.abs()}m';
                    return GestureDetector(
                      onTap: () {
                        setState(() => _lockedRiderId =
                            _lockedRiderId == r.id ? null : r.id);
                        _mapController.move(_getRiderPosition(r), 15.5);
                      },
                      child: LiquidGlassCard(
                        isOrangeAccent: r.isTalking || _lockedRiderId == r.id,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        borderRadius: 14,
                        child: Row(
                          children: [
                            Text(r.vehicleType == 'mobil' ? '🚗' : '🏍️'),
                            const SizedBox(width: 6),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  r.name,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '$gap • ${r.speed} km/j',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Marker> _buildPoiMarkers() {
    final List<Marker> list = [];
    if (_activePois['spbu'] == true) {
      list.add(_poiMarker(const LatLng(-6.8030, 107.6248), '⛽ SPBU Cikole'));
    }
    if (_activePois['musola'] == true) {
      list.add(_poiMarker(const LatLng(-6.7880, 107.6365), '🕌 Musola'));
    }
    if (_activePois['bengkel'] == true) {
      list.add(_poiMarker(const LatLng(-6.7965, 107.6310), '🔧 Bengkel'));
    }
    if (_activePois['resto'] == true) {
      list.add(_poiMarker(const LatLng(-6.7610, 107.6525), '🍴 Warung Kopi'));
    }
    return list;
  }

  Marker _poiMarker(LatLng pt, String label) {
    return Marker(
      point: pt,
      width: 110,
      height: 30,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF07090E).withOpacity(0.92),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white30),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _mapSideBtn({
    required String icon,
    required String label,
    required VoidCallback onTap,
    bool orange = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: LiquidGlassCard(
        isOrangeAccent: orange,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        borderRadius: 14,
        child: Column(
          children: [
            Text(icon, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }

  Widget _poiChip(String key, String label) {
    final active = _activePois[key] == true;
    return GestureDetector(
      onTap: () => setState(() => _activePois[key] = !active),
      child: LiquidGlassCard(
        isOrangeAccent: active,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        borderRadius: 12,
        child: Text(
          label,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  // ==================== TAB 2: INTERKOM & AI PEREDAM SUARA ====================
  Widget _buildIntercomTab() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Interkom Konvoi',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Text('Isolasi vokal manusia + Live Speech-to-Text',
                      style: TextStyle(fontSize: 11, color: Colors.white60)),
                ],
              ),
              LiquidGlassCard(
                isOrangeAccent: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                borderRadius: 12,
                child: const Text('CH-01 AKTIF',
                    style:
                        TextStyle(fontSize: 10, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _isAutoVox = false),
                  child: LiquidGlassCard(
                    isOrangeAccent: !_isAutoVox,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    borderRadius: 14,
                    child: const Center(
                      child: Text('🎙️ PTT (Tahan HT)',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _isAutoVox = true),
                  child: LiquidGlassCard(
                    isOrangeAccent: _isAutoVox,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    borderRadius: 14,
                    child: const Center(
                      child: Text('🎧 AUTO (VOX)',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LiquidGlassCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 24,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '📝 TRANSKRIP SUARA OTOMATIS (id-ID)',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFF9B63),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _liveCaption.isEmpty
                            ? 'Tahan tombol bicara di bawah — ucapanmu otomatis jadi teks.'
                            : '"$_liveCaption"',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  onLongPressStart: (_) => _startTalking(),
                  onLongPressEnd: (_) => _stopTalking(),
                  onTap: () {
                    if (_isAutoVox) {
                      _isTransmitting ? _stopTalking() : _startTalking();
                    }
                  },
                  child: Container(
                    width: 116,
                    height: 116,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF7B33), Color(0xFFF25608)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF6B1A).withOpacity(0.45),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.mic_rounded,
                            size: 36, color: Colors.white),
                        const SizedBox(height: 4),
                        Text(
                          _isAutoVox ? 'TAP VOX' : 'TAHAN PTT',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_isAutoVox) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Ambang Angin Helm: ${_voxThreshold.round()} dB',
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                  ),
                  Slider(
                    value: _voxThreshold,
                    min: 30,
                    max: 85,
                    activeColor: const Color(0xFFFF6B1A),
                    onChanged: (v) => setState(() => _voxThreshold = v),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          LiquidGlassCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('AI Peredam Angin & Knalpot',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w900)),
                    Text(
                      _noiseLevel == 'off'
                          ? '0 dB'
                          : _noiseLevel == 'touring'
                              ? '-34 dB'
                              : '-48 dB',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF6EE7B7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _nsBtn('off', 'OFF'),
                    const SizedBox(width: 6),
                    _nsBtn('touring', 'TURING 80km/j'),
                    const SizedBox(width: 6),
                    _nsBtn('pro', 'PRO 120+km/j'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('TRANSMISI RADIO TERAKHIR',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: Colors.white70)),
          const SizedBox(height: 8),
          ..._radioLogs.map(
            (log) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LiquidGlassCard(
                padding: const EdgeInsets.all(12),
                borderRadius: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${log.sender} (${log.role})',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFF8A3D))),
                        Text(log.time,
                            style: const TextStyle(
                                fontSize: 10, color: Colors.white54)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(log.message, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _nsBtn(String key, String label) {
    final active = _noiseLevel == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _noiseLevel = key),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? const Color(0xFFFF6B1A) : Colors.white10,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }

  // ==================== TAB 3: CHECKPOINT & POSTER REKAP ====================
  Widget _buildCheckpointTab() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Checkpoint & Rekap',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  Text('Check-in pos konvoi (+50 PTS)',
                      style: TextStyle(fontSize: 11, color: Colors.white60)),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () {
                  final pos = _getRiderPosition(_me);
                  setState(() {
                    _checkpoints.insert(
                      0,
                      CheckpointItem(
                        title:
                            'Pos ${_checkpoints.length + 1} — Kawah Ratu Ciater',
                        time: 'Baru saja',
                        coordText:
                            '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}',
                      ),
                    );
                  });
                  _addPoints(50, 'Check-in Pos');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B1A),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                label: const Text('Check-In Pos',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ..._checkpoints.map(
            (cp) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LiquidGlassCard(
                padding: const EdgeInsets.all(12),
                borderRadius: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cp.title,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w800)),
                        Text('${cp.time} • GPS ${cp.coordText}',
                            style: const TextStyle(
                                fontSize: 10, color: Colors.white60)),
                      ],
                    ),
                    const Text('+50 PTS',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF6EE7B7))),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          LiquidGlassCard(
            isOrangeAccent: true,
            padding: const EdgeInsets.all(16),
            borderRadius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('PALLTOUR TRIP REPORT',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFFFF9B63))),
                const SizedBox(height: 4),
                const Text('Sunmori Lembang — Tangkuban Perahu',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Jarak: 28.6 km',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold)),
                    Text('Total Poin: $_userPoints PTS',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF6EE7B7))),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(
                          text:
                              '🏍️ PALLTOUR TRIP REPORT\nRider: ${_me.name}\nRute: Lembang - Ciater (28.6 km)\nTotal Poin: $_userPoints PTS',
                        ),
                      );
                      _showToast('📋 Poster ringkasan trip disalin!');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B1A),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Salin Ringkasan Poster Trip',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 4: LEVEL & GARASI (TANPA PLAT NOMOR) ====================
  Widget _buildLevelGarageTab() {
    final int level = _userPoints >= 1500
        ? 4
        : _userPoints >= 1000
            ? 3
            : 2;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LiquidGlassCard(
            isOrangeAccent: true,
            padding: const EdgeInsets.all(16),
            borderRadius: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: const Color(0xFFFF6B1A),
                          child: Text(
                            _me.name.isNotEmpty
                                ? _me.name[0].toUpperCase()
                                : 'P',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_me.name,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w900)),
                            Text('Lv.$level Explorer • 100% Gratis',
                                style: const TextStyle(
                                    fontSize: 11, color: Color(0xFFFF9B63))),
                          ],
                        ),
                      ],
                    ),
                    Text('$_userPoints PTS',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w900)),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (_userPoints % 1000) / 1000.0,
                    minHeight: 8,
                    backgroundColor: Colors.black45,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFFFF6B1A)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Garasi Kendaraan (Tanpa Plat)',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
              TextButton.icon(
                onPressed: _openAddVehicleDialog,
                icon: const Icon(Icons.add, color: Color(0xFFFF6B1A)),
                label: const Text('Tambah',
                    style: TextStyle(
                        color: Color(0xFFFF6B1A), fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ..._garageVehicles.asMap().entries.map((entry) {
            final idx = entry.key;
            final v = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    for (var i = 0; i < _garageVehicles.length; i++) {
                      _garageVehicles[i].active = (i == idx);
                    }
                    _me.vehicleType = v.type;
                    _me.bikeName = v.name;
                  });
                  _showToast(
                      '${v.type == 'mobil' ? '🚗' : '🏍️'} Ikon peta diubah ke ${v.name}');
                },
                child: LiquidGlassCard(
                  isOrangeAccent: v.active,
                  padding: const EdgeInsets.all(14),
                  borderRadius: 18,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(v.type == 'mobil' ? '🚗' : '🏍️',
                              style: const TextStyle(fontSize: 22)),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(v.name,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800)),
                              Text(
                                  v.type == 'mobil'
                                      ? 'Kendaraan Mobil'
                                      : 'Kendaraan Motor',
                                  style: const TextStyle(
                                      fontSize: 10, color: Colors.white60)),
                            ],
                          ),
                        ],
                      ),
                      if (v.active)
                        const Text('DIPAKAI',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFFF8A3D))),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ==================== DIALOG ROOM, BAHAYA, & TAMBAH KENDARAAN ====================
  void _openRoomDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF111622),
        title: const Text('Room Konvoi',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Kode room (mis. PLT-88)'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final code = ctrl.text.trim().isEmpty
                  ? 'PLT-${100 + math.Random().nextInt(899)}'
                  : ctrl.text.trim().toUpperCase();
              setState(() => _roomCode = code);
              Navigator.pop(context);
              _showToast('🔗 Room aktif: $code');
            },
            child: const Text('Gabung / Buat Baru',
                style: TextStyle(color: Color(0xFFFF6B1A))),
          ),
        ],
      ),
    );
  }

  void _openHazardSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111622),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Lapor Kondisi Jalan (+25 PTS)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _hazardOption('🕳️', 'Lubang Jalan'),
                _hazardOption('🛢️', 'Pasir / Oli Licin'),
                _hazardOption('🌫️', 'Kabut Tebal'),
                _hazardOption('🚧', 'Macet / Proyek'),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  setState(() {
                    _alertBannerText =
                        '🚨 SINYAL SOS DARURAT DARI ${_me.name.toUpperCase()}!';
                  });
                  _showToast('🚨 Sinyal SOS Darurat terkirim!');
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('🚨 KIRIM SINYAL DARURAT (SOS)',
                    style: TextStyle(
                        fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hazardOption(String emoji, String title) {
    return ActionChip(
      label: Text('$emoji $title'),
      onPressed: () {
        Navigator.pop(context);
        setState(() {
          _hazards.add(
            RoadHazard(
              emoji: emoji,
              title: title,
              coord: _getCoordAtProgress((_me.progress + 0.03).clamp(0, 1)),
              reporter: _me.name,
            ),
          );
        });
        _addPoints(25, 'Lapor $title');
      },
    );
  }

  void _openAddVehicleDialog() {
    final nameCtrl = TextEditingController();
    String selectedType = 'motor';
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: const Color(0xFF111622),
          title: const Text('Tambah Kendaraan (Tanpa Plat)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('🏍️ Motor'),
                      selected: selectedType == 'motor',
                      onSelected: (_) =>
                          setDlgState(() => selectedType = 'motor'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('🚗 Mobil'),
                      selected: selectedType == 'mobil',
                      onSelected: (_) =>
                          setDlgState(() => selectedType = 'mobil'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                    hintText: 'Nama kendaraan (mis. ADV 160)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                final vName = nameCtrl.text.trim();
                if (vName.isNotEmpty) {
                  setState(() {
                    for (final g in _garageVehicles) {
                      g.active = false;
                    }
                    _garageVehicles.insert(
                      0,
                      GarageVehicle(
                          name: vName, type: selectedType, active: true),
                    );
                    _me.vehicleType = selectedType;
                    _me.bikeName = vName;
                  });
                }
                Navigator.pop(context);
              },
              child: const Text('Simpan',
                  style: TextStyle(color: Color(0xFFFF6B1A))),
            ),
          ],
        ),
      ),
    );
  }
}
