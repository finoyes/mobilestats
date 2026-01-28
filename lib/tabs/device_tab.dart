import 'dart:io';
import 'package:flutter/material.dart';
import 'package:device_info_plus/device_info_plus.dart';
import '../widgets/info_card.dart';

/// Device Info Tab showing static device information
class DeviceTab extends StatefulWidget {
  const DeviceTab({super.key});

  @override
  State<DeviceTab> createState() => _DeviceTabState();
}

class _DeviceTabState extends State<DeviceTab> {
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  Map<String, String> _deviceData = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDeviceInfo();
  }

  Future<void> _loadDeviceInfo() async {
    setState(() => _isLoading = true);
    
    try {
      if (Platform.isAndroid) {
        final androidInfo = await _deviceInfo.androidInfo;
        _deviceData = {
          'Brand': androidInfo.brand,
          'Model': androidInfo.model,
          'Device': androidInfo.device,
          'Hardware': androidInfo.hardware,
          'Manufacturer': androidInfo.manufacturer,
          'Product': androidInfo.product,
          'Android Version': androidInfo.version.release,
          'SDK Level': androidInfo.version.sdkInt.toString(),
          'Security Patch': androidInfo.version.securityPatch ?? 'N/A',
          'Device ID': androidInfo.id,
          'Board': androidInfo.board,
          'Bootloader': androidInfo.bootloader,
          'Display': androidInfo.display,
          'Fingerprint': androidInfo.fingerprint,
          'Host': androidInfo.host,
          'Is Physical Device': androidInfo.isPhysicalDevice.toString(),
        };
      } else if (Platform.isIOS) {
        final iosInfo = await _deviceInfo.iosInfo;
        _deviceData = {
          'Name': iosInfo.name,
          'Model': iosInfo.model,
          'System Name': iosInfo.systemName,
          'System Version': iosInfo.systemVersion,
          'Identifier': iosInfo.identifierForVendor ?? 'N/A',
          'Is Physical Device': iosInfo.isPhysicalDevice.toString(),
        };
      } else {
        _deviceData = {'Platform': 'Unsupported platform'};
      }
    } catch (e) {
      _deviceData = {'Error': e.toString()};
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  IconData _getIconForKey(String key) {
    final keyLower = key.toLowerCase();
    if (keyLower.contains('brand') || keyLower.contains('manufacturer')) {
      return Icons.business;
    }
    if (keyLower.contains('model') || keyLower.contains('device')) {
      return Icons.phone_android;
    }
    if (keyLower.contains('version') || keyLower.contains('sdk')) {
      return Icons.android;
    }
    if (keyLower.contains('id') || keyLower.contains('fingerprint')) {
      return Icons.fingerprint;
    }
    if (keyLower.contains('security')) {
      return Icons.security;
    }
    if (keyLower.contains('hardware') || keyLower.contains('board')) {
      return Icons.memory;
    }
    return Icons.info_outline;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: _loadDeviceInfo,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // Header
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Theme.of(context).primaryColor,
                  Theme.of(context).primaryColor.withValues(alpha: 0.7),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Platform.isAndroid ? Icons.android : Icons.apple,
                  size: 48,
                  color: Colors.white,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _deviceData['Brand'] ?? _deviceData['Name'] ?? 'Device',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        _deviceData['Model'] ?? 'Unknown Model',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Device Info Cards
          ..._deviceData.entries.map((entry) => InfoCard(
                icon: _getIconForKey(entry.key),
                label: entry.key,
                value: entry.value,
              )),

          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
