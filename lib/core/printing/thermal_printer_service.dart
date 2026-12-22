import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

class ThermalPrinterService {
  const ThermalPrinterService._();

  static Future<bool> ensurePermissions() async {
    final statuses = await <Permission>[
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();
    final granted = statuses.values.every(
      (status) => status.isGranted || status.isLimited,
    );
    if (granted) {
      return true;
    }
    // Fall back to location permission for older Android stacks.
    final location = await Permission.locationWhenInUse.request();
    return location.isGranted || location.isLimited;
  }

  static Future<List<BluetoothInfo>> pairedDevices() async {
    if (!await ensurePermissions()) {
      return const <BluetoothInfo>[];
    }
    return PrintBluetoothThermal.pairedBluetooths;
  }

  static Future<bool> connect(String macAddress) async {
    if (macAddress.trim().isEmpty) {
      return false;
    }
    if (!await ensurePermissions()) {
      return false;
    }
    return PrintBluetoothThermal.connect(macPrinterAddress: macAddress.trim());
  }

  static Future<bool> isConnected() {
    return PrintBluetoothThermal.connectionStatus;
  }

  static Future<bool> printBytes(List<int> bytes) async {
    if (!await PrintBluetoothThermal.connectionStatus) {
      return false;
    }
    return PrintBluetoothThermal.writeBytes(bytes);
  }

  static Future<bool> disconnect() {
    return PrintBluetoothThermal.disconnect;
  }
}
