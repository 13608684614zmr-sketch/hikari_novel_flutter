import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hikari_novel_flutter/common/image_url_helper.dart';
import 'package:hikari_novel_flutter/parser/parser.dart';
import 'package:hikari_novel_flutter/service/illustration_http.dart';
import 'package:hikari_novel_flutter/widgets/illustration.dart';

void main() {
  const mirror = 'https://pic.777743.xyz/2/a.jpg?q=1';
  const backup = 'https://pic.wenku8.com/2/a.jpg?q=1';

  test('normalizes chapter image sources without rewriting mirror hosts', () {
    expect(ImageUrlHelper.normalize(' //pic.777743.xyz/2/a.jpg?q=1 '), mirror);
    expect(ImageUrlHelper.normalize('http://pic.777743.xyz/2/a.jpg?q=1#x'), mirror);
    expect(ImageUrlHelper.normalize('/2/a.jpg?q=1'), backup);
    expect(ImageUrlHelper.normalize('2/a.jpg?q=1'), backup);
    expect(ImageUrlHelper.normalize('data:image/png;base64,xyz'), isEmpty);
    expect(ImageUrlHelper.normalize('  '), isEmpty);
    expect(ImageUrlHelper.fallback(mirror), backup);
    expect(ImageUrlHelper.fallback(backup), backup);
    const other = 'https://pic.777743.xyz.example.org/a.jpg';
    expect(ImageUrlHelper.fallback(other), other);
  });

  test('parses old HTML and nested lazy images in order', () {
    final chapter = Parser.getContent('''
      <div id="content">正文<img src="$mirror">
        <ul id="contentdp"><li><img src="/skip"></li></ul>
        <p><a><IMG data-src="/2/a.jpg?q=1" src="placeholder.gif"></a></p>
        <img data-original="//example.org/b.jpg?a=1&amp;b=2">
        <img data-src=" " src="/c.jpg"><img src="data:image/gif;base64,xyz">
      </div><img src="/outside">
    ''');
    expect(chapter.text, '正文');
    expect(chapter.images, [mirror, backup, 'https://example.org/b.jpg?a=1&b=2', 'https://pic.wenku8.com/c.jpg']);
  });

  test('tries backup only on failure and propagates final error', () async {
    final calls = <String>[];
    Future<String> fetch(Uri uri) async {
      calls.add(uri.toString());
      if (calls.length == 1) throw TimeoutException('timeout');
      return uri.toString();
    }

    expect(await loadIllustration(mirror, fetch), backup);
    expect(calls, [mirror, backup]);
    expect(await loadIllustration(mirror, fetch), mirror);
    expect(calls.length, 3);
    calls.clear();
    await expectLater(loadIllustration(backup, fetch), throwsA(isA<TimeoutException>()));
    expect(calls, [backup]);
  });

  test('selects manual Windows HTTPS proxy', () {
    expect(httpsProxy('127.0.0.1:7890'), 'PROXY 127.0.0.1:7890');
    expect(httpsProxy('http=localhost:80;https=localhost:8080'), 'PROXY localhost:8080');
    expect(httpsProxy('http=localhost:80'), isNull);
  });

  testWidgets('retry creates a new image request', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Illustration('data:invalid'))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('图片加载失败，点击重试'));
    await tester.pumpAndSettle();
    expect(tester.widget<Image>(find.byType(Image)).image, const IllustrationProvider('data:invalid', 1));
  });
}
