import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/app_translations.dart';
import 'package:hikari_novel_flutter/models/reader_shortcuts.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/horizontal_read_page.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/vertical_read_page.dart';
import 'package:hikari_novel_flutter/service/tts_service.dart';

void main() {
  testWidgets('VerticalReadPage renders cleanly on wide desktop viewport', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('zh', 'CN'),
        home: Scaffold(
          body: VerticalReadPage(
            '第一段测试文本内容。\n\n第二段测试文本内容。',
            const [],
            initialOffset: 0,
            padding: const EdgeInsets.all(20),
            style: const TextStyle(fontSize: 18, height: 1.6),
            paraSpacing: 16,
            paraIndent: 2,
            maxContentWidth: 820,
            chapterTitle: '第一章 测试章节',
            onScroll: (_, _) {},
            onPrevChapter: () {},
            onNextChapter: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('第一段测试文本内容'), findsOneWidget);
    expect(find.textContaining('第二段测试文本内容'), findsOneWidget);
  });

  testWidgets('HorizontalReadPage ignores tiny resize constraints without crashing', (tester) async {
    final pageController = PageController();
    addTearDown(pageController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 40,
            height: 40,
            child: HorizontalReadPage(
              '这是一段很长的测试文字，用来确认窗口被拉得很窄时不会崩溃或越界。',
              const [],
              initIndex: 0,
              padding: const EdgeInsets.all(20),
              style: const TextStyle(fontSize: 18, height: 1.5),
              controller: pageController,
              isDualPage: false,
              dualPageSpacing: 20,
              paraSpacing: 12,
              paraIndent: 2,
              onPageChanged: (_, _) {},
              onViewImage: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('TtsService.stop() is a safe no-op when native TTS was never started', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final tts = TtsService();
    await expectLater(tts.stop(), completes);
    expect(tts.isPlaying.value, isFalse);
    expect(tts.isPaused.value, isFalse);
    expect(tts.isSessionActive.value, isFalse);
  });

  test('ReaderShortcutConfig customizes, swaps conflicts, and serializes cleanly', () {
    final defaults = ReaderShortcutConfig.defaults();
    expect(defaults.labelOf(ReaderShortcutAction.toggleFullscreen), 'F11');
    expect(defaults.labelOf(ReaderShortcutAction.toggleSettings), 'S');

    // Rebind settings to K and serialize/deserialize
    final kBinding = ShortcutBinding.fromKey(LogicalKeyboardKey.keyK, ctrl: true);
    final updated = defaults.withBinding(ReaderShortcutAction.toggleSettings, kBinding);
    final restored = ReaderShortcutConfig.fromJsonString(updated.toJsonString());
    expect(restored.bindingOf(ReaderShortcutAction.toggleSettings), kBinding);
    expect(restored.labelOf(ReaderShortcutAction.toggleSettings), 'Ctrl + K');

    // Rebinding catalogue to existing settings key swaps cleanly without duplicate conflict
    final swapped = restored.withBinding(ReaderShortcutAction.toggleCatalogue, kBinding);
    expect(swapped.bindingOf(ReaderShortcutAction.toggleCatalogue), kBinding);
    expect(swapped.bindingOf(ReaderShortcutAction.toggleSettings), defaults.bindingOf(ReaderShortcutAction.toggleCatalogue));
  });
}
