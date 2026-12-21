import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/pages/photo/view.dart';
import 'package:hikari_novel_flutter/widgets/illustration.dart';
import 'package:photo_view/photo_view.dart';

void main() {
  for (final gallery in [false, true]) {
    testWidgets('PhotoPage retries a failed image (gallery=$gallery)', (tester) async {
      addTearDown(Get.reset);
      await tester.pumpWidget(const GetMaterialApp(home: Scaffold()));
      Get.to(
        () => const PhotoPage(),
        arguments: {
          'gallery_mode': gallery,
          'index': 0,
          'list': ['data:invalid'],
          'url': 'data:invalid',
        },
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('图片加载失败，点击重试'));
      await tester.pumpAndSettle();
      expect(tester.widget<PhotoView>(find.byType(PhotoView)).imageProvider, const IllustrationProvider('data:invalid', 1));
      if (gallery) expect(find.text('1 / 1'), findsOneWidget);
    });
  }
}
