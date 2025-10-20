import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:background_location/background_location.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

void main() => runApp(MyApp());

class MyApp extends StatefulWidget {
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String latitude = '...';
  String longitude = '...';
  String permissionStatus = 'Checking permissions...';
  bool? serviceRunning;
  Timer? cacheCleanerTimer;
  final dio = Dio();

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      requestPermissions();
    } else {
      startBackgroundLocation();
    }

    // Har 10 daqiqada eski keshni tekshirib o‘chirish
    cacheCleanerTimer = Timer.periodic(const Duration(minutes: 10), (_) {
      _cleanOldCache();
    });
  }

  Future<void> requestPermissions() async {
    var status = await Permission.location.request();
    if (status.isGranted) {
      if (await Permission.locationAlways.isDenied) {
        await Permission.locationAlways.request();
      }
      setState(() => permissionStatus = 'Permission granted');
      startBackgroundLocation();
    } else {
      setState(() => permissionStatus = 'Permission denied');
    }
  }

  void startBackgroundLocation() {
    BackgroundLocation.isServiceRunning().then((isRunning) {
      setState(() => serviceRunning = isRunning);
      debugPrint('Service running: $isRunning');
    });

    BackgroundLocation.setAndroidNotification(
      title: 'Location Tracking',
      message: 'Running in background...',
      icon: '@mipmap/ic_launcher',
    );

    // Android uchun interval minimal qilindi, faqat distanceFilter ishlaydi
    BackgroundLocation.setAndroidConfiguration(30000); 
    BackgroundLocation.startLocationService(distanceFilter: 20);

    BackgroundLocation.getLocationUpdates((location) async {
      setState(() {
        latitude = location.latitude.toString();
        longitude = location.longitude.toString();
      });

      debugPrint(
        "Location update: lat=${location.latitude}, lon=${location.longitude}",
      );

      if (location.latitude != null) {
        await _handleLocation(location.latitude!, location.longitude!);
      }
    });
  }

  Future<void> _handleLocation(double lat, double lon) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;

    final connectivity = await Connectivity().checkConnectivity();
    if (connectivity == ConnectivityResult.none) {
      // Internet yo‘q → keshga saqlash
      final cachedData = prefs.getStringList('cached_locations') ?? [];
      cachedData.add(jsonEncode({'lat': lat, 'lon': lon, 'timestamp': now}));
      await prefs.setStringList('cached_locations', cachedData);
      debugPrint('Location cached: lat=$lat, lon=$lon');
      return;
    }

    // Internet bor → backendga yuborish
    try {
      await dio.post(
        'https://your-backend-url.com/api/location',
        data: {'lat': lat, 'lon': lon},
      );
      debugPrint('Location sent to backend: lat=$lat, lon=$lon');

      // eski keshni ham yuborib tozalash
      final cachedData = prefs.getStringList('cached_locations') ?? [];
      for (final item in cachedData) {
        final data = jsonDecode(item);
        await dio.post(
          'https://your-backend-url.com/api/location',
          data: {'lat': data['lat'], 'lon': data['lon']},
        );
        debugPrint(
          'Cached location sent: lat=${data['lat']}, lon=${data['lon']}',
        );
      }
      await prefs.remove('cached_locations');
    } catch (e) {
      debugPrint('Backendga yuborishda xatolik: $e');
    }
  }

  Future<void> _cleanOldCache() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedData = prefs.getStringList('cached_locations') ?? [];
    final now = DateTime.now().millisecondsSinceEpoch;
    const expiration = 5 * 60 * 60 * 1000; // 5 soat

    final fresh = cachedData.where((item) {
      final data = jsonDecode(item);
      return now - (data['timestamp'] as int) < expiration;
    }).toList();

    if (fresh.length != cachedData.length) {
      await prefs.setStringList('cached_locations', fresh);
      debugPrint('Eski location ma’lumotlar tozalandi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: const Text('Live Location Tracker'),
          backgroundColor: Colors.indigo,
          centerTitle: true,
          elevation: 2,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (Platform.isAndroid) _statusCard(),
                const SizedBox(height: 40),
                _coordCard('Latitude', latitude),
                _coordCard('Longitude', longitude),
                const SizedBox(height: 30),
                ElevatedButton.icon(
                  onPressed: requestPermissions,
                  icon: Icon(Icons.location_on, color: Colors.white),
                  label: Text(
                    'Refresh Permission',
                    style: TextStyle(fontSize: 18, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.indigo,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: permissionStatus.contains('granted')
            ? Colors.green[100]
            : Colors.red[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            permissionStatus.contains('granted')
                ? Icons.check_circle
                : Icons.warning_amber,
            color: permissionStatus.contains('granted')
                ? Colors.green
                : Colors.red,
          ),
          const SizedBox(width: 10),
          Text(
            permissionStatus,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _coordCard(String title, String value) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                color: Colors.indigo,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    cacheCleanerTimer?.cancel();
    BackgroundLocation.stopLocationService();
    super.dispose();
  }
}
