import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NativeGallery {
  static const MethodChannel _channel =
      MethodChannel('com.kahluabear.nothing_gallery/native_gallery');
  static const MethodChannel _trashChannel =
      MethodChannel('com.kahluabear.nothing_gallery/native_trash');

  static Future<String?> scanFile(String path) async {
    try {
      return await _trashChannel.invokeMethod<String>('scanFile', {'path': path});
    } catch (e) {
      debugPrint('scanFile error: $e');
      return null;
    }
  }

  static Future<Map<String, String>> readExif(String path) async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'readExif', {'path': path});
      if (res == null) return {};
      return res.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (e) {
      debugPrint('readExif error: $e');
      return {};
    }
  }

  static Future<String?> reverseGeocode(double lat, double lng) async {
    try {
      return await _channel.invokeMethod<String>(
          'reverseGeocode', {'lat': lat, 'lng': lng});
    } catch (e) {
      debugPrint('reverseGeocode error: $e');
      return null;
    }
  }

  static Future<bool> canAuthenticateBiometric() async {
    try {
      return await _channel.invokeMethod<bool>('canAuthenticateBiometric') ??
          false;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> authenticateBiometric({
    String title = 'Unlock Private Vault',
    String subtitle = 'Authenticate to view locked media',
  }) async {
    try {
      return await _channel.invokeMethod<bool>('authenticateBiometric', {
            'title': title,
            'subtitle': subtitle,
          }) ??
          false;
    } catch (e) {
      debugPrint('authenticateBiometric error: $e');
      return false;
    }
  }

  /// target: 0 = Home Screen, 1 = Lock Screen, 2 = Both
  static Future<bool> setWallpaper(String path, {int target = 2}) async {
    try {
      return await _channel.invokeMethod<bool>('setWallpaper', {
            'path': path,
            'target': target,
          }) ??
          false;
    } catch (e) {
      debugPrint('setWallpaper error: $e');
      return false;
    }
  }

  static Future<bool> openWithExternal(
    String path, {
    String mimeType = 'image/*',
    bool isEdit = false,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('openWithExternal', {
            'path': path,
            'mimeType': mimeType,
            'isEdit': isEdit,
          }) ??
          false;
    } catch (e) {
      debugPrint('openWithExternal error: $e');
      return false;
    }
  }

  static Future<String?> renameFile(String path, String newName) async {
    try {
      return await _channel.invokeMethod<String>('renameFile', {
        'path': path,
        'newName': newName,
      });
    } catch (e) {
      debugPrint('renameFile error: $e');
      return null;
    }
  }

  static Future<bool> stripExifAndCopy(String path, String destPath) async {
    try {
      return await _channel.invokeMethod<bool>('stripExifAndCopy', {
            'path': path,
            'destPath': destPath,
          }) ??
          false;
    } catch (e) {
      debugPrint('stripExifAndCopy error: $e');
      return false;
    }
  }

  static Future<bool> grabVideoFrame(
      String path, int positionMs, String destPath) async {
    try {
      return await _channel.invokeMethod<bool>('grabVideoFrame', {
            'path': path,
            'positionMs': positionMs,
            'destPath': destPath,
          }) ??
          false;
    } catch (e) {
      debugPrint('grabVideoFrame error: $e');
      return false;
    }
  }

  static Future<bool> trimVideo({
    required String path,
    required int startMs,
    required int endMs,
    required bool muteAudio,
    required String destPath,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('trimVideo', {
            'path': path,
            'startMs': startMs,
            'endMs': endMs,
            'muteAudio': muteAudio,
            'destPath': destPath,
          }) ??
          false;
    } catch (e) {
      debugPrint('trimVideo error: $e');
      return false;
    }
  }

  static Future<int> getCacheSize() async {
    try {
      return await _channel.invokeMethod<int>('getCacheSize') ?? 0;
    } catch (e) {
      return 0;
    }
  }

  static Future<bool> clearCache() async {
    try {
      return await _channel.invokeMethod<bool>('clearCache') ?? false;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> setNomedia(String folderPath, bool enable) async {
    try {
      return await _channel.invokeMethod<bool>('setNomedia', {
            'folderPath': folderPath,
            'enable': enable,
          }) ??
          false;
    } catch (e) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> getInitialIntent() async {
    try {
      final res =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('getInitialIntent');
      if (res == null) return {};
      return res.map((k, v) => MapEntry(k.toString(), v));
    } catch (e) {
      return {};
    }
  }

  static Future<bool> finishWithPickedFile(String? path) async {
    try {
      return await _channel.invokeMethod<bool>(
              'finishWithPickedFile', {'path': path}) ??
          false;
    } catch (e) {
      return false;
    }
  }
}
