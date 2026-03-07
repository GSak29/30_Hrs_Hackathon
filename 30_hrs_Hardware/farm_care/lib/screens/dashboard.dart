import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../widgets/glass_panel.dart';
import '../services/translation_service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final DatabaseReference _rtdb = FirebaseDatabase.instance.ref();

  Map<String, dynamic> sensorData = {
    'moisture1': 0,
    'moisture2': 0,
    'rainDetection': 'No Rain',
    'waterLevel': 0.0,
    'location': 'Loading...',
    'altitude': 0.0,
  };

  Map<String, dynamic> weatherData = {
    'temp': 0,
    'humidity': 0,
    'rainProb': 0,
    'windSpeed': 0,
  };

  Map<String, dynamic> decision = {
    'status': 'OK',
    'message': 'Awaiting sensor telemetry...',
  };

  Map<String, dynamic> systemData = {
    'waterUsed': 0,
    'motorStatus': 'OFF',
    'motorMode': 'Awaiting',
    'flowLevel': 'Idle',
  };

  double _waterSourceLevel = 100.0;
  String _waterSourceStatus = 'Checking...';

  bool _isAutoLocation = true;
  bool _showManualInputs = false;
  final TextEditingController _latController = TextEditingController();
  final TextEditingController _lonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchLocation();
    _listenToLiveData();
    _listenToControl();
  }

  @override
  void dispose() {
    _latController.dispose();
    _lonController.dispose();
    super.dispose();
  }


  Future<void> _fetchLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please enable location services for accurate weather and soil data.',
              ),
              duration: Duration(seconds: 4),
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      if (permission == LocationPermission.deniedForever) return;

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      _rtdb.child('config/location').set({
        'lat': position.latitude,
        'lon': position.longitude,
        'altitude': position.altitude,
        'updatedAt': ServerValue.timestamp,
      });

      if (mounted) {
        setState(() {
          sensorData['altitude'] = position.altitude;
        });
      }

      await _fetchWeatherData(position.latitude, position.longitude);
    } catch (e) {
      debugPrint("Geolocation fetch error: $e");
    }
  }

  Future<void> _fetchWeatherData(double lat, double lon) async {
    final apiKey =
        dotenv.env['WEATHER_API'] ?? "057a4ae1107a08b889e7517cb64d6b9c";
    final url =
        "https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$apiKey&units=metric";
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          setState(() {
            weatherData = {
              'temp': (data['main']['temp']).round(),
              'humidity': data['main']['humidity'],
              'rainProb': data['clouds']?['all'] ?? 0,
              'windSpeed': (data['wind']['speed'] * 3.6).round(),
              'lat': lat,
              'lon': lon,
              'locationName': data['name'] ?? 'Unknown',
            };
          });
        }
      }
    } catch (e) {
      debugPrint("Weather API error: $e");
    }
  }

  void _listenToLiveData() {
    _rtdb.child('liveData/zone1').onValue.listen((event) {
      if (event.snapshot.value == null) return;
      final data = Map<String, dynamic>.from(event.snapshot.value as Map);

      if (mounted) {
        setState(() {
          if (data['sensors'] != null) {
            final sensors = Map<String, dynamic>.from(data['sensors']);
            sensorData = {
              'moisture1': sensors['moisture1'] ?? 0,
              'moisture2': sensors['moisture2'] ?? 0,
              'rainDetection': sensors['rainDetection'] ?? 'No Rain',
              'waterLevel': (sensors['waterLevel'] as num?)?.toDouble() ?? 0.0,
              'location': sensors['location'] ?? 'Erode Zone 1',
            };
            _waterSourceLevel = sensorData['waterLevel'];
            _waterSourceStatus = _waterSourceLevel > 50 
                ? 'Healthy' 
                : (_waterSourceLevel > 20 ? 'Warning' : 'Critical');
          }
          if (data['weather'] != null) {
            final weather = Map<String, dynamic>.from(data['weather']);
            weatherData = {
              'temp': (weather['temp'] ?? 0).round(),
              'humidity': weather['humidity'] ?? 0,
              'rainProb': weather['rainProb'] ?? 0,
              'windSpeed': (weather['windSpeed'] ?? 0).round(),
            };
          }
          if (data['decision'] != null) {
            final dec = Map<String, dynamic>.from(data['decision']);
            decision = {
              'status': dec['status'] ?? 'OK',
              'message': dec['message'] ?? '',
            };
          }
          if (data['motor'] != null) {
            final motor = Map<String, dynamic>.from(data['motor']);
            systemData['motorStatus'] = motor['status'] ?? 'OFF';
            systemData['waterUsed'] = motor['dailyWaterUsed'] ?? 0;
          }
        });
      }
    });
  }

  void _listenToControl() {
    _rtdb.child('control').onValue.listen((event) {
      if (event.snapshot.value == null) return;
      final data = Map<String, dynamic>.from(event.snapshot.value as Map);

      if (mounted) {
        setState(() {
          systemData['motorMode'] = data['motorMode'] ?? 'Awaiting';
          systemData['flowLevel'] = data['manualFlowLevel'] ?? 'Idle';
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Smart Dashboard',
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBase,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Real-time monitoring & intelligent decisions',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),

        // AI Decision Panel
        _buildDecisionPanel(),
        const SizedBox(height: 32),

        // Live Sensor Data Panel Header
        const Row(
          children: [
            Icon(LucideIcons.activity, color: AppColors.primaryBase, size: 20),
            SizedBox(width: 8),
            Text(
              'Live Telemetry',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Grid for Telemetry (Scrollable horizontal or grid view)
        LayoutBuilder(
          builder: (context, constraints) {
            bool isDesktop = constraints.maxWidth > 800;
            if (isDesktop) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildSoilCard()),
                  const SizedBox(width: 16),
                  Expanded(child: _buildAmbientCard()),
                  const SizedBox(width: 16),
                  Expanded(child: _buildWeatherCard()),
                ],
              );
            } else {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSoilCard(),
                  const SizedBox(height: 16),
                  _buildAmbientCard(),
                  const SizedBox(height: 16),
                  _buildWeatherCard(),
                ],
              );
            }
          },
        ),

        const SizedBox(height: 32),

        // System Status Header
        const Row(
          children: [
            Icon(LucideIcons.waves, color: AppColors.primaryBase, size: 20),
            SizedBox(width: 8),
            Text(
              'Live System Status',
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        LayoutBuilder(
          builder: (context, constraints) {
            int crossAxisCount = constraints.maxWidth > 600
                ? 5
                : 2; // Increased to 5 to fit Water Source
            return GridView.count(
              padding: EdgeInsets.zero,
              crossAxisCount: crossAxisCount,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 1.2,
              children: [
                _buildSystemStatCard(
                  'Motor Status',
                  systemData['motorStatus'],
                  LucideIcons.power,
                  isPrimary: systemData['motorStatus'] == 'ON',
                  bgColor: systemData['motorStatus'] == 'ON'
                      ? const Color(0x1A10B981)
                      : null,
                  iconColor: systemData['motorStatus'] == 'ON'
                      ? const Color(0xFF10B981)
                      : null,
                ),
                _buildSystemStatCard(
                  'Motor Mode',
                  '${systemData['motorMode']} Mode',
                  LucideIcons.settings,
                  bgColor: const Color(0x1A0EA5E9),
                  iconColor: const Color(0xFF0EA5E9),
                ),
                _buildSystemStatCard(
                  'Flow Status',
                  systemData['motorStatus'] == 'ON'
                      ? systemData['flowLevel']
                      : 'Idle',
                  LucideIcons.droplets,
                  bgColor: const Color(0x1AEC4899),
                  iconColor: const Color(0xFFEC4899),
                ),
                _buildSystemStatCard(
                  'Water Today',
                  '${systemData['waterUsed']} L',
                  LucideIcons.barChart2,
                  isBlue: true,
                  bgColor: const Color(0x1A6366F1),
                  iconColor: const Color(0xFF6366F1),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _buildWaterSourceCard(),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildDecisionPanel() {
    Color bgColor;
    Color iconColor;
    IconData icon;
    String title;

    if (decision['status'] == 'IRRIGATION_REQUIRED') {
      bgColor = const Color(0x1AEF4444); // bg with warning
      iconColor = AppColors.warningBase;
      icon = LucideIcons.alertTriangle;
      title = TranslationService.translate('Irrigation Required');
    } else if (decision['status'] == 'DELAYED_RAIN') {
      bgColor = const Color(0x1A3B82F6);
      iconColor = AppColors.secondaryBase;
      icon = LucideIcons.cloudRain;
      title = TranslationService.translate('Rain Expected - Delayed');
    } else {
      bgColor = const Color(0x1A10B981);
      iconColor = AppColors.primaryBase;
      icon = LucideIcons.checkCircle;
      title = TranslationService.translate('Optimal Conditions');
    }

    return GlassPanel(
      backgroundColor: bgColor,
      border: Border(left: BorderSide(color: iconColor, width: 4)),
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  TranslationService.translate(decision['message']?.toString() ?? ''),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSoilCard() {
    return GlassPanel(
      backgroundColor: const Color(0x1A795548), // Mild transparent brown
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Soil Status',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              Icon(LucideIcons.mapPin, size: 18, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatRow(
            LucideIcons.droplets,
            AppColors.secondaryBase,
            '${sensorData['moisture1']}%',
            'Moisture 1',
          ),
          const SizedBox(height: 12),
          _buildStatRow(
            LucideIcons.droplets,
            AppColors.secondaryBase,
            '${sensorData['moisture2']}%',
            'Moisture 2',
          ),
        ],
      ),
    );
  }

  Widget _buildAmbientCard() {
    return GlassPanel(
      backgroundColor: const Color(0x0A10B981), // Mild green
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Ambient',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                Icon(LucideIcons.sun, size: 18, color: AppColors.textMuted),
              ],
            ),
            const SizedBox(height: 16),
            _buildStatRow(
              LucideIcons.cloudRain,
              AppColors.primaryBase,
              sensorData['rainDetection'] ?? 'No Rain',
              'Rain Detection',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeatherCard() {
    return GlassPanel(
      backgroundColor: const Color(0x0AF59E0B), // Mild warning/orange
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Forecast',
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              Icon(LucideIcons.cloudRain, size: 18, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 16),
          GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.8,
            children: [
              _buildWeatherSubCard(
                '${weatherData['temp']}°C',
                'Air Temp',
                LucideIcons.thermometer,
              ),
              _buildWeatherSubCard(
                '${weatherData['humidity']}%',
                'Humidity',
                LucideIcons.droplets,
              ),
              _buildWeatherSubCard(
                '${weatherData['rainProb']}%',
                'Rain Prob',
                LucideIcons.cloudRain,
              ),
              _buildWeatherSubCard(
                '${weatherData['windSpeed']}',
                'Wind km/h',
                LucideIcons.wind,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            weatherData['locationName'] ?? 'Loading...',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          Text(
            'Lat: ${weatherData['lat']?.toStringAsFixed(4) ?? "-"}, Lon: ${weatherData['lon']?.toStringAsFixed(4) ?? "-"}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 16),
          const Text(
            'Location Settings',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Auto Update', style: TextStyle(fontSize: 14)),
              Switch(
                value: _isAutoLocation,
                activeColor: AppColors.primaryBase,
                onChanged: (val) {
                  setState(() {
                    _isAutoLocation = val;
                    _showManualInputs = !val;
                  });
                  if (val) {
                    _fetchLocation();
                  }
                },
              ),
            ],
          ),
          if (!_isAutoLocation) ...[
            if (_showManualInputs) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _latController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Latitude',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _lonController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Longitude',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBase,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final lat = double.tryParse(_latController.text);
                    final lon = double.tryParse(_lonController.text);
                    if (lat != null && lon != null) {
                      _fetchWeatherData(lat, lon);
                      _rtdb.child('config/location').set({
                        'lat': lat,
                        'lon': lon,
                        'altitude': sensorData['altitude'] ?? 0.0,
                        'updatedAt': ServerValue.timestamp,
                      });
                      setState(() {
                        _showManualInputs = false;
                      });
                    }
                  },
                  child: const Text('Update Weather'),
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primaryBase,
                    side: const BorderSide(color: AppColors.primaryBase),
                  ),
                  onPressed: () {
                    setState(() {
                      _showManualInputs = true;
                    });
                  },
                  child: const Text('Change Location'),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildWeatherSubCard(String value, String label, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x33F59E0B)),
      ),
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(IconData icon, Color color, String value, String label) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'Outfit',
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSystemStatCard(
    String label,
    String value,
    IconData icon, {
    bool isPrimary = false,
    bool isBlue = false,
    Color? bgColor,
    Color? iconColor,
  }) {
    Color effectiveBg =
        bgColor ??
        (isPrimary
            ? AppColors.primaryBase.withOpacity(0.1)
            : AppColors.surface);
    Color effectiveIconColor =
        iconColor ?? (isPrimary ? AppColors.primaryBase : AppColors.textMuted);

    return GlassPanel(
      backgroundColor: effectiveBg,
      padding: const EdgeInsets.all(16),
      border: isPrimary ? Border.all(color: AppColors.primaryBase) : null,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 28, color: effectiveIconColor),
              if (isPrimary) ...[
                const SizedBox(width: 4),
                const Icon(
                  LucideIcons.activity,
                  size: 16,
                  color: AppColors.primaryBase,
                ),
              ],
            ],
          ),
          const Spacer(),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          if (isBlue)
            ShaderMask(
              shaderCallback: (bounds) =>
                  AppColors.textGradientBlue.createShader(bounds),
              child: Text(
                value,
                style: const TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            )
          else
            Text(
              value,
              style: TextStyle(
                fontFamily: 'Outfit',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isPrimary
                    ? AppColors.primaryBase
                    : AppColors.textPrimary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWaterSourceCard() {
    Color levelColor;
    Color bgColor;

    if (_waterSourceLevel > 50) {
      levelColor = const Color(0xFF10B981); // Green OK
      bgColor = const Color(0x1A10B981);
    } else if (_waterSourceLevel > 20) {
      levelColor = const Color(0xFFF59E0B); // Yellow Warning
      bgColor = const Color(0x1AF59E0B);
    } else {
      levelColor = const Color(0xFFEF4444); // Red Danger
      bgColor = const Color(0x1AEF4444);
    }

    return GlassPanel(
      backgroundColor: bgColor,
      padding: const EdgeInsets.all(16),
      border: Border.all(color: levelColor),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Icon(LucideIcons.waves, size: 28, color: levelColor)],
          ),
          const SizedBox(height: 16),
          const Text(
            'Farm Reservoir Tank Level',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Text(
            '${_waterSourceLevel.toStringAsFixed(1)}%',
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: levelColor,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _waterSourceLevel / 100,
              backgroundColor: levelColor.withOpacity(0.2),
              valueColor: AlwaysStoppedAnimation<Color>(levelColor),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _waterSourceStatus,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
