import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../widgets/glass_panel.dart';

class MotorControlScreen extends StatefulWidget {
  const MotorControlScreen({Key? key}) : super(key: key);

  @override
  State<MotorControlScreen> createState() => _MotorControlScreenState();
}

class _MotorControlScreenState extends State<MotorControlScreen> {
  final DatabaseReference _rtdb = FirebaseDatabase.instance.ref();

  Map<String, dynamic> motorState = {
    'mode': 'Awaiting',
    'manualFlowLevel': 'Idle',
    'status': 'OFF',
  };

  Map<String, bool> _valveStatuses = {};
  Map<String, bool> _pendingValves = {};
  String _valveSearch = '';
  final TextEditingController _valveSearchController = TextEditingController();

  String? pendingFlowLevel;

  double _waterSourceLevel = 100.0;
  String _waterSourceStatus = 'Checking...';

  String get effectiveFlowLevel =>
      pendingFlowLevel ?? motorState['manualFlowLevel'];

  @override
  void initState() {
    super.initState();
    _rtdb.child('control').onValue.listen((event) {
      if (event.snapshot.value == null) return;
      final data = Map<String, dynamic>.from(event.snapshot.value as Map);
      if (mounted) {
        setState(() {
          motorState['mode'] = data['motorMode'] ?? 'Awaiting';
          motorState['manualFlowLevel'] = data['manualFlowLevel'] ?? 'Idle';
        });
      }
    });

    _rtdb.child('liveData/zone1/motor/status').onValue.listen((event) {
      if (mounted && event.snapshot.value != null) {
        setState(() {
          motorState['status'] = event.snapshot.value as String;
        });
      }
    });

    _rtdb.child('control/valveControl/valves').onValue.listen((event) {
      if (event.snapshot.value == null) return;
      final data = Map<String, dynamic>.from(event.snapshot.value as Map);
      if (mounted) {
        setState(() {
          _valveStatuses = data.map((key, value) => MapEntry(key, value as bool));
        });
      }
    });

    _rtdb.child('liveData/zone1/sensors/waterLevel').onValue.listen((event) {
      if (event.snapshot.value != null && mounted) {
        setState(() {
          _waterSourceLevel = (event.snapshot.value as num).toDouble();
          _waterSourceStatus = _waterSourceLevel > 50
              ? 'Healthy'
              : (_waterSourceLevel > 20 ? 'Warning' : 'Critical');
        });
      }
    });
  }

  @override
  void dispose() {
    _valveSearchController.dispose();
    super.dispose();
  }

  void _toggleMode() {
    final newMode = motorState['mode'] == 'Auto' ? 'Manual' : 'Auto';
    _rtdb.child('control/motorMode').set(newMode);
  }

  void _handleFlowClick(String level) {
    if (motorState['mode'] != 'Manual') return;
    setState(() {
      pendingFlowLevel = level;
    });
  }

  void _confirmFlowLevel() {
    if (pendingFlowLevel == null || motorState['mode'] != 'Manual') return;
    _rtdb.child('control/manualFlowLevel').set(pendingFlowLevel);
    _rtdb.child('liveData/zone1/motor/status').set('ON');
    setState(() {
      pendingFlowLevel = null;
    });
  }

  void _cancelFlowLevel() {
    setState(() {
      pendingFlowLevel = null;
    });
  }

  void _toggleManualPower() {
    if (motorState['mode'] != 'Manual') return;
    final nextStatus = motorState['status'] == 'ON' ? 'OFF' : 'ON';
    _rtdb.child('liveData/zone1/motor/status').set(nextStatus);
  }

  void _handleValveClick(int index) {
    if (motorState['mode'] != 'Manual') return;
    final key = index.toString();
    setState(() {
      if (_pendingValves.isEmpty) {
        _pendingValves = Map.from(_valveStatuses);
      }
      _pendingValves[key] = !(_pendingValves[key] ?? false);
    });
  }

  void _confirmValves() {
    if (_pendingValves.isEmpty || motorState['mode'] != 'Manual') return;
    _rtdb.child('control/valveControl/valves').set(_pendingValves);
    setState(() {
      _pendingValves = {};
    });
  }

  void _selectAllValves(bool select) {
    if (motorState['mode'] != 'Manual') return;
    setState(() {
      _pendingValves = Map.from(_valveStatuses);
      _pendingValves.updateAll((key, value) => select);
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
                'Motor & Flow Control',
                style: TextStyle(
                  fontFamily: 'Outfit',
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBase,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Precision management of hardware irrigation systems',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),

        // Motor Status Panel
        GlassPanel(
          border: motorState['status'] == 'ON'
              ? Border.all(color: AppColors.primaryBase)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: motorState['status'] == 'ON'
                          ? const Color(0x260EA5E9)
                          : const Color(0x2694A3B8),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.power,
                      size: 36,
                      color: motorState['status'] == 'ON'
                          ? AppColors.primaryBase
                          : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Main Irrigation Pump',
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              fontSize: 16,
                              color: AppColors.textSecondary,
                              fontFamily: 'Inter',
                            ),
                            children: [
                              const TextSpan(text: 'Status: '),
                              TextSpan(
                                text: motorState['status'],
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: motorState['status'] == 'ON'
                                      ? AppColors.primaryBase
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const TextSpan(text: '  |  Mode: '),
                              TextSpan(
                                text: motorState['mode'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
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
              const SizedBox(height: 24),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                runSpacing: 12,
                children: [
                  if (motorState['mode'] == 'Manual') ...[
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: motorState['status'] == 'ON'
                            ? AppColors.surface
                            : AppColors.primaryBase,
                        foregroundColor: motorState['status'] == 'ON'
                            ? AppColors.textPrimary
                            : Colors.white,
                        elevation: motorState['status'] == 'ON' ? 0 : 4,
                        side: BorderSide(
                          color: motorState['status'] == 'ON'
                              ? AppColors.border
                              : Colors.transparent,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                      onPressed: _toggleManualPower,
                      child: Text(
                        'Turn ${motorState['status'] == 'ON' ? 'OFF' : 'ON'}',
                      ),
                    ),
                  ],
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0x0D0F172A),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ModeButton(
                          title: 'Auto',
                          isSelected: motorState['mode'] == 'Auto',
                          activeColor: AppColors.primaryBase,
                          onTap: _toggleMode,
                        ),
                        _ModeButton(
                          title: 'Manual',
                          isSelected: motorState['mode'] == 'Manual',
                          activeColor: AppColors.warningBase,
                          onTap: _toggleMode,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        _buildWaterSourceCard(),
        const SizedBox(height: 32),

        // Speed Flow Control
        AnimatedOpacity(
          opacity: motorState['mode'] == 'Auto' ? 0.5 : 1.0,
          duration: const Duration(milliseconds: 300),
          child: IgnorePointer(
            ignoring: motorState['mode'] == 'Auto',
            child: Column(
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.gauge,
                          color: AppColors.primaryBase,
                          size: 22,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Speed Flow Control',
                          style: TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    if (pendingFlowLevel != null &&
                        pendingFlowLevel != motorState['manualFlowLevel'])
                      Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: _cancelFlowLevel,
                            child: const Text(
                              'Cancel',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBase,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                            ),
                            onPressed: _confirmFlowLevel,
                            child: const Text('Confirm & Apply'),
                          ),
                        ],
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildFlowCard(
                  'Low',
                  LucideIcons.droplets,
                  AppColors.primaryBase,
                  'Gentle Drip Phase. Optimal for early morning seedling hydration or precise nutrient delivery.',
                ),
                const SizedBox(height: 16),
                _buildFlowCard(
                  'Medium',
                  LucideIcons.gauge,
                  AppColors.warningBase,
                  'Standard Sprinkler Phase. Normal irrigation cycle balancing water spread and soil absorption.',
                ),
                const SizedBox(height: 16),
                _buildFlowCard(
                  'High',
                  LucideIcons.fastForward,
                  AppColors.dangerBase,
                  'Flood/Rapid Hydration Phase. Maximum pump pressure for severe dry conditions. Monitoring required.',
                ),
              ],
            ),
          ),
        ),

        if (motorState['mode'] == 'Auto')
          Container(
            margin: const EdgeInsets.only(top: 32),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0x0D0F172A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'System is currently in Auto Mode. Hardware intelligence determines motor status, flow speed, and individual valve distribution based on live sensor telemetry and weather forecasts automatically. Switch to Manual Mode to override.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),

        const SizedBox(height: 48),
        _buildValveControlSection(),
        const SizedBox(height: 48),
      ],
    );
  }

  Widget _buildValveControlSection() {
    final bool isManual = motorState['mode'] == 'Manual';
    final Map<String, bool> displayValves =
        _pendingValves.isNotEmpty ? _pendingValves : _valveStatuses;

    // Filter valves based on search
    final filteredIndices = List.generate(2, (i) => i + 1).where((idx) {
      if (_valveSearch.isEmpty) return true;
      return idx.toString().contains(_valveSearch);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.gitMerge, color: AppColors.primaryBase, size: 22),
                SizedBox(width: 8),
                Text(
                  'Intelligent Valve Control',
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (isManual && _pendingValves.isNotEmpty)
              ElevatedButton.icon(
                onPressed: _confirmValves,
                icon: const Icon(LucideIcons.check, size: 16),
                label: const Text('Confirm Layout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBase,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        GlassPanel(
          child: Column(
            children: [
              // Search and Select All Bar
              // Search and Select All Bar
              Wrap(
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width > 600 ? 300 : double.infinity,
                    ),
                    child: TextField(
                      controller: _valveSearchController,
                      onChanged: (v) => setState(() => _valveSearch = v),
                      decoration: InputDecoration(
                        hintText: 'Search valve index...',
                        prefixIcon: const Icon(LucideIcons.search, size: 18),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        fillColor: AppColors.bgLight.withOpacity(0.5),
                        filled: true,
                      ),
                    ),
                  ),
                  if (isManual) ...[
                    TextButton.icon(
                      onPressed: () => _selectAllValves(true),
                      icon: const Icon(LucideIcons.checkSquare, size: 18),
                      label: const Text('All ON'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primaryBase,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _selectAllValves(false),
                      icon: const Icon(LucideIcons.square, size: 18),
                      label: const Text('All OFF'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.dangerBase,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 24),
              // Valve Grid
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: filteredIndices.map((idx) {
                  final key = idx.toString();
                  final bool isOn = displayValves[key] ?? false;
                  final bool isChanged = _pendingValves.isNotEmpty &&
                      _pendingValves[key] != _valveStatuses[key];

                  return GestureDetector(
                    onTap: () => _handleValveClick(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        color: isOn
                            ? AppColors.primaryBase.withOpacity(0.8)
                            : AppColors.surface.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isChanged
                              ? AppColors.warningBase
                              : (isOn
                                  ? AppColors.primaryBase
                                  : AppColors.border),
                          width: isChanged ? 2 : 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          key,
                          style: TextStyle(
                            color: isOn ? Colors.white : AppColors.textSecondary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (filteredIndices.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'No valves match your search criteria.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFlowCard(
    String level,
    IconData icon,
    Color color,
    String description,
  ) {
    bool isSelected = effectiveFlowLevel == level;
    return GestureDetector(
      onTap: () => _handleFlowClick(level),
      child: GlassPanel(
        border: isSelected ? Border.all(color: color, width: 2) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$level Flow',
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Icon(
                  icon,
                  size: 28,
                  color: isSelected ? color : AppColors.textMuted,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              description,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
              ),
            ),
          ],
        ),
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
            children: [
              Icon(LucideIcons.waves, size: 28, color: levelColor),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: levelColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _waterSourceStatus,
                  style: TextStyle(
                    color: levelColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Farm Reservoir Tank Level',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            '${_waterSourceLevel.toStringAsFixed(1)}%',
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: levelColor,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _waterSourceLevel / 100,
              backgroundColor: levelColor.withOpacity(0.2),
              valueColor: AlwaysStoppedAnimation<Color>(levelColor),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String title;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _ModeButton({
    required this.title,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
