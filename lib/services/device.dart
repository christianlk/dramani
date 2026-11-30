import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:android_id/android_id.dart';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stable identifier of this phone/computer, hashed before it leaves the device.
/// Android: ANDROID_ID (survives reinstall). iOS: UUID kept in the Keychain (survives reinstall).
/// Windows: machine id.
class DeviceId {
  static String? _cached;
  static const _salt = 'dramani-v1';
  static const _storage = FlutterSecureStorage();

  static String get platform =>
      Platform.isAndroid ? 'android' : Platform.isIOS ? 'ios' : Platform.isWindows ? 'windows' : Platform.operatingSystem;

  static Future<String> hash() async {
    if (_cached != null) return _cached!;
    String raw = '';
    try {
      if (Platform.isAndroid) {
        raw = await const AndroidId().getId() ?? '';
        final info = await DeviceInfoPlugin().androidInfo;
        raw = '$raw|${info.manufacturer}|${info.model}';
      } else if (Platform.isWindows) {
        final info = await DeviceInfoPlugin().windowsInfo;
        raw = info.deviceId;
      }
    } catch (_) {}
    if (raw.replaceAll('|', '').isEmpty || Platform.isIOS) {
      // Keychain-backed id (iOS keeps it across reinstalls).
      var stored = await _storage.read(key: 'device_uuid');
      if (stored == null) {
        final r = Random.secure();
        stored = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
        await _storage.write(key: 'device_uuid', value: stored);
      }
      raw = '${Platform.operatingSystem}|$stored';
    }
    _cached = sha256.convert(utf8.encode('$_salt|$raw')).toString();
    return _cached!;
  }
}
