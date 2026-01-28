import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/info_card.dart';

/// Platform channel for native device info
class DeviceInfoChannel {
  static const MethodChannel _channel = MethodChannel('com.mobilestat/device_info');
  
  static Future<double?> getBatteryTemperature() async {
    try {
      final result = await _channel.invokeMethod<double>('getBatteryTemperature');
      return result;
    } catch (e) {
      return null;
    }
  }
  
  static Future<double?> getCpuTemperature() async {
    try {
      final result = await _channel.invokeMethod<double>('getCpuTemperature');
      return result;
    } catch (e) {
      return null;
    }
  }
  
  static Future<Map<String, dynamic>?> getCpuFrequencies() async {
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('getCpuFrequencies');
      if (result == null) return null;
      
      // Convert to proper types
      final Map<String, dynamic> converted = {};
      result.forEach((key, value) {
        if (key is String) {
          if (value is Map) {
            converted[key] = Map<String, int>.from(
              value.map((k, v) => MapEntry(k.toString(), (v as num).toInt()))
            );
          } else {
            converted[key] = value;
          }
        }
      });
      return converted;
    } catch (e) {
      return null;
    }
  }
}

/// CPU Info data class with data parsed from /proc/cpuinfo
class CpuInfo {
  final double? temperature;
  final int coreCount;
  final String? hardware;
  final String? processor;
  final String? cpuImplementer;
  final String? cpuArchitecture;
  final String? cpuVariant;
  final String? cpuPart;
  final String? cpuRevision;
  final List<String> features;
  final String? bogoMips;
  final Map<int, int> currentFrequencies; // Core index -> frequency in MHz
  final Map<int, int> minFrequencies;
  final Map<int, int> maxFrequencies;

  CpuInfo({
    this.temperature,
    required this.coreCount,
    this.hardware,
    this.processor,
    this.cpuImplementer,
    this.cpuArchitecture,
    this.cpuVariant,
    this.cpuPart,
    this.cpuRevision,
    this.features = const [],
    this.bogoMips,
    required this.currentFrequencies,
    required this.minFrequencies,
    required this.maxFrequencies,
  });
}

/// CPU Monitor Tab with real-time CPU information
/// Parses /proc/cpuinfo which is always readable on Android
class CpuTab extends StatefulWidget {
  const CpuTab({super.key});

  @override
  State<CpuTab> createState() => _CpuTabState();
}

class _CpuTabState extends State<CpuTab> {
  Timer? _timer;
  CpuInfo? _cpuInfo;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCpuInfo();
    // Refresh every 2 seconds
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _loadCpuInfo());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadCpuInfo() async {
    try {
      if (!Platform.isAndroid) {
        setState(() {
          _error = 'CPU monitoring is only available on Android';
          _isLoading = false;
        });
        return;
      }

      // Parse /proc/cpuinfo - always readable
      String? cpuInfoContent;
      try {
        final file = File('/proc/cpuinfo');
        if (file.existsSync()) {
          cpuInfoContent = file.readAsStringSync();
        }
      } catch (_) {}

      if (cpuInfoContent == null) {
        setState(() {
          _error = 'Could not read /proc/cpuinfo';
          _isLoading = false;
        });
        return;
      }

      // Parse cpuinfo
      final parsed = _parseCpuInfo(cpuInfoContent);
      
      // Try to read frequencies (may fail without root)
      final coreCount = parsed['coreCount'] as int;
      final currentFreqs = <int, int>{};
      final minFreqs = <int, int>{};
      final maxFreqs = <int, int>{};

      // Try to get frequencies via platform channel first (more reliable)
      final nativeFreqs = await DeviceInfoChannel.getCpuFrequencies();
      if (nativeFreqs != null) {
        final current = nativeFreqs['current'] as Map<String, int>?;
        final min = nativeFreqs['min'] as Map<String, int>?;
        final max = nativeFreqs['max'] as Map<String, int>?;
        
        current?.forEach((key, value) {
          currentFreqs[int.parse(key)] = value;
        });
        min?.forEach((key, value) {
          minFreqs[int.parse(key)] = value;
        });
        max?.forEach((key, value) {
          maxFreqs[int.parse(key)] = value;
        });
      } else {
        // Fallback to Dart file reading
        for (int i = 0; i < coreCount; i++) {
          final cur = _readFrequency(i, 'scaling_cur_freq');
          final min = _readFrequency(i, 'scaling_min_freq');
          final max = _readFrequency(i, 'scaling_max_freq');
          
          if (cur > 0) currentFreqs[i] = cur ~/ 1000;
          if (min > 0) minFreqs[i] = min ~/ 1000;
          if (max > 0) maxFreqs[i] = max ~/ 1000;
        }
      }

      // Try to read temperature via platform channel (uses BatteryManager API)
      double? temp = await DeviceInfoChannel.getCpuTemperature();
      temp ??= await DeviceInfoChannel.getBatteryTemperature();
      // Fallback to direct file reading
      temp ??= _readTemperature();

      setState(() {
        _cpuInfo = CpuInfo(
          temperature: temp,
          coreCount: coreCount,
          hardware: parsed['hardware'] as String?,
          processor: parsed['processor'] as String?,
          cpuImplementer: parsed['cpuImplementer'] as String?,
          cpuArchitecture: parsed['cpuArchitecture'] as String?,
          cpuVariant: parsed['cpuVariant'] as String?,
          cpuPart: parsed['cpuPart'] as String?,
          cpuRevision: parsed['cpuRevision'] as String?,
          features: (parsed['features'] as List<String>?) ?? [],
          bogoMips: parsed['bogoMips'] as String?,
          currentFrequencies: currentFreqs,
          minFrequencies: minFreqs,
          maxFrequencies: maxFreqs,
        );
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Map<String, dynamic> _parseCpuInfo(String content) {
    final result = <String, dynamic>{};
    final lines = content.split('\n');
    
    int processorCount = 0;
    String? lastProcessor;
    
    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      
      final parts = line.split(':');
      if (parts.length < 2) continue;
      
      final key = parts[0].trim().toLowerCase();
      final value = parts.sublist(1).join(':').trim();
      
      if (key == 'processor') {
        processorCount++;
        lastProcessor = value;
      } else if (key == 'hardware') {
        result['hardware'] = value;
      } else if (key == 'cpu implementer') {
        result['cpuImplementer'] = _decodeCpuImplementer(value);
      } else if (key == 'cpu architecture') {
        result['cpuArchitecture'] = _decodeCpuArchitecture(value);
      } else if (key == 'cpu variant') {
        result['cpuVariant'] = value;
      } else if (key == 'cpu part') {
        result['cpuPart'] = _decodeCpuPart(value);
      } else if (key == 'cpu revision') {
        result['cpuRevision'] = value;
      } else if (key == 'features') {
        result['features'] = value.split(' ').where((f) => f.isNotEmpty).toList();
      } else if (key == 'bogomips') {
        result['bogoMips'] = value;
      } else if (key == 'model name') {
        result['processor'] = value;
      }
    }
    
    result['coreCount'] = processorCount > 0 ? processorCount : Platform.numberOfProcessors;
    if (result['processor'] == null && lastProcessor != null) {
      result['processor'] = 'Processor $lastProcessor';
    }
    
    return result;
  }

  String _decodeCpuImplementer(String value) {
    // Decode ARM implementer codes
    final implementers = {
      '0x41': 'ARM',
      '0x42': 'Broadcom',
      '0x43': 'Cavium',
      '0x44': 'DEC',
      '0x46': 'Fujitsu',
      '0x48': 'HiSilicon',
      '0x49': 'Infineon',
      '0x4d': 'Motorola',
      '0x4e': 'NVIDIA',
      '0x50': 'APM',
      '0x51': 'Qualcomm',
      '0x53': 'Samsung',
      '0x56': 'Marvell',
      '0x61': 'Apple',
      '0x66': 'Faraday',
      '0x69': 'Intel',
      '0xc0': 'Ampere',
    };
    return implementers[value.toLowerCase()] ?? value;
  }

  String _decodeCpuArchitecture(String value) {
    final architectures = {
      '7': 'ARMv7',
      '8': 'ARMv8 (64-bit)',
      '9': 'ARMv9',
    };
    return architectures[value] ?? 'ARMv$value';
  }

  String _decodeCpuPart(String value) {
    // Common ARM Cortex part numbers
    final parts = {
      '0xd03': 'Cortex-A53',
      '0xd04': 'Cortex-A35',
      '0xd05': 'Cortex-A55',
      '0xd06': 'Cortex-A65',
      '0xd07': 'Cortex-A57',
      '0xd08': 'Cortex-A72',
      '0xd09': 'Cortex-A73',
      '0xd0a': 'Cortex-A75',
      '0xd0b': 'Cortex-A76',
      '0xd0c': 'Neoverse-N1',
      '0xd0d': 'Cortex-A77',
      '0xd0e': 'Cortex-A76AE',
      '0xd40': 'Neoverse-V1',
      '0xd41': 'Cortex-A78',
      '0xd42': 'Cortex-A78AE',
      '0xd43': 'Cortex-A65AE',
      '0xd44': 'Cortex-X1',
      '0xd46': 'Cortex-A510',
      '0xd47': 'Cortex-A710',
      '0xd48': 'Cortex-X2',
      '0xd49': 'Neoverse-N2',
      '0xd4a': 'Neoverse-E1',
      '0xd4b': 'Cortex-A78C',
      '0xd4d': 'Cortex-A715',
      '0xd4e': 'Cortex-X3',
      '0xd80': 'Cortex-A520',
      '0xd81': 'Cortex-A720',
      '0xd82': 'Cortex-X4',
      // Qualcomm Kryo cores
      '0x800': 'Kryo 260/280 Gold',
      '0x801': 'Kryo 260/280 Silver',
      '0x802': 'Kryo 385 Gold',
      '0x803': 'Kryo 385 Silver',
      '0x804': 'Kryo 485 Gold',
      '0x805': 'Kryo 485 Silver',
    };
    return parts[value.toLowerCase()] ?? value;
  }

  int _readFrequency(int coreIndex, String freqType) {
    // Try multiple paths
    final paths = [
      '/sys/devices/system/cpu/cpu$coreIndex/cpufreq/$freqType',
      '/sys/devices/system/cpu/cpufreq/policy$coreIndex/$freqType',
    ];
    
    for (final path in paths) {
      try {
        final file = File(path);
        if (file.existsSync()) {
          final content = file.readAsStringSync().trim();
          final value = int.tryParse(content);
          if (value != null && value > 0) {
            return value;
          }
        }
      } catch (_) {}
    }
    return 0;
  }

  double? _readTemperature() {
    // Try many thermal zone paths - different devices use different zones
    for (int i = 0; i < 20; i++) {
      final paths = [
        '/sys/class/thermal/thermal_zone$i/temp',
        '/sys/devices/virtual/thermal/thermal_zone$i/temp',
      ];
      
      for (final path in paths) {
        try {
          final file = File(path);
          if (file.existsSync()) {
            final content = file.readAsStringSync().trim();
            final temp = int.tryParse(content);
            if (temp != null && temp > 0 && temp < 150000) {
              // Temperature is usually in millidegrees, convert to degrees
              final celsius = temp / 1000.0;
              // Return first reasonable temperature (likely CPU)
              if (celsius > 20 && celsius < 110) {
                return celsius;
              }
            }
          }
        } catch (_) {}
      }
    }
    
    // Try battery temperature as fallback (always readable)
    try {
      final file = File('/sys/class/power_supply/battery/temp');
      if (file.existsSync()) {
        final content = file.readAsStringSync().trim();
        final temp = int.tryParse(content);
        if (temp != null && temp > 0) {
          // Battery temp is in tenths of degrees
          return temp / 10.0;
        }
      }
    } catch (_) {}
    
    return null;
  }

  Color _getTemperatureColor(double? temp) {
    if (temp == null) return Colors.grey;
    if (temp < 40) return Colors.green;
    if (temp < 60) return Colors.orange;
    return Colors.red;
  }

  Color _getFrequencyColor(int? freq, int? maxFreq) {
    if (freq == null || maxFreq == null || maxFreq == 0) return Colors.blue;
    final percentage = freq / maxFreq;
    if (percentage < 0.5) return Colors.green;
    if (percentage < 0.8) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text('Error: $_error'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadCpuInfo,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_cpuInfo == null) {
      return const Center(child: Text('No CPU data available'));
    }

    final cpuInfo = _cpuInfo!;
    final hasFrequencyData = cpuInfo.currentFrequencies.isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Temperature Card
          InfoCard(
            icon: Icons.thermostat,
            label: cpuInfo.temperature != null ? 'Device Temperature' : 'Temperature',
            value: cpuInfo.temperature != null 
                ? '${cpuInfo.temperature!.toStringAsFixed(1)}°C'
                : 'Not accessible',
            valueColor: _getTemperatureColor(cpuInfo.temperature),
          ),

          // Number of Cores
          InfoCard(
            icon: Icons.memory,
            label: 'CPU Cores',
            value: '${cpuInfo.coreCount}',
          ),

          // Hardware
          if (cpuInfo.hardware != null)
            InfoCard(
              icon: Icons.developer_board,
              label: 'Hardware',
              value: cpuInfo.hardware!,
            ),

          // CPU Implementer (Manufacturer)
          if (cpuInfo.cpuImplementer != null)
            InfoCard(
              icon: Icons.business,
              label: 'CPU Manufacturer',
              value: cpuInfo.cpuImplementer!,
            ),

          // CPU Part (Core type)
          if (cpuInfo.cpuPart != null)
            InfoCard(
              icon: Icons.settings,
              label: 'CPU Core',
              value: cpuInfo.cpuPart!,
            ),

          // Architecture
          if (cpuInfo.cpuArchitecture != null)
            InfoCard(
              icon: Icons.architecture,
              label: 'Architecture',
              value: cpuInfo.cpuArchitecture!,
            ),

          // BogoMIPS
          if (cpuInfo.bogoMips != null)
            InfoCard(
              icon: Icons.speed,
              label: 'BogoMIPS',
              value: cpuInfo.bogoMips!,
            ),

          // Core Frequencies Section (if available)
          if (hasFrequencyData) ...[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Core Frequencies',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 2.5,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: cpuInfo.currentFrequencies.length,
                itemBuilder: (context, index) {
                  final coreNumber = cpuInfo.currentFrequencies.keys.elementAt(index);
                  final currentFreq = cpuInfo.currentFrequencies[coreNumber];
                  final maxFreq = cpuInfo.maxFrequencies[coreNumber];
                  
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _getFrequencyColor(currentFreq, maxFreq).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _getFrequencyColor(currentFreq, maxFreq).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Core $coreNumber',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          '${currentFreq ?? 0} MHz',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: _getFrequencyColor(currentFreq, maxFreq),
                              ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            // Min/Max info
            if (cpuInfo.minFrequencies.isNotEmpty && cpuInfo.maxFrequencies.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Range: ${cpuInfo.minFrequencies.values.first} - ${cpuInfo.maxFrequencies.values.first} MHz',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
              ),
          ] else ...[
            // Show message about frequency access
            Padding(
              padding: const EdgeInsets.all(16),
              child: Card(
                color: Colors.orange.withValues(alpha: 0.1),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.orange),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'CPU frequency data is not accessible on this device (requires root or specific kernel configuration)',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],

          // CPU Features Section
          if (cpuInfo.features.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'CPU Features',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: cpuInfo.features.take(20).map((feature) {
                  return Chip(
                    label: Text(
                      feature,
                      style: const TextStyle(fontSize: 11),
                    ),
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
            ),
            if (cpuInfo.features.length > 20)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  '+${cpuInfo.features.length - 20} more features',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
              ),
          ],

          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
