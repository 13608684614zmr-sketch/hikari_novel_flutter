import 'package:enough_convert/enough_convert.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

bool get kIsDesktopPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux);

extension Controller on GetInterface {
  T findOrPut<T>(T Function() creator) {
    try {
      return Get.find<T>();
    } catch (_) {
      final instance = creator();
      Get.put<T>(instance);
      return instance;
    }
  }
}

extension ScreenInfo on BuildContext {
  bool get isDesktop => kIsDesktopPlatform;

  bool isLargeScreen() {
    final size = MediaQuery.sizeOf(this);
    if (kIsDesktopPlatform) {
      return size.width >= 840;
    }
    return size.width > size.height;
  }

  bool isTabletLikeScreen() => MediaQuery.sizeOf(this).shortestSide >= 600;

  bool shouldAutoUseDualPage() {
    final size = MediaQuery.sizeOf(this);
    return size.shortestSide >= 600 && size.width > size.height;
  }
}

extension UrlEncodingIfNotAscii on String {
  String gbkUrlEncodingIfNotAscii() {
    final bytes = GbkCodec().encode(this);
    return _encode(bytes);
  }

  String big5UrlEncodingIfNotAscii() {
    final bytes = Big5Codec().encode(this);
    return _encode(bytes);
  }

  // 只对非 ASCII 字节进行 %XX 编码
  String _encode(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      if (byte >= 0x00 && byte <= 0x7F) {
        // ASCII字符不编码
        buffer.write(String.fromCharCode(byte));
      } else {
        // 非ASCII字符转成 %XX 大写十六进制
        buffer.write('%${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      }
    }
    return buffer.toString();
  }
}
