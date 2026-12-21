import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../service/illustration_http.dart';
import '../common/constants.dart';
import '../common/image_url_helper.dart';

Future<T> loadIllustration<T>(String src, Future<T> Function(Uri) load) async {
  final url = ImageUrlHelper.normalize(src);
  if (url.isEmpty) throw const FormatException('无效的图片地址');
  try {
    return await load(Uri.parse(url));
  } catch (_) {
    final backup = ImageUrlHelper.fallback(url);
    if (backup == url) rethrow;
    return load(Uri.parse(backup));
  }
}

class IllustrationProvider extends ImageProvider<IllustrationProvider> {
  const IllustrationProvider(this.url, [this.attempt = 0]);
  final String url;
  final int attempt;

  @override
  Future<IllustrationProvider> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(IllustrationProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(codec: loadIllustration(url, (uri) => _load(uri, decode)), scale: 1);
  }

  Future<ui.Codec> _load(Uri uri, ImageDecoderCallback decode) async {
    final cache = DefaultCacheManager();
    final key = uri.toString();
    Future<ui.Codec> codec(Uint8List bytes) async => decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    try {
      final cached = await cache.getFileFromCache(key);
      if (cached != null) return await codec(await cached.file.readAsBytes());
    } catch (_) {
      // 旧缓存可能是错误页面或损坏的文件，重新下载。
    }
    final bytes = await downloadIllustration(uri, kUserAgentString);
    final result = await codec(bytes);
    try {
      await cache.putFile(key, bytes);
    } catch (_) {
      // 磁盘写入失败不影响已解码的图片。
    }
    return result;
  }

  @override
  bool operator ==(Object other) => other is IllustrationProvider && url == other.url && attempt == other.attempt;

  @override
  int get hashCode => Object.hash(url, attempt);
}

class IllustrationRetry extends StatelessWidget {
  const IllustrationRetry(this.retry, {super.key});
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Center(
    child: FilledButton.tonalIcon(onPressed: retry, icon: const Icon(Icons.refresh), label: const Text('图片加载失败，点击重试')),
  );
}

class Illustration extends StatefulWidget {
  const Illustration(this.url, {super.key, this.cacheWidth});
  final String url;
  final int? cacheWidth;

  @override
  State<Illustration> createState() => _IllustrationState();
}

class _IllustrationState extends State<Illustration> {
  int attempt = 0;

  @override
  Widget build(BuildContext context) {
    final vertical = widget.cacheWidth != null;
    return Image(
      image: ResizeImage.resizeIfNeeded(widget.cacheWidth, null, IllustrationProvider(widget.url, attempt)),
      width: vertical ? double.infinity : null,
      fit: vertical ? BoxFit.fitWidth : BoxFit.contain,
      frameBuilder: (_, child, frame, _) => frame != null
          ? child
          : SizedBox(
              height: vertical ? 240 : null,
              child: const Center(child: CircularProgressIndicator()),
            ),
      errorBuilder: (_, _, _) => IllustrationRetry(() => setState(() => attempt++)),
    );
  }
}
