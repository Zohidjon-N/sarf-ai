import 'package:flutter/services.dart';

class SharedContent {
  SharedContent({this.text, this.imagePath, this.failed = false});
  final String? text, imagePath;
  final bool failed;
}

/// Bridge to MainActivity.kt, which receives "Share -> Sarf AI".
class ShareIntent {
  static const _channel = MethodChannel('uz.sarfai/share');

  static void listen(void Function() onShared) => _channel.setMethodCallHandler((_) async {
    onShared();
  });

  /// Returns the waiting content once, or null.
  static Future<SharedContent?> take() async {
    final data = await _channel.invokeMapMethod<String, dynamic>('take');
    if (data == null) return null;
    return SharedContent(
      text: data['text'] as String?,
      imagePath: data['image'] as String?,
      failed: data['error'] == true,
    );
  }
}
