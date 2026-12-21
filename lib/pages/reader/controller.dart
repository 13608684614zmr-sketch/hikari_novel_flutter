import 'dart:async';
import 'dart:io';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/constants.dart';
import 'package:hikari_novel_flutter/common/extension.dart';
import 'package:hikari_novel_flutter/models/dual_page_mode.dart';
import 'package:hikari_novel_flutter/models/reader_direction.dart';
import 'package:hikari_novel_flutter/models/reader_shortcuts.dart';
import 'package:hikari_novel_flutter/models/resource.dart';
import 'package:hikari_novel_flutter/parser/parser.dart';
import 'package:hikari_novel_flutter/pages/novel_detail/controller.dart';
import 'package:hikari_novel_flutter/pages/reader/reader_settings_controller.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:hikari_novel_flutter/service/tts_service.dart';

import '../../common/database/database.dart';
import '../../common/log.dart';
import '../../models/cat_volume.dart';
import '../../models/page_state.dart';
import '../../service/api_service.dart';
import '../../service/db_service.dart';
import 'widgets/paper_curl_pager.dart';

export 'reader_settings_controller.dart';

class ReaderController extends GetxController {
  static const MethodChannel _volumeKeyChannel = MethodChannel('hikari/reader_volume_keys');
  static const MethodChannel _desktopWindowChannel = MethodChannel('hikari/desktop_window');
  final _novelDetailController = Get.find<NovelDetailController>();
  final ReaderSettingsController _settings = ReaderSettingsController.instance;

  late List<CatVolume> catalogue;
  late String aid;
  int currentVolumeIndex = 0;
  int currentChapterIndex = 0;

  String get cid => catalogue[currentVolumeIndex].chapters[currentChapterIndex].cid;

  int get currentChapterTotal => catalogue[currentVolumeIndex].chapters.length;

  int get currentVolumeTotal => catalogue.length;

  bool get hasPrevChapter => currentVolumeIndex > 0 || currentChapterIndex > 0;

  bool get hasNextChapter => currentVolumeIndex + 1 < currentVolumeTotal || currentChapterIndex + 1 < currentChapterTotal;

  bool get showBatteryInStatusBar => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  final pageController = PageController();
  final paperCurlController = PaperCurlPagerController();

  final _battery = Battery();
  StreamSubscription<BatteryState>? _batterySubscription;
  Timer? _clockTimer;
  RxInt batteryLevel = 0.obs;
  Rx<DateTime> currentTime = DateTime.now().obs;
  RxString currentTimeText = _formatClock(DateTime.now()).obs;

  /// 桌面端交互状态（全屏、侧边目录、侧边设置、自定义快捷键、已安装字体）
  RxBool isDesktopFullscreen = false.obs;
  RxBool showCatalogueDrawer = false.obs;
  RxBool showSettingsDrawer = false.obs;
  Rx<ReaderShortcutConfig> get shortcutConfig => _settings.shortcutConfig;
  RxList<Map<String, String>> get installedSystemFonts => _settings.installedSystemFonts;
  RxBool get isLoadingSystemFonts => _settings.isLoadingSystemFonts;

  static String _formatClock(DateTime time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Rx<PageState> pageState = Rx(PageState.loading);

  Rx<ReaderSettingsState> get readerSettingsState => _settings.readerSettingsState;

  ///阅读界面显示操作栏
  RxBool showBar = false.obs;

  bool get isDualPage => switch (readerSettingsState.value.dualPageMode) {
    DualPageMode.auto => Get.context?.shouldAutoUseDualPage() ?? false,
    DualPageMode.enabled => true,
    DualPageMode.disabled => false,
  };

  RxString chapterTitle = "".obs;

  ///当前页面，横向用
  RxInt currentIndex = 0.obs;
  int initialHorizontalIndex = 0;

  RxInt horizontalProgress = 0.obs;

  ///最大页面
  RxInt maxPage = 0.obs;

  ///阅读位置，竖向用（普通 int，避免每帧触发响应式更新和定时器重建）
  int currentLocationValue = 0;
  int _lastSavedLocation = -1;
  int initialVerticalOffset = 0;

  ///竖向模式下，显示当前阅读进度的百分比
  RxInt verticalProgress = 0.obs;

  ///文本内容
  RxString text = "".obs;

  RxList<String> images = RxList();

  String errorMsg = "";

  RxBool get isFontFileAvailable => _settings.isFontFileAvailable;

  Rxn<Color> get currentTextColor => _settings.currentTextColor;

  Rxn<Color> get currentBgColor => _settings.currentBgColor;

  String? get textFamilyName => _settings.textFamilyName;

  Rxn<String> get currentBgImagePath => _settings.currentBgImagePath;

  @override
  void onInit() async {
    super.onInit();

    aid = _novelDetailController.aid;
    catalogue = _novelDetailController.novelDetail.value!.catalogue;

    if (showBatteryInStatusBar) {
      () async {
        try {
          batteryLevel.value = await _battery.batteryLevel;
        } catch (_) {}
      }();
      _batterySubscription = _battery.onBatteryStateChanged.listen(
        (_) async {
          try {
            batteryLevel.value = await _battery.batteryLevel;
          } catch (_) {}
        },
        onError: (_) {},
      );
    }
    _clockTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final now = DateTime.now();
      final formatted = _formatClock(now);
      if (formatted != currentTimeText.value) {
        currentTime.value = now;
        currentTimeText.value = formatted;
      }
    });

    getTextColor();
    getBgColor();
    getBgImage();

    checkFontFile(true);

    getInitLocation(); //事先赋值一下对应的变量，防止在build过程中修改obx变量

    //横向翻页模式延迟更新阅读记录；竖向滚动模式改为停滚与退出时保存，避免滚动中频繁触发定时器与写库
    debounce(currentIndex, (_) => setReadHistory(), time: const Duration(milliseconds: 150));
  }

  @override
  void onReady() async {
    super.onReady();
    if (readerSettingsState.value.wakeLock) _safeToggleWakeLock(true);
    _applyReaderSystemUi(readerSettingsState.value.immersionMode);
    if (!kIsWeb && Platform.isWindows) {
      _syncDesktopFullscreenState();
    }

    /*
     1) 至于这里的cid为什么不直接使用上面的<get cid>，是因为上面的<get cid>依赖currentVolumeIndex和currentChapterIndex。
        而我们想要currentVolumeIndex和currentChapterIndex的时候，需要根据cid，在catalogue中获取其对应的VolumeIndex和ChapterIndex。
     2) 因为getContent()函数依赖cid，所以我把初始化cid的过程放到了onReady而不是onInit中。
     */
    final listOnlyWithCid = catalogue.map((cat) => cat.chapters.map((chap) => chap.cid).toList()).toList(); //仅提取含有cid的list
    final targetCid = Get.parameters["cid"]!;
    final indexPosition = (await compute(_findIndexPositionInCatalogue, {'catalogue': listOnlyWithCid, 'cid': targetCid}))!;

    currentVolumeIndex = indexPosition[0];
    currentChapterIndex = indexPosition[1];

    chapterTitle.value = catalogue[currentVolumeIndex].chapters[currentChapterIndex].title;

    await getContent();
  }

  @override
  void onClose() {
    if (pageState.value == PageState.success &&
        readerSettingsState.value.direction == ReaderDirection.upToDown &&
        currentLocationValue != _lastSavedLocation) {
      setReadHistory();
    }
    _batterySubscription?.cancel();
    _clockTimer?.cancel();
    TtsService.instance.stop();
    if (readerSettingsState.value.wakeLock) _safeToggleWakeLock(false);
    if (isDesktopFullscreen.value) {
      setDesktopFullscreen(false);
    }
    _applyReaderSystemUi(false);
    _setVolumeKeyHandlingEnabled(false);
    super.onClose();
  }

  void _safeToggleWakeLock(bool enable) {
    if (!kIsWeb && Platform.isWindows) return;
    try {
      WakelockPlus.toggle(enable: enable);
    } catch (_) {}
  }

  Future<void> _syncDesktopFullscreenState() async {
    try {
      final value = await _desktopWindowChannel.invokeMethod<bool>('isFullscreen');
      if (value != null) isDesktopFullscreen.value = value;
    } catch (_) {}
  }

  Future<void> toggleDesktopFullscreen() async {
    if (kIsWeb || !Platform.isWindows) return;
    try {
      final value = await _desktopWindowChannel.invokeMethod<bool>('toggleFullscreen');
      if (value != null) isDesktopFullscreen.value = value;
    } catch (_) {}
  }

  Future<void> setDesktopFullscreen(bool enabled) async {
    if (kIsWeb || !Platform.isWindows) return;
    try {
      final value = await _desktopWindowChannel.invokeMethod<bool>('setFullscreen', {'enabled': enabled});
      isDesktopFullscreen.value = value ?? enabled;
    } catch (_) {}
  }

  void toggleCatalogueDrawer() {
    final next = !showCatalogueDrawer.value;
    showCatalogueDrawer.value = next;
    if (next) showSettingsDrawer.value = false;
  }

  void toggleSettingsDrawer() {
    final next = !showSettingsDrawer.value;
    showSettingsDrawer.value = next;
    if (next) showCatalogueDrawer.value = false;
  }

  void closeDesktopDrawers() {
    showCatalogueDrawer.value = false;
    showSettingsDrawer.value = false;
  }

  void adjustFontSize(double delta) {
    final next = (readerSettingsState.value.fontSize + delta).clamp(10.0, 48.0).roundToDouble();
    if (next != readerSettingsState.value.fontSize) {
      changeFontSize(next);
    }
  }

  void updateShortcut(ReaderShortcutAction action, ShortcutBinding binding) => _settings.updateShortcut(action, binding);

  void resetShortcuts() => _settings.resetShortcuts();

  Future<void> loadInstalledSystemFonts({bool force = false}) => _settings.loadInstalledSystemFonts(force: force);

  Future<void> selectSystemFont(String? family) => _settings.selectSystemFont(family);

  //获取初始页面位置
  int getInitLocation() {
    if (readerSettingsState.value.direction == ReaderDirection.upToDown) {
      try {
        int value = int.parse(Get.parameters["location"]!);
        currentLocationValue = value;
        _lastSavedLocation = value;
        initialVerticalOffset = value;
        return value;
      } catch (_) {
        currentLocationValue = 0;
        _lastSavedLocation = -1;
        initialVerticalOffset = 0;
        return 0;
      }
    } else {
      try {
        int value = int.parse(Get.parameters["location"]!);
        currentIndex.value = value;
        initialHorizontalIndex = value;
        return value;
      } catch (_) {
        initialHorizontalIndex = 0;
        return 0;
      }
    }
  }

  void clearInitLocation() {
    initialHorizontalIndex = 0;
    initialVerticalOffset = 0;
    currentLocationValue = 0;
    _lastSavedLocation = -1;
  }

  Future<void> getContent() async {
    pageState.value = PageState.loading;

    chapterTitle.value = "";
    final chapter = await _getChapterContentFromLocal();
    chapter == null ? await _getContentByNetwork() : await _getContentByLocal(chapter);
  }

  Future<String?> _getChapterContentFromLocal() async {
    final dir = await getApplicationSupportDirectory();
    final file = File("${dir.path}/cached_chapter/${aid}_$cid.txt");
    if (!await file.exists()) return null;
    return await file.readAsString();
  }

  Future<void> _getContentByNetwork() async {
    final result = await ApiService.instance.getNovelContent(aid: aid, cid: cid);
    switch (result) {
      case Success():
        {
          final content = await compute(Parser.getContent, result.data as String);
          images.value = content.images;
          chapterTitle.value = catalogue[currentVolumeIndex].chapters[currentChapterIndex].title;
          text.value = content.text;

          pageState.value = PageState.success;
        }
      case Error():
        {
          errorMsg = result.error.toString();
          pageState.value = PageState.error;
        }
    }
  }

  Future<void> _getContentByLocal(String result) async {
    final content = await compute(Parser.getContent, result);
    images.value = content.images;
    chapterTitle.value = catalogue[currentVolumeIndex].chapters[currentChapterIndex].title;
    text.value = content.text;
    pageState.value = PageState.success;
  }

  /// 下一页
  void nextPage() {
    var value = currentIndex.value;
    var max = maxPage.value;
    if (value >= max - 1) {
      nextChapter();
    } else {
      jumpToPage(value + 1);
    }
  }

  /// 上一页
  void prevPage() {
    var value = currentIndex.value;
    if (value == 0) {
      prevChapter();
    } else {
      jumpToPage(value - 1);
    }
  }

  /// 跳转页数
  void jumpToPage(int page) {
    if (readerSettingsState.value.direction != ReaderDirection.upToDown && readerSettingsState.value.pageTurningAnimation) {
      paperCurlController.jumpToPage(page);
      return;
    }
    readerSettingsState.value.pageTurningAnimation
        ? pageController.animateToPage(page, duration: const Duration(milliseconds: 200), curve: Curves.linear)
        : pageController.jumpToPage(page);
  }

  void nextChapter() {
    if (pageState.value == PageState.loading) return;
    if (currentVolumeIndex + 1 == currentVolumeTotal && currentChapterIndex + 1 == currentChapterTotal) {
      Get.dialog(
        AlertDialog(
          icon: Icon(Icons.warning_amber),
          title: Text("warning".tr),
          content: Text("no_next_chapter".tr),
          actions: [TextButton(onPressed: () => Get.back(), child: Text("confirm".tr))],
        ),
      );
    } else {
      if (currentVolumeIndex + 1 != currentVolumeTotal && currentChapterIndex + 1 == currentChapterTotal) {
        currentVolumeIndex++;
        currentChapterIndex = 0;
      } else {
        currentChapterIndex++;
      }

      clearInitLocation();
      getContent();
    }
  }

  void prevChapter() {
    if (pageState.value == PageState.loading) return;
    if (currentVolumeIndex - 1 == -1 && currentChapterIndex - 1 == -1) {
      Get.dialog(
        AlertDialog(
          icon: Icon(Icons.warning_amber),
          title: Text("warning".tr),
          content: Text("no_previous_chapter".tr),
          actions: [TextButton(onPressed: Get.back, child: Text("confirm".tr))],
        ),
      );
    } else {
      if (currentVolumeIndex - 1 != -1 && currentChapterIndex - 1 == -1) {
        currentVolumeIndex--;
        currentChapterIndex = currentChapterTotal - 1;
      } else {
        currentChapterIndex--;
      }

      clearInitLocation();
      getContent();
    }
  }

  void updateVerticalScrollProgress(double position, double max) {
    if (max == 0 && position == 0) {
      currentLocationValue = 0;
      verticalProgress.value = 100;
      saveVerticalReadHistoryIfNeeded(force: true);
    } else if (max > 0) {
      currentLocationValue = position.toInt();
      final nextProgress = ((position / max) * 100.0).clamp(0.0, 100.0).toInt();
      if (verticalProgress.value != nextProgress) {
        verticalProgress.value = nextProgress;
      }
    }
  }

  void saveVerticalReadHistoryIfNeeded({double? position, double? max, bool force = false}) {
    if (position != null) {
      currentLocationValue = position.toInt();
    }
    if (max != null && max > 0 && position != null) {
      final nextProgress = ((position / max) * 100.0).clamp(0.0, 100.0).toInt();
      if (verticalProgress.value != nextProgress) {
        verticalProgress.value = nextProgress;
      }
    }
    if (!force && currentLocationValue == _lastSavedLocation) return;
    _lastSavedLocation = currentLocationValue;
    setReadHistory();
  }

  void setReadHistory() async {
    Log.d("setReadHistory");
    await DBService.instance.upsertReadHistory(
      ReadHistoryEntityData(
        cid: cid,
        aid: aid,
        readerMode: readerSettingsState.value.direction == ReaderDirection.upToDown ? kScrollReadMode : kPageReadMode,
        // 1为滚动模式，2为翻页模式，翻页模式的左右方向不影响阅读记录的使用
        isDualPage: isDualPage,
        location: readerSettingsState.value.direction == ReaderDirection.upToDown ? currentLocationValue : currentIndex.value,
        progress: readerSettingsState.value.direction == ReaderDirection.upToDown ? verticalProgress.value : horizontalProgress.value,
        isLatest: true,
      ),
    );
  }

  void changeFontSize(double value) => _settings.changeFontSize(value);

  void changeLineSpacing(double value) => _settings.changeLineSpacing(value);

  void changeReaderDirection(ReaderDirection d) {
    _settings.changeReaderDirection(d);
    _setVolumeKeyHandlingEnabled(_volumeKeyPageTurningEnabled);
  }

  void changeReaderPageTurningAnimation(bool enabled) => _settings.changeReaderPageTurningAnimation(enabled);

  void changeReaderVolumeKeyPageTurning(bool enabled) {
    _settings.changeReaderVolumeKeyPageTurning(enabled);
    _setVolumeKeyHandlingEnabled(_volumeKeyPageTurningEnabled);
  }

  bool get _volumeKeyPageTurningEnabled => readerSettingsState.value.volumeKeyPageTurning && readerSettingsState.value.direction != ReaderDirection.upToDown;

  Future<void> _setVolumeKeyHandlingEnabled(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _volumeKeyChannel.invokeMethod('setEnabled', {'enabled': enabled});
    } on PlatformException {
      // Native volume-key support is optional on non-Android targets.
    }
  }

  void changeReaderWakeLock(bool enabled) {
    _settings.changeReaderWakeLock(enabled);
    _safeToggleWakeLock(enabled);
  }

  void changeLeftMargin(double value) => _settings.changeLeftMargin(value);

  void changeTopMargin(double value) => _settings.changeTopMargin(value);

  void changeRightMargin(double value) => _settings.changeRightMargin(value);

  void changeBottomMargin(double value) => _settings.changeBottomMargin(value);

  void changeDualPageMode(DualPageMode mode) => _settings.changeDualPageMode(mode);

  void changeDualPageSpacing(double value) => _settings.changeDualPageSpacing(value);

  void changeImmersionMode(bool enabled) {
    _settings.changeImmersionMode(enabled);
    _applyReaderSystemUi(enabled);
  }

  void _applyReaderSystemUi(bool immersive) {
    if (!(Platform.isAndroid || Platform.isIOS)) return;

    if (immersive) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      return;
    }

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        statusBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }

  void changeShowStatusBar(bool enabled) => _settings.changeShowStatusBar(enabled);

  void changeReaderTextStyleFilePath(String? filePath) => _settings.changeReaderTextStyleFilePath(filePath);

  void changeReaderTextFamily(String? family) => _settings.changeReaderTextFamily(family);

  void changeReaderDayTextColor(Color? color) => _settings.changeReaderDayTextColor(color);

  void changeReaderNightTextColor(Color? color) => _settings.changeReaderNightTextColor(color);

  void changeReaderDayBgColor(Color? color) => _settings.changeReaderDayBgColor(color);

  void changeReaderNightBgColor(Color? color) => _settings.changeReaderNightBgColor(color);

  void changeReaderDayBgImage(String? filePath) => _settings.changeReaderDayBgImage(filePath);

  void changeReaderNightBgImage(String? filePath) => _settings.changeReaderNightBgImage(filePath);

  void changeReaderParaIndent(int value) => _settings.changeReaderParaIndent(value);

  void changeReaderParaSpacing(int value) => _settings.changeReaderParaSpacing(value);

  void changeReaderBottomStatusBarHorizontalSpacing(int value) => _settings.changeReaderBottomStatusBarHorizontalSpacing(value);

  void changeReaderMaxContentWidth(double value) => _settings.changeReaderMaxContentWidth(value);

  void getTextColor() => _settings.syncThemeColors(Get.context?.isDarkMode ?? false);

  void getBgColor() => _settings.syncThemeColors(Get.context?.isDarkMode ?? false);

  Future<bool?> pickTextStyleFile() => _settings.pickTextStyleFile();

  Future<void> deleteFontDir() => _settings.deleteFontDir();

  void checkFontFile(bool showDialog) => _settings.checkFontFile(showDialog);

  void getBgImage() => _settings.syncThemeColors(Get.context?.isDarkMode ?? false);

  Future<bool?> pickBgImageFile(bool isDark) => _settings.pickBgImageFile(isDark);

  Future<void> clearReaderBgImage(bool isDark) => _settings.clearReaderBgImage(isDark);

  Future<void> deleteBgImageDir() => _settings.deleteBgImageDir();
}

///查找目标字符串在二维列表中出现的位置
///返回格式：[外层索引, 内层索引]，未找到则返回 null
List<int>? _findIndexPositionInCatalogue(Map<String, dynamic> args) {
  final catalogue = args['catalogue'] as List<List<String>>;
  final targetCid = args['cid'] as String;

  // 遍历外层列表，同时获取索引和子列表
  for (int outerIndex = 0; outerIndex < catalogue.length; outerIndex++) {
    List<String> innerList = catalogue[outerIndex];
    // 查找目标字符串在当前子列表中的索引
    int innerIndex = innerList.indexOf(targetCid);
    // 如果找到（索引不为 -1），返回位置
    if (innerIndex != -1) {
      return [outerIndex, innerIndex];
      // return IndexPosition(volumeIndex: outerIndex, chapterIndex: innerIndex);
    }
  }
  return null;
}
