import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/app_translations.dart';
import 'package:hikari_novel_flutter/models/dual_page_mode.dart';
import 'package:hikari_novel_flutter/models/reader_direction.dart';
import 'package:hikari_novel_flutter/models/reader_shortcuts.dart';
import 'package:hikari_novel_flutter/pages/main/controller.dart';
import 'package:hikari_novel_flutter/pages/main/view.dart';
import 'package:hikari_novel_flutter/pages/reader/reader_settings_controller.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/horizontal_read_page.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/vertical_read_page.dart';
import 'package:hikari_novel_flutter/router/app_sub_router.dart';
import 'package:hikari_novel_flutter/router/route_path.dart';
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

  testWidgets('Desktop right-pane back arrow immediately returns to single pane after switching top-level pages', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    Get.reset();
    AppSubRouter.currentContentRouteName = RoutePath.logo;
    AppSubRouter.contentStackDepth = 0;
    AppSubRouter.isReplacingRoot = false;

    final mainController = _TestMainController();
    Get.put<MainController>(mainController);
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      AppSubRouter.currentContentRouteName = RoutePath.logo;
      AppSubRouter.contentStackDepth = 0;
      AppSubRouter.isReplacingRoot = false;
      Get.reset();
    });

    await tester.pumpWidget(
      GetMaterialApp(
        home: Navigator(
          key: AppSubRouter.subNavigatorKey,
          initialRoute: RoutePath.logo,
          observers: [SubNavigatorObserver()],
          onGenerateRoute: (settings) {
            return GetPageRoute(
              settings: settings,
              page: () => Scaffold(
                appBar: AppBar(title: Text(settings.name ?? '')),
                body: Center(child: Text('page:${settings.name}')),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open novel detail from left pane -> dual pane active
    AppSubRouter.toNovelDetail(aid: '100', resetStack: true);
    await tester.pumpAndSettle();
    expect(mainController.showContent.value, isTrue);
    expect(AppSubRouter.contentStackDepth, 1);

    // Switch to setting from left rail -> replaces root instead of stacking
    AppSubRouter.toSetting();
    await tester.pumpAndSettle();
    expect(mainController.showContent.value, isTrue);
    expect(AppSubRouter.currentContentRouteName, RoutePath.setting);
    expect(AppSubRouter.contentStackDepth, 1);

    // Clicking the single back arrow immediately collapses dual pane back to single pane
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(mainController.showContent.value, isFalse);
    expect(AppSubRouter.currentContentRouteName, RoutePath.logo);
    expect(AppSubRouter.contentStackDepth, 0);

    // Drilling into a child page inside right pane still pops step-by-step back to single pane
    AppSubRouter.toNovelDetail(aid: '200', resetStack: true);
    await tester.pumpAndSettle();
    AppSubRouter.toComment(aid: '200');
    await tester.pumpAndSettle();
    expect(AppSubRouter.contentStackDepth, 2);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(mainController.showContent.value, isTrue);
    expect(AppSubRouter.currentContentRouteName, RoutePath.novelDetail);
    expect(AppSubRouter.contentStackDepth, 1);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(mainController.showContent.value, isFalse);
    expect(AppSubRouter.contentStackDepth, 0);
  });

  test('ReaderSettingsState.copyWith clears nullable theme colors and images', () {
    final base = ReaderSettingsState(
      direction: ReaderDirection.upToDown,
      pageTurningAnimation: false,
      volumeKeyPageTurning: false,
      wakeLock: false,
      dualPageMode: DualPageMode.auto,
      dualPageSpacing: 20,
      immersionMode: false,
      showStatusBar: true,
      fontSize: 18,
      lineSpacing: 1.6,
      leftMargin: 20,
      topMargin: 20,
      rightMargin: 20,
      bottomMargin: 20,
      textColor: Colors.black,
      bgColor: Colors.white,
      textStyleFilePath: '/tmp/a.ttf',
      textFamily: 'TestFont',
      bgImagePath: '/tmp/bg.png',
      readerDayBgImage: '/tmp/day.png',
      readerNightBgImage: '/tmp/night.png',
      readerDayTextColor: Colors.black,
      readerNightTextColor: Colors.white,
      readerDayBgColor: Colors.white,
      readerNightBgColor: Colors.black,
      readerParaIndent: 2,
      readerParaSpacing: 16,
      readerBottomStatusBarHorizontalSpacing: 10,
      maxContentWidth: 820,
    );

    final cleared = base.copyWith(
      clearTextFamily: true,
      clearTextStyleFilePath: true,
      clearReaderDayTextColor: true,
      clearReaderNightTextColor: true,
      clearReaderDayBgColor: true,
      clearReaderNightBgColor: true,
      clearReaderDayBgImage: true,
      clearReaderNightBgImage: true,
    );
    expect(cleared.textFamily, isNull);
    expect(cleared.textStyleFilePath, isNull);
    expect(cleared.readerDayTextColor, isNull);
    expect(cleared.readerNightTextColor, isNull);
    expect(cleared.readerDayBgColor, isNull);
    expect(cleared.readerNightBgColor, isNull);
    expect(cleared.readerDayBgImage, isNull);
    expect(cleared.readerNightBgImage, isNull);
  });
}

class _TestMainController extends GetxController implements MainController {
  @override
  RxBool showContent = false.obs;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
