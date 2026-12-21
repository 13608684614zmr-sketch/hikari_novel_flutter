import 'dart:io';
import 'dart:typed_data';

import 'package:win32_registry/win32_registry.dart';

String? httpsProxy(String settings) {
  for (final entry in settings.split(';')) {
    final parts = entry.trim().split('=');
    if (parts.length > 1 && parts.first.toLowerCase() != 'https') continue;
    final address = parts.last.trim();
    if (RegExp(r'^[a-zA-Z0-9.-]+:[0-9]+$').hasMatch(address)) return 'PROXY $address';
  }
  return null;
}

String? _windowsProxy(Uri uri) {
  if (!Platform.isWindows || !const {'pic.777743.xyz', 'pic.wenku8.com'}.contains(uri.host)) return null;
  if (Platform.environment.keys.any((key) => ['https_proxy', 'no_proxy'].contains(key.toLowerCase()))) return null;
  try {
    final key = CURRENT_USER.open(r'Software\Microsoft\Windows\CurrentVersion\Internet Settings');
    try {
      if (key.getInt('ProxyEnable') != 1) return null;
      for (final pattern in (key.getString('ProxyOverride') ?? '').split(';')) {
        final host = pattern.trim().toLowerCase();
        if (host == '*' || host == uri.host || (host.startsWith('*.') && uri.host.endsWith(host.substring(1)))) return null;
      }
      return httpsProxy(key.getString('ProxyServer') ?? '');
    } finally {
      key.close();
    }
  } catch (_) {
    return null;
  }
}

Future<Uint8List> downloadIllustration(Uri uri, String userAgent) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
  final proxy = _windowsProxy(uri);
  if (proxy != null) client.findProxy = (_) => proxy;
  Future<Uint8List> request() async {
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.userAgentHeader, userAgent);
    final response = await req.close();
    if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}', uri: uri);
    final bytes = BytesBuilder(copy: false);
    await response.forEach(bytes.add);
    return bytes.takeBytes();
  }

  try {
    return await request().timeout(const Duration(seconds: 18));
  } finally {
    client.close(force: true);
  }
}
