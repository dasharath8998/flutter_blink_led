import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: BleHomePage(),
    );
  }
}

class BleHomePage extends StatefulWidget {
  const BleHomePage({super.key});

  @override
  State<BleHomePage> createState() => _BleHomePageState();
}

class _BleHomePageState extends State<BleHomePage> {
  final FlutterReactiveBle ble = FlutterReactiveBle();

  StreamSubscription<DiscoveredDevice>? scanSubscription;
  StreamSubscription<ConnectionStateUpdate>? connectionSubscription;

  DiscoveredDevice? esp32Device;

  bool isScanning = false;
  bool isConnected = false;

  static const serviceUuid = "12345678-1234-1234-1234-123456789abc";

  static const characteristicUuid = "87654321-4321-4321-4321-cba987654321";

  QualifiedCharacteristic? ledCharacteristic;

  Future<void> startScan() async {
    setState(() {
      isScanning = true;
    });

    scanSubscription?.cancel();

    scanSubscription = ble
        .scanForDevices(withServices: [], scanMode: ScanMode.lowLatency)
        .listen(
          (device) {
            if (device.name == "ESP32_LED") {
              esp32Device = device;

              scanSubscription?.cancel();

              connectToDevice(device);
            }
          },
          onError: (error) {
            debugPrint(error.toString());
          },
        );
  }

  Future<void> connectToDevice(DiscoveredDevice device) async {
    connectionSubscription?.cancel();

    connectionSubscription = ble
        .connectToDevice(id: device.id)
        .listen(
          (update) {
            if (update.connectionState == DeviceConnectionState.connected) {
              debugPrint("Connected");

              ledCharacteristic = QualifiedCharacteristic(
                serviceId: Uuid.parse(serviceUuid),
                characteristicId: Uuid.parse(characteristicUuid),
                deviceId: device.id,
              );

              setState(() {
                isConnected = true;
              });
            }

            if (update.connectionState == DeviceConnectionState.disconnected) {
              debugPrint("Disconnected");

              setState(() {
                isConnected = false;
              });
            }
          },
          onError: (error) {
            debugPrint(error.toString());
          },
        );
  }

  Future<void> sendCommand(int command) async {
    if (ledCharacteristic == null) return;

    try {
      await ble.writeCharacteristicWithResponse(
        ledCharacteristic!,
        value: [command],
      );

      debugPrint("Sent Command: $command");
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  @override
  void dispose() {
    scanSubscription?.cancel();
    connectionSubscription?.cancel();
    super.dispose();
  }

  Widget buildButton(String title, int command) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isConnected ? () => sendCommand(command) : null,
        child: Text(title),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("ESP32 BLE")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ElevatedButton(
              onPressed: () async {
                final granted = await requestPermissions();

                if (!granted) {
                  debugPrint("Permissions denied");
                  return;
                }

                startScan();
              },
              child: const Text("Scan & Connect"),
            ),

            const SizedBox(height: 20),

            Text(
              isConnected ? "Connected" : "Not Connected",
              style: const TextStyle(fontSize: 18),
            ),

            const SizedBox(height: 30),

            buildButton("Red ON", 1),
            buildButton("Red OFF", 2),

            buildButton("Blue ON", 3),
            buildButton("Blue OFF", 4),

            buildButton("All ON", 5),
            buildButton("All OFF", 6),

            buildButton("Blink Red", 7),
            buildButton("Blink Blue", 8),

            buildButton("Stop Blink", 9),
          ],
        ),
      ),
    );
  }

  Future<bool> requestPermissions() async {
    final bluetoothScan = await Permission.bluetoothScan.request();
    final bluetoothConnect = await Permission.bluetoothConnect.request();
    final location = await Permission.location.request();

    return bluetoothScan.isGranted &&
        bluetoothConnect.isGranted &&
        location.isGranted;
  }
}
