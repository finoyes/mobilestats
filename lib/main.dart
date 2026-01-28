import 'package:flutter/material.dart';
import 'tabs/cpu_tab.dart';
import 'tabs/battery_tab.dart';
import 'tabs/device_tab.dart';
import 'tabs/sensors_tab.dart';
import 'tabs/system_tab.dart';

void main() {
  runApp(const MobileStatApp());
}

class MobileStatApp extends StatelessWidget {
  const MobileStatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MobileStat',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
      ),
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _tabs = const [
    DeviceTab(),
    CpuTab(),
    BatteryTab(),
    SensorsTab(),
    SystemTab(),
  ];

  final List<NavigationDestination> _destinations = const [
    NavigationDestination(
      icon: Icon(Icons.phone_android_outlined),
      selectedIcon: Icon(Icons.phone_android),
      label: 'Device',
    ),
    NavigationDestination(
      icon: Icon(Icons.memory_outlined),
      selectedIcon: Icon(Icons.memory),
      label: 'CPU',
    ),
    NavigationDestination(
      icon: Icon(Icons.battery_std_outlined),
      selectedIcon: Icon(Icons.battery_std),
      label: 'Battery',
    ),
    NavigationDestination(
      icon: Icon(Icons.sensors_outlined),
      selectedIcon: Icon(Icons.sensors),
      label: 'Sensors',
    ),
    NavigationDestination(
      icon: Icon(Icons.terminal_outlined),
      selectedIcon: Icon(Icons.terminal),
      label: 'System',
    ),
  ];

  String _getAppBarTitle() {
    switch (_currentIndex) {
      case 0:
        return 'Device Info';
      case 1:
        return 'CPU Monitor';
      case 2:
        return 'Battery';
      case 3:
        return 'Sensors';
      case 4:
        return 'System Files';
      default:
        return 'MobileStat';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_getAppBarTitle()),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              showAboutDialog(
                context: context,
                applicationName: 'MobileStat',
                applicationVersion: '1.0.0',
                applicationIcon: const Icon(Icons.analytics, size: 48),
                children: [
                  const Text(
                    'A comprehensive mobile device statistics app built with Flutter.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Features:\n'
                    '• Real-time CPU monitoring\n'
                    '• Battery health tracking\n'
                    '• Device information\n'
                    '• Sensor data (accelerometer, gyroscope)\n'
                    '• Direct system file access',
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: _tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: _destinations,
      ),
    );
  }
}

