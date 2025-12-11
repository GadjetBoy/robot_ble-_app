// ================ IMPORT SECTION ===================
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

// ================ MAIN FUNCTION ====================
void main() {
  runApp(const MyApp()); // This stays the same
}

// ================ MAIN APP WIDGET =================
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Robot BLE Controller', // Changed from 'Flutter Hello World'
      theme: ThemeData.dark(), // Changed from blue theme to dark
      home: const BleHome(), // Changed from MyHomePage to BleHome
    );
  }
}

// ==================== BLE UUIDs ====================
final Guid serviceUuid = Guid("cb341ded-25f3-244f-11ac-7ebc1a247a86");
final Guid rxCharUuid = Guid("0000ff02-0000-1000-8000-00805f9b34fb");

// ================ BLE HOME PAGE ====================
class BleHome extends StatefulWidget {
  const BleHome({super.key});

  @override
  State<BleHome> createState() => _BleHomeState();
}

class _BleHomeState extends State<BleHome> {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _txChar;
  List<double> floatValues = List.filled(16, 0.0);
  int controlByte = 0;
  bool isConnected = false;

  // BLE Scan function
  void scanAndConnect() async {
    FlutterBluePlus.startScan(timeout: const Duration(seconds: 4));

    FlutterBluePlus.scanResults.listen((results) async {
      for (ScanResult r in results) {
        if (r.advertisementData.serviceUuids.contains(serviceUuid.toString())) {
          FlutterBluePlus.stopScan();
          _device = r.device;
          await _device!.connect(autoConnect: false);
          setState(() => isConnected = true);
          discoverServices();
          break;
        }
      }
    });
  }

  // Discover services
  void discoverServices() async {
    List<BluetoothService> services = await _device!.discoverServices();

    for (var s in services) {
      if (s.uuid == serviceUuid) {
        for (var c in s.characteristics) {
          if (c.uuid == rxCharUuid) {
            _txChar = c;
            debugPrint("RX characteristic found!");
          }
        }
      }
    }
  }

  // Build packet
  Uint8List buildPacket() {
    final buffer = BytesBuilder();
    buffer.addByte(0xA5);
    buffer.addByte(controlByte);

    for (double f in floatValues) {
      final bd = ByteData(4);
      bd.setFloat32(0, f, Endian.little);
      buffer.add(bd.buffer.asUint8List());
    }

    buffer.addByte(0xAA);
    buffer.addByte(0x5A);
    return buffer.toBytes();
  }

  // Send packet
  void sendPacket() async {
    if (_txChar != null) {
      Uint8List packet = buildPacket();
      await _txChar!.write(packet, withoutResponse: true);
    }
  }

  // Control button builder
  Widget controlButton(String label, int value) {
    return ElevatedButton(
      onPressed: () {
        setState(() => controlByte = value);
        sendPacket();
      },
      child: Text(label),
    );
  }

  // ================ UI BUILD ======================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title:
            Text(isConnected ? "Connected to Robot" : "Robot BLE Controller"),
        actions: [
          IconButton(
            icon: const Icon(Icons.bluetooth_searching),
            onPressed: scanAndConnect,
          )
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 20),

            // Control buttons
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                controlButton("Forward", 1),
                controlButton("Backward", 2),
                controlButton("Left", 3),
                controlButton("Right", 4),
                controlButton("Stop", 0),
              ],
            ),

            const Divider(height: 40),

            // 16 float sliders
            Column(
              children: List.generate(16, (i) {
                return Column(
                  children: [
                    Text("Float $i: ${floatValues[i].toStringAsFixed(2)}"),
                    Slider(
                      min: -10,
                      max: 10,
                      value: floatValues[i],
                      onChanged: (val) {
                        setState(() {
                          floatValues[i] = val;
                        });
                      },
                    ),
                  ],
                );
              }),
            ),

            const SizedBox(height: 20),

            // Send button
            ElevatedButton(
              onPressed: sendPacket,
              child: const Text("SEND PACKET"),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
