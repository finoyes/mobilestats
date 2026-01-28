import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/info_card.dart';

/// System Tab for reading system files directly (Android-specific)
/// Demonstrates the "manual" way of accessing /proc files
class SystemTab extends StatefulWidget {
  const SystemTab({super.key});

  @override
  State<SystemTab> createState() => _SystemTabState();
}

class _SystemTabState extends State<SystemTab> {
  String _kernelVersion = 'Loading...';
  String _memTotal = 'Loading...';
  String _memFree = 'Loading...';
  String _memAvailable = 'Loading...';
  String _cpuInfo = 'Loading...';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSystemInfo();
  }

  Future<void> _loadSystemInfo() async {
    setState(() => _isLoading = true);

    if (Platform.isAndroid) {
      await Future.wait([
        _readKernelVersion(),
        _readMemInfo(),
        _readCpuInfo(),
      ]);
    } else {
      setState(() {
        _kernelVersion = 'Only available on Android';
        _memTotal = 'Only available on Android';
        _memFree = 'Only available on Android';
        _memAvailable = 'Only available on Android';
        _cpuInfo = 'Only available on Android';
      });
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _readKernelVersion() async {
    try {
      final file = File('/proc/version');
      if (await file.exists()) {
        final content = await file.readAsString();
        // Parse just the kernel version (first part)
        final parts = content.split(' ');
        if (parts.length >= 3) {
          setState(() => _kernelVersion = parts[2]);
        } else {
          setState(() => _kernelVersion = content.trim());
        }
      } else {
        setState(() => _kernelVersion = 'File not accessible');
      }
    } catch (e) {
      setState(() => _kernelVersion = 'Error: $e');
    }
  }

  Future<void> _readMemInfo() async {
    try {
      final file = File('/proc/meminfo');
      if (await file.exists()) {
        final content = await file.readAsString();
        final lines = content.split('\n');
        
        for (final line in lines) {
          if (line.startsWith('MemTotal:')) {
            _memTotal = _parseMemValue(line);
          } else if (line.startsWith('MemFree:')) {
            _memFree = _parseMemValue(line);
          } else if (line.startsWith('MemAvailable:')) {
            _memAvailable = _parseMemValue(line);
          }
        }
        setState(() {});
      } else {
        setState(() {
          _memTotal = 'File not accessible';
          _memFree = 'File not accessible';
          _memAvailable = 'File not accessible';
        });
      }
    } catch (e) {
      setState(() {
        _memTotal = 'Error: $e';
        _memFree = 'Error: $e';
        _memAvailable = 'Error: $e';
      });
    }
  }

  String _parseMemValue(String line) {
    // Parse lines like "MemTotal:       16384000 kB"
    final match = RegExp(r'(\d+)').firstMatch(line);
    if (match != null) {
      final kb = int.tryParse(match.group(1)!) ?? 0;
      final mb = kb / 1024;
      final gb = mb / 1024;
      
      if (gb >= 1) {
        return '${gb.toStringAsFixed(2)} GB';
      } else {
        return '${mb.toStringAsFixed(0)} MB';
      }
    }
    return line.split(':').last.trim();
  }

  Future<void> _readCpuInfo() async {
    try {
      final file = File('/proc/cpuinfo');
      if (await file.exists()) {
        final content = await file.readAsString();
        final lines = content.split('\n');
        
        String processor = '';
        String hardware = '';
        
        for (final line in lines) {
          if (line.startsWith('Processor') || line.startsWith('model name')) {
            processor = line.split(':').last.trim();
          } else if (line.startsWith('Hardware')) {
            hardware = line.split(':').last.trim();
          }
        }
        
        setState(() {
          _cpuInfo = hardware.isNotEmpty ? hardware : (processor.isNotEmpty ? processor : 'Unknown');
        });
      } else {
        setState(() => _cpuInfo = 'File not accessible');
      }
    } catch (e) {
      setState(() => _cpuInfo = 'Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _loadSystemInfo,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // Header explaining the manual method
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.terminal, color: Colors.amber),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'This tab reads system files directly from /proc (Android only)',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.amber[800],
                        ),
                  ),
                ),
              ],
            ),
          ),

          // Kernel Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'Kernel Information',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          InfoCard(
            icon: Icons.developer_board,
            label: 'Kernel Version',
            value: _kernelVersion,
          ),
          InfoCard(
            icon: Icons.memory,
            label: 'CPU / Hardware',
            value: _cpuInfo,
          ),

          // Memory Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Memory Information',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          InfoCard(
            icon: Icons.sd_storage,
            label: 'Total Memory',
            value: _memTotal,
          ),
          InfoCard(
            icon: Icons.storage,
            label: 'Free Memory',
            value: _memFree,
          ),
          InfoCard(
            icon: Icons.data_usage,
            label: 'Available Memory',
            value: _memAvailable,
          ),

          // File paths reference
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Common System Files',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          _buildFilePathCard('/proc/version', 'Kernel version'),
          _buildFilePathCard('/proc/meminfo', 'Memory information'),
          _buildFilePathCard('/proc/cpuinfo', 'CPU details'),
          _buildFilePathCard('/proc/stat', 'CPU statistics'),
          _buildFilePathCard('/sys/class/thermal/', 'Thermal zones'),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildFilePathCard(String path, String description) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: const Icon(Icons.folder_open, color: Colors.grey),
        title: Text(
          path,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 14,
          ),
        ),
        subtitle: Text(description),
        trailing: IconButton(
          icon: const Icon(Icons.copy),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: path));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Copied: $path'),
                duration: const Duration(seconds: 1),
              ),
            );
          },
        ),
      ),
    );
  }
}
