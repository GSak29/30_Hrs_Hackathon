import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../theme/app_colors.dart';
import '../widgets/glass_panel.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({Key? key}) : super(key: key);

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final _rtdb = FirebaseDatabase.instance.ref();
  final _db = FirebaseFirestore.instance;

  String _timeframe = 'day';
  List<Map<String, dynamic>> _dayData = [];
  List<Map<String, dynamic>> _historicalData = [];


  Future<void> _exportExcel() async {
    try {
      var excel = Excel.createExcel();
      Sheet sheetObject = excel['Sheet1'];
      sheetObject.appendRow([
        TextCellValue('Time/Date'),
        TextCellValue('Water Used (L)'),
        TextCellValue('Power Consumed (kWh)'),
      ]);

      for (var data in currentData) {
        sheetObject.appendRow([
          TextCellValue(data['name'].toString()),
          DoubleCellValue(data['waterUsed'].toDouble()),
          DoubleCellValue(data['powerConsumed'].toDouble()),
        ]);
      }

      var fileBytes = excel.save();
      if (fileBytes != null) {
        final directory = await getApplicationDocumentsDirectory();
        final filePath =
            '${directory.path}/FarmCare_Analytics_${_timeframe}.xlsx';
        File(filePath)
          ..createSync(recursive: true)
          ..writeAsBytesSync(fileBytes);

        await Share.shareXFiles([
          XFile(filePath),
        ], text: 'FarmCare Analytics Data');
      }
    } catch (e) {
      debugPrint("Excel Export Error: $e");
    }
  }


  @override
  void initState() {
    super.initState();
    _initDayData();
    _listenToDailyData();
    _fetchHistoricalData();
  }

  void _initDayData() {
    _dayData = List.generate(12, (i) {
      final hour = i * 2;
      return {
        'name': '${hour.toString().padLeft(2, '0')}:00',
        'waterUsed': 0.0,
        'powerConsumed': 0.0,
      };
    });
  }

  void _listenToDailyData() {
    _rtdb.child('liveData/zone1/waterFlow/totalUsage').onValue.listen((event) {
      final val = (event.snapshot.value as num?)?.toDouble() ?? 0.0;
      _updateDayData('waterUsed', val);
    });

    _rtdb.child('liveData/zone1/power/consumed').onValue.listen((event) {
      final val = (event.snapshot.value as num?)?.toDouble() ?? 0.0;
      _updateDayData('powerConsumed', val);
    });
  }

  void _updateDayData(String key, double value) {
    if (!mounted) return;
    setState(() {
      final currentHour = DateTime.now().hour;
      final blockIndex = currentHour ~/ 2;
      if (blockIndex < 12) {
        _dayData[blockIndex][key] = value;
      }
    });
  }

  Future<void> _fetchHistoricalData() async {
    if (_timeframe == 'day') return;

    try {
      String collectionName = '';
      int limitCount = 0;
      String dateKey = '';

      if (_timeframe == 'week') {
        collectionName = 'analytics_daily';
        limitCount = 7;
        dateKey = 'date';
      } else if (_timeframe == 'month') {
        collectionName = 'analytics_daily';
        limitCount = 30;
        dateKey = 'date';
      } else if (_timeframe == 'year') {
        collectionName = 'analytics_monthly';
        limitCount = 12;
        dateKey = 'month';
      }

      final snapshot = await _db
          .collection(collectionName)
          .orderBy(dateKey, descending: true)
          .limit(limitCount)
          .get();

      final docs = snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'name': data[dateKey] ?? 'Unknown',
          'waterUsed': (data['waterUsed'] as num?)?.toDouble() ?? 0.0,
          'powerConsumed': (data['powerConsumed'] as num?)?.toDouble() ?? 0.0,
        };
      }).toList();

      docs.sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));

      if (mounted) {
        setState(() {
          _historicalData = docs.isEmpty
              ? [
                  {
                    'name': 'No History',
                    'waterUsed': 0.0,
                    'powerConsumed': 0.0,
                  },
                ]
              : docs;
        });
      }
    } catch (e) {
      debugPrint("Error fetching history: $e");
    }
  }

  void _setTimeframe(String t) {
    setState(() {
      _timeframe = t;
    });
    if (t != 'day') {
      _fetchHistoricalData();
    }
  }

  List<Map<String, dynamic>> get currentData =>
      _timeframe == 'day' ? _dayData : _historicalData;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 24.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resource Analytics',
                      style: TextStyle(
                        fontFamily: 'Outfit',
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryBase,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Track Water and Power consumption across scalable timeframes',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  IconButton(
                    onPressed: _exportExcel,
                    tooltip: 'Export Excel',
                    icon: const Icon(
                      LucideIcons.fileSpreadsheet,
                      color: AppColors.primaryBase,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0x1A0EA5E9),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Timeframe Tabs
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['day', 'week', 'month', 'year'].map((t) {
              final isSelected = _timeframe == t;
              return GestureDetector(
                onTap: () => _setTimeframe(t),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: isSelected
                            ? AppColors.primaryBase
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    t[0].toUpperCase() + t.substring(1),
                    style: TextStyle(
                      color: isSelected
                          ? AppColors.primaryBase
                          : AppColors.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      fontSize: 16,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 24),

        // Charts
        GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Consumption Overview (${_timeframe[0].toUpperCase()}${_timeframe.substring(1)})',
                  style: const TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),

                const Text(
                  'Water Used (Liters)',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200, // Reduced card height
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Container(
                      width:
                          MediaQuery.of(context).size.width >
                              (currentData.length * 40.0)
                          ? MediaQuery.of(context).size.width - 64
                          : currentData.length * 40.0,
                      child: _buildBarChart(true),
                    ),
                  ),
                ),

                const SizedBox(height: 48),

                const Text(
                  'Motor Power Consumed (kWh)',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200, // Reduced card height
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Container(
                      width:
                          MediaQuery.of(context).size.width >
                              (currentData.length * 40.0)
                          ? MediaQuery.of(context).size.width - 64
                          : currentData.length * 40.0,
                      child: _buildBarChart(false),
                    ),
                  ),
                ),
              ],
            ),
        ),
      ],
    );
  }

  Widget _buildBarChart(bool isWater) {
    if (currentData.isEmpty || currentData[0]['name'] == 'No History') {
      return const Center(
        child: Text(
          'No Data Available',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    final double maxY = currentData
        .map((e) => (isWater ? e['waterUsed'] : e['powerConsumed']) as double)
        .fold(0.0, (m, v) => v > m ? v : m);
    final topBound = maxY == 0 ? 10.0 : maxY * 1.2;

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: topBound,
        minY: 0,
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.surface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              return BarTooltipItem(
                '${currentData[groupIndex]['name']}\n${rod.toY.toStringAsFixed(1)} ${isWater ? 'L' : 'kWh'}',
                TextStyle(
                  color: isWater
                      ? AppColors.secondaryBase
                      : AppColors.dangerBase,
                  fontWeight: FontWeight.bold,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                if (value.toInt() >= currentData.length)
                  return const SizedBox.shrink();
                final name = currentData[value.toInt()]['name'] as String;
                String formatted = name;
                if (_timeframe == 'year') {
                  final pts = name.split('-');
                  if (pts.length >= 2)
                    formatted = _getMonthShort(int.parse(pts[1]));
                } else if (_timeframe == 'month' || _timeframe == 'week') {
                  final dt = DateTime.tryParse(name);
                  if (dt != null)
                    formatted = '${dt.day} ${_getMonthShort(dt.month)}';
                }
                return Transform.translate(
                  offset: const Offset(0, 8),
                  child: Transform.rotate(
                    angle: -0.5,
                    child: Text(
                      formatted,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                return Text(
                  value.toInt().toString(),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                  ),
                );
              },
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: topBound / 5,
          getDrawingHorizontalLine: (value) => FlLine(
            color: AppColors.border,
            strokeWidth: 1,
            dashArray: [5, 5],
          ),
        ),
        borderData: FlBorderData(show: false),
        barGroups: currentData.asMap().entries.map((entry) {
          final idx = entry.key;
          final item = entry.value;
          return BarChartGroupData(
            x: idx,
            barRods: [
              BarChartRodData(
                toY:
                    (isWater ? item['waterUsed'] : item['powerConsumed'])
                        as double,
                color: isWater ? AppColors.secondaryBase : AppColors.dangerBase,
                width: 16,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(4),
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  String _getMonthShort(int month) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (month >= 1 && month <= 12) return m[month - 1];
    return '';
  }
}
