import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Sensors Tab for accelerometer and gyroscope data
class SensorsTab extends StatefulWidget {
  const SensorsTab({super.key});

  @override
  State<SensorsTab> createState() => _SensorsTabState();
}

class _SensorsTabState extends State<SensorsTab> {
  // Accelerometer data
  double _accelX = 0, _accelY = 0, _accelZ = 0;
  
  // User Accelerometer data (without gravity)
  double _userAccelX = 0, _userAccelY = 0, _userAccelZ = 0;
  
  // Gyroscope data
  double _gyroX = 0, _gyroY = 0, _gyroZ = 0;
  
  // Magnetometer data
  double _magX = 0, _magY = 0, _magZ = 0;

  StreamSubscription<AccelerometerEvent>? _accelSubscription;
  StreamSubscription<UserAccelerometerEvent>? _userAccelSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroSubscription;
  StreamSubscription<MagnetometerEvent>? _magSubscription;

  @override
  void initState() {
    super.initState();
    _initSensors();
  }

  void _initSensors() {
    // Accelerometer (includes gravity)
    _accelSubscription = accelerometerEventStream().listen(
      (AccelerometerEvent event) {
        setState(() {
          _accelX = event.x;
          _accelY = event.y;
          _accelZ = event.z;
        });
      },
      onError: (error) {
        debugPrint('Accelerometer error: $error');
      },
    );

    // User Accelerometer (without gravity)
    _userAccelSubscription = userAccelerometerEventStream().listen(
      (UserAccelerometerEvent event) {
        setState(() {
          _userAccelX = event.x;
          _userAccelY = event.y;
          _userAccelZ = event.z;
        });
      },
      onError: (error) {
        debugPrint('User Accelerometer error: $error');
      },
    );

    // Gyroscope
    _gyroSubscription = gyroscopeEventStream().listen(
      (GyroscopeEvent event) {
        setState(() {
          _gyroX = event.x;
          _gyroY = event.y;
          _gyroZ = event.z;
        });
      },
      onError: (error) {
        debugPrint('Gyroscope error: $error');
      },
    );

    // Magnetometer
    _magSubscription = magnetometerEventStream().listen(
      (MagnetometerEvent event) {
        setState(() {
          _magX = event.x;
          _magY = event.y;
          _magZ = event.z;
        });
      },
      onError: (error) {
        debugPrint('Magnetometer error: $error');
      },
    );
  }

  @override
  void dispose() {
    _accelSubscription?.cancel();
    _userAccelSubscription?.cancel();
    _gyroSubscription?.cancel();
    _magSubscription?.cancel();
    super.dispose();
  }

  String _formatValue(double value) {
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Accelerometer Section
          _buildSectionHeader(context, 'Accelerometer', Icons.speed),
          _buildSensorCard(
            context,
            'Includes Gravity (m/s²)',
            _accelX,
            _accelY,
            _accelZ,
            Colors.blue,
          ),

          // User Accelerometer Section
          _buildSectionHeader(context, 'User Accelerometer', Icons.directions_run),
          _buildSensorCard(
            context,
            'Without Gravity (m/s²)',
            _userAccelX,
            _userAccelY,
            _userAccelZ,
            Colors.green,
          ),

          // Gyroscope Section
          _buildSectionHeader(context, 'Gyroscope', Icons.rotate_right),
          _buildSensorCard(
            context,
            'Rotation Rate (rad/s)',
            _gyroX,
            _gyroY,
            _gyroZ,
            Colors.orange,
          ),

          // Magnetometer Section
          _buildSectionHeader(context, 'Magnetometer', Icons.explore),
          _buildSensorCard(
            context,
            'Magnetic Field (µT)',
            _magX,
            _magY,
            _magZ,
            Colors.purple,
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Icon(icon, color: Theme.of(context).primaryColor),
          const SizedBox(width: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildSensorCard(
    BuildContext context,
    String subtitle,
    double x,
    double y,
    double z,
    Color color,
  ) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildAxisValue('X', x, color),
                const SizedBox(width: 8),
                _buildAxisValue('Y', y, color),
                const SizedBox(width: 8),
                _buildAxisValue('Z', z, color),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAxisValue(String axis, double value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              axis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatValue(value),
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
