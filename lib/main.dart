import 'package:background_location/background_location.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

void main() => runApp(MyApp());

class MyApp extends StatefulWidget {
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  String latitude = 'waiting...';
  String longitude = 'waiting...';
  String altitude = 'waiting...';
  String accuracy = 'waiting...';
  String bearing = 'waiting...';
  String speed = 'waiting...';
  String time = 'waiting...';
  bool? serviceRunning;
  String permissionStatus = 'Checking permissions...';

  @override
  void initState() {
    super.initState();
    requestPermissions();
  }

  Future<void> requestPermissions() async {
    // Location permission so'rash
    var status = await Permission.location.request();
    
    if (status.isGranted) {
      // Android 10+ uchun background location permission
      if (await Permission.locationAlways.isDenied) {
        await Permission.locationAlways.request();
      }
      
      setState(() {
        permissionStatus = 'Permission granted';
      });
      
      // Permission berilgandan keyin location service ni boshlash
      startBackgroundLocation();
    } else {
      setState(() {
        permissionStatus = 'Permission denied! Please enable location.';
      });
    }
  }

  void startBackgroundLocation() {
    BackgroundLocation.isServiceRunning().then((isRunning) {
      print('Service running: $isRunning');
      setState(() {
        serviceRunning = isRunning;
      });
    });

    BackgroundLocation.setAndroidNotification(
      title: 'Background Location',
      message: 'Tracking your location',
      icon: '@mipmap/ic_launcher',
    );

    BackgroundLocation.setAndroidConfiguration(1000);

    BackgroundLocation.startLocationService(distanceFilter: 10);

    BackgroundLocation.getLocationUpdates((location) {
      print("Location is ${location.toMap()}");
      setState(() {
        latitude = location.latitude.toString();
        longitude = location.longitude.toString();
        accuracy = location.accuracy.toString();
        altitude = location.altitude.toString();
        bearing = location.bearing.toString();
        speed = location.speed.toString();
        time = DateTime.fromMillisecondsSinceEpoch(
          location.time!.toInt(),
        ).toString();
      });
      print('''
        Latitude:  $latitude
        Longitude: $longitude
        Altitude: $altitude
        Accuracy: $accuracy
        Bearing:  $bearing
        Speed: $speed
        Time: $time
        IsServiceRunning: $serviceRunning
      ''');
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Background Location Service'),
          backgroundColor: Colors.blue,
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  permissionStatus,
                  style: TextStyle(
                    fontSize: 16,
                    color: permissionStatus.contains('granted')
                        ? Colors.green
                        : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                locationData('Latitude: $latitude'),
                locationData('Longitude: $longitude'),
                locationData('Altitude: $altitude'),
                locationData('Accuracy: $accuracy'),
                locationData('Bearing: $bearing'),
                locationData('Speed: $speed'),
                locationData('Time: $time'),
                locationData('IsServiceRunning: $serviceRunning'),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: requestPermissions,
                  child: const Text('Request Permission Again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget locationData(String data) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        data,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        textAlign: TextAlign.center,
      ),
    );
  }

  @override
  void dispose() {
    BackgroundLocation.stopLocationService();
    super.dispose();
  }
}