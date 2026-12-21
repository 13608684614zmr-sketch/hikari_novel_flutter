import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/log.dart';
import 'package:hikari_novel_flutter/models/dual_page_mode.dart';
import 'package:hikari_novel_flutter/models/reader_direction.dart';
import 'package:hikari_novel_flutter/models/reader_shortcuts.dart';
import 'package:hikari_novel_flutter/service/local_storage_service.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:ttf_metadata/ttf_metadata.dart';

/// 阅读设置与快捷键的全局共享控制器：
/// 可在阅读器内与表层「设置」页面同时实时读写并持久化，不依赖已打开的小说章节。
class ReaderSettingsController extends GetxController {
  static const MethodChannel _desktopWindowChannel = MethodChannel('hikari/desktop_window');

  static ReaderSettingsController get instance => Get.isRegistered<ReaderSettingsController>()
      ? Get.find<ReaderSettingsController>()
      : Get.put(ReaderSettingsController(), permanent: true);

  Rx<ReaderSettingsState> readerSettingsState = Rx(ReaderSettingsState.init());
  Rx<ReaderShortcutConfig> shortcutConfig = ReaderShortcutConfig.fromJsonString(LocalStorageService.instance.getReaderShortcutsJson()).obs;
  RxList<Map<String, String>> installedSystemFonts = <Map<String, String>>[].obs;
  RxBool isLoadingSystemFonts = false.obs;
  bool _systemFontsLoaded = false;

  RxBool isFontFileAvailable = false.obs;
  Rxn<Color> currentTextColor = Rxn();
  Rxn<Color> currentBgColor = Rxn();
  Rxn<String> currentBgImagePath = Rxn();
  String? textFamilyName;

  @override
  void onInit() {
    super.onInit();
    syncThemeColors(Get.context?.isDarkMode ?? false);
  }

  void syncThemeColors(bool isDark) {
    final s = readerSettingsState.value;
    currentTextColor.value = isDark ? s.readerNightTextColor : s.readerDayTextColor;
    currentBgColor.value = isDark ? s.readerNightBgColor : s.readerDayBgColor;
    currentBgImagePath.value = isDark ? s.readerNightBgImage : s.readerDayBgImage;
  }

  Color? textColorFor(bool isDark) => isDark ? readerSettingsState.value.readerNightTextColor : readerSettingsState.value.readerDayTextColor;

  Color? bgColorFor(bool isDark) => isDark ? readerSettingsState.value.readerNightBgColor : readerSettingsState.value.readerDayBgColor;

  String? bgImageFor(bool isDark) => isDark ? readerSettingsState.value.readerNightBgImage : readerSettingsState.value.readerDayBgImage;

  void changeFontSize(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(fontSize: value);
    LocalStorageService.instance.setReaderFontSize(value);
  }

  void changeLineSpacing(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(lineSpacing: value);
    LocalStorageService.instance.setReaderLineSpacing(value);
  }

  void changeReaderDirection(ReaderDirection d) {
    readerSettingsState.value = readerSettingsState.value.copyWith(direction: d);
    LocalStorageService.instance.setReaderDirection(d);
  }

  void changeReaderPageTurningAnimation(bool enabled) {
    readerSettingsState.value = readerSettingsState.value.copyWith(pageTurningAnimation: enabled);
    LocalStorageService.instance.setReaderPageTurningAnimation(enabled);
  }

  void changeReaderVolumeKeyPageTurning(bool enabled) {
    readerSettingsState.value = readerSettingsState.value.copyWith(volumeKeyPageTurning: enabled);
    LocalStorageService.instance.setReaderVolumeKeyPageTurning(enabled);
  }

  void changeReaderWakeLock(bool enabled) {
    readerSettingsState.value = readerSettingsState.value.copyWith(wakeLock: enabled);
    LocalStorageService.instance.setReaderWakeLock(enabled);
  }

  void changeLeftMargin(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(leftMargin: value);
    LocalStorageService.instance.setReaderLeftMargin(value);
  }

  void changeTopMargin(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(topMargin: value);
    LocalStorageService.instance.setReaderTopMargin(value);
  }

  void changeRightMargin(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(rightMargin: value);
    LocalStorageService.instance.setReaderRightMargin(value);
  }

  void changeBottomMargin(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(bottomMargin: value);
    LocalStorageService.instance.setReaderBottomMargin(value);
  }

  void changeDualPageMode(DualPageMode mode) {
    readerSettingsState.value = readerSettingsState.value.copyWith(dualPageMode: mode);
    LocalStorageService.instance.setReaderDualPageMode(mode);
  }

  void changeDualPageSpacing(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(dualPageSpacing: value);
    LocalStorageService.instance.setReaderDualPageSpacing(value);
  }

  void changeImmersionMode(bool enabled) {
    readerSettingsState.value = readerSettingsState.value.copyWith(immersionMode: enabled);
    LocalStorageService.instance.setReaderImmersionMode(enabled);
  }

  void changeShowStatusBar(bool enabled) {
    readerSettingsState.value = readerSettingsState.value.copyWith(showStatusBar: enabled);
    LocalStorageService.instance.setReaderStatusBar(enabled);
  }

  void changeReaderTextStyleFilePath(String? filePath) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      textStyleFilePath: filePath,
      clearTextStyleFilePath: filePath == null,
    );
    LocalStorageService.instance.setReaderTextStyleFilePath(filePath);
  }

  void changeReaderTextFamily(String? family) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      textFamily: family,
      clearTextFamily: family == null,
    );
    LocalStorageService.instance.setReaderTextFamily(family);
  }

  void changeReaderDayTextColor(Color? color) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      readerDayTextColor: color,
      clearReaderDayTextColor: color == null,
    );
    if (!(Get.context?.isDarkMode ?? false)) {
      currentTextColor.value = color;
    }
    LocalStorageService.instance.setReaderDayTextColor(color);
  }

  void changeReaderNightTextColor(Color? color) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      readerNightTextColor: color,
      clearReaderNightTextColor: color == null,
    );
    if (Get.context?.isDarkMode ?? true) {
      currentTextColor.value = color;
    }
    LocalStorageService.instance.setReaderNightTextColor(color);
  }

  void changeReaderDayBgColor(Color? color) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      readerDayBgColor: color,
      clearReaderDayBgColor: color == null,
    );
    if (!(Get.context?.isDarkMode ?? false)) {
      currentBgColor.value = color;
    }
    LocalStorageService.instance.setReaderDayBgColor(color);
  }

  void changeReaderNightBgColor(Color? color) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      readerNightBgColor: color,
      clearReaderNightBgColor: color == null,
    );
    if (Get.context?.isDarkMode ?? true) {
      currentBgColor.value = color;
    }
    LocalStorageService.instance.setReaderNightBgColor(color);
  }

  void changeReaderDayBgImage(String? filePath) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      readerDayBgImage: filePath,
      clearReaderDayBgImage: filePath == null,
    );
    if (!(Get.context?.isDarkMode ?? false)) {
      currentBgImagePath.value = filePath;
    }
    LocalStorageService.instance.setReaderDayBgImage(filePath);
  }

  void changeReaderNightBgImage(String? filePath) {
    readerSettingsState.value = readerSettingsState.value.copyWith(
      readerNightBgImage: filePath,
      clearReaderNightBgImage: filePath == null,
    );
    if (Get.context?.isDarkMode ?? true) {
      currentBgImagePath.value = filePath;
    }
    LocalStorageService.instance.setReaderNightBgImage(filePath);
  }

  void changeReaderParaIndent(int value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(readerParaIndent: value);
    LocalStorageService.instance.setReaderParaIndent(value);
  }

  void changeReaderParaSpacing(int value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(readerParaSpacing: value);
    LocalStorageService.instance.setReaderParaSpacing(value);
  }

  void changeReaderBottomStatusBarHorizontalSpacing(int value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(readerBottomStatusBarHorizontalSpacing: value);
    LocalStorageService.instance.setReaderBottomStatusBarHorizontalSpacing(value);
  }

  void changeReaderMaxContentWidth(double value) {
    readerSettingsState.value = readerSettingsState.value.copyWith(maxContentWidth: value);
    LocalStorageService.instance.setReaderMaxContentWidth(value);
  }

  void updateShortcut(ReaderShortcutAction action, ShortcutBinding binding) {
    final updated = shortcutConfig.value.withBinding(action, binding);
    shortcutConfig.value = updated;
    LocalStorageService.instance.setReaderShortcutsJson(updated.toJsonString());
  }

  void resetShortcuts() {
    final defaults = ReaderShortcutConfig.defaults();
    shortcutConfig.value = defaults;
    LocalStorageService.instance.setReaderShortcutsJson(defaults.toJsonString());
  }

  Future<void> loadInstalledSystemFonts({bool force = false}) async {
    if (kIsWeb || !Platform.isWindows) return;
    if (_systemFontsLoaded && !force) return;
    if (isLoadingSystemFonts.value) return;
    isLoadingSystemFonts.value = true;
    try {
      final raw = await _desktopWindowChannel.invokeMethod<List<dynamic>>('getInstalledFonts');
      final list = <Map<String, String>>[];
      if (raw != null) {
        for (final item in raw) {
          if (item is Map) {
            final family = item['family']?.toString().trim() ?? '';
            final displayName = item['displayName']?.toString().trim() ?? family;
            if (family.isNotEmpty) {
              list.add({'family': family, 'displayName': displayName});
            }
          }
        }
      }
      installedSystemFonts.assignAll(list);
      _systemFontsLoaded = true;
    } catch (e) {
      Log.e("loadInstalledSystemFonts failed: $e");
    } finally {
      isLoadingSystemFonts.value = false;
    }
  }

  Future<void> selectSystemFont(String? family) async {
    await deleteFontDir();
    changeReaderTextStyleFilePath(null);
    changeReaderTextFamily(family);
    isFontFileAvailable.value = false;
  }

  Future<bool?> pickTextStyleFile() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['ttf', 'otf']);
      if (file == null) return null; // 用户取消

      final tempPath = file.path!;

      await deleteFontDir();

      final srcFile = File(tempPath);
      final ext = path.extension(tempPath);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = "font_$timestamp$ext";
      final appDir = await getApplicationSupportDirectory();
      final destDir = Directory('${appDir.path}/font');
      await destDir.create(recursive: true);
      final destPath = '${destDir.path}/$fileName';
      final destFile = await srcFile.copy(destPath);

      final bytes = await File(tempPath).readAsBytes();
      textFamilyName = TtfMetadata(TtfDataSource(byteData: bytes)).fontName;

      await _loadFont(destFile);

      changeReaderTextStyleFilePath(destPath);
      changeReaderTextFamily(textFamilyName!);

      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> _loadFont(File file) async {
    final bytes = await file.readAsBytes();
    textFamilyName = TtfMetadata(TtfDataSource(byteData: bytes)).fontName;
    final loader = FontLoader(textFamilyName!)..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  Future<void> deleteFontDir() async {
    final appDir = await getApplicationSupportDirectory();
    final fontsDir = Directory('${appDir.path}/font');

    if (await fontsDir.exists()) {
      await fontsDir.delete(recursive: true);
    }
  }

  Future<void> checkFontFile(bool showDialog) async {
    if (readerSettingsState.value.textStyleFilePath != null && readerSettingsState.value.textFamily != null) {
      final result = await File(readerSettingsState.value.textStyleFilePath!).exists();
      if (result) {
        await _loadFont(File(readerSettingsState.value.textStyleFilePath!));
        isFontFileAvailable.value = true;
      } else {
        await deleteFontDir();
        changeReaderTextFamily(null);
        changeReaderTextStyleFilePath(null);
        isFontFileAvailable.value = false;

        if (showDialog) {
          Get.dialog(
            AlertDialog(
              icon: const Icon(Icons.warning_amber_outlined),
              title: Text("warning".tr),
              content: Text("no_font_file_tip".tr),
              actions: [TextButton(onPressed: Get.back, child: Text("confirm".tr))],
            ),
          );
        }
      }
    } else {
      isFontFileAvailable.value = false;
    }
  }

  Future<bool?> pickBgImageFile(bool isDark) async {
    try {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['jpg', 'png', 'jpeg']);
      if (file == null) return null; // 用户取消

      final tempPath = file.path!;

      final srcFile = File(tempPath);
      final ext = path.extension(tempPath);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = isDark ? "night_$timestamp$ext" : "day_$timestamp$ext";
      final appDir = await getApplicationSupportDirectory();
      final destDir = Directory('${appDir.path}/bgImage');
      if (!await destDir.exists()) {
        await destDir.create(recursive: true);
      }
      final destPath = '${destDir.path}/$fileName';
      await srcFile.copy(destPath);
      final oldPath = isDark ? LocalStorageService.instance.getReaderNightBgImage() : LocalStorageService.instance.getReaderDayBgImage();
      await _deleteStoredBgImageFile(oldPath);

      if (isDark) {
        changeReaderNightBgImage(destPath);
      } else {
        changeReaderDayBgImage(destPath);
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<void> clearReaderBgImage(bool isDark) async {
    final oldPath = isDark ? LocalStorageService.instance.getReaderNightBgImage() : LocalStorageService.instance.getReaderDayBgImage();
    await _deleteStoredBgImageFile(oldPath);

    if (isDark) {
      changeReaderNightBgImage(null);
    } else {
      changeReaderDayBgImage(null);
    }
  }

  Future<void> _deleteStoredBgImageFile(String? filePath) async {
    if (filePath == null || filePath.isEmpty) return;

    final appDir = await getApplicationSupportDirectory();
    final bgDirPath = path.normalize(path.join(appDir.path, 'bgImage'));
    final targetPath = path.normalize(filePath);
    if (!path.isWithin(bgDirPath, targetPath)) return;

    final file = File(targetPath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteBgImageDir() async {
    final appDir = await getApplicationSupportDirectory();
    final bgDir = Directory('${appDir.path}/bgImage');

    if (await bgDir.exists()) {
      await bgDir.delete(recursive: true);
    }
  }
}

class ReaderSettingsState {
  final ReaderDirection direction;
  final bool pageTurningAnimation;
  final bool volumeKeyPageTurning;
  final bool wakeLock;
  final DualPageMode dualPageMode;
  final double dualPageSpacing;
  final bool immersionMode;
  final bool showStatusBar;
  final double fontSize;
  final double lineSpacing;
  final double leftMargin;
  final double topMargin;
  final double rightMargin;
  final double bottomMargin;
  final Color? textColor;
  final Color? bgColor;
  final String? textStyleFilePath;
  final String? textFamily;
  final String? bgImagePath;
  final String? readerDayBgImage;
  final String? readerNightBgImage;
  final Color? readerDayTextColor;
  final Color? readerNightTextColor;
  final Color? readerDayBgColor;
  final Color? readerNightBgColor;
  final int readerParaIndent;
  final int readerParaSpacing;
  final int readerBottomStatusBarHorizontalSpacing;
  final double maxContentWidth;

  ReaderSettingsState({
    required this.direction,
    required this.pageTurningAnimation,
    required this.volumeKeyPageTurning,
    required this.wakeLock,
    required this.dualPageMode,
    required this.dualPageSpacing,
    required this.immersionMode,
    required this.showStatusBar,
    required this.fontSize,
    required this.lineSpacing,
    required this.leftMargin,
    required this.topMargin,
    required this.rightMargin,
    required this.bottomMargin,
    required this.textColor,
    required this.bgColor,
    required this.textStyleFilePath,
    required this.textFamily,
    required this.bgImagePath,
    required this.readerDayBgImage,
    required this.readerNightBgImage,
    required this.readerDayTextColor,
    required this.readerNightTextColor,
    required this.readerDayBgColor,
    required this.readerNightBgColor,
    required this.readerParaIndent,
    required this.readerParaSpacing,
    required this.readerBottomStatusBarHorizontalSpacing,
    required this.maxContentWidth,
  });

  ReaderSettingsState copyWith({
    ReaderDirection? direction,
    bool? pageTurningAnimation,
    bool? volumeKeyPageTurning,
    bool? wakeLock,
    DualPageMode? dualPageMode,
    double? dualPageSpacing,
    bool? immersionMode,
    bool? showStatusBar,
    double? fontSize,
    double? lineSpacing,
    double? leftMargin,
    double? topMargin,
    double? rightMargin,
    double? bottomMargin,
    Color? textColor,
    Color? bgColor,
    String? textStyleFilePath,
    bool clearTextStyleFilePath = false,
    String? textFamily,
    bool clearTextFamily = false,
    String? bgImagePath,
    String? readerDayBgImage,
    bool clearReaderDayBgImage = false,
    String? readerNightBgImage,
    bool clearReaderNightBgImage = false,
    Color? readerDayTextColor,
    bool clearReaderDayTextColor = false,
    Color? readerNightTextColor,
    bool clearReaderNightTextColor = false,
    Color? readerDayBgColor,
    bool clearReaderDayBgColor = false,
    Color? readerNightBgColor,
    bool clearReaderNightBgColor = false,
    int? readerParaIndent,
    int? readerParaSpacing,
    int? readerBottomStatusBarHorizontalSpacing,
    double? maxContentWidth,
  }) => ReaderSettingsState(
    direction: direction ?? this.direction,
    pageTurningAnimation: pageTurningAnimation ?? this.pageTurningAnimation,
    volumeKeyPageTurning: volumeKeyPageTurning ?? this.volumeKeyPageTurning,
    wakeLock: wakeLock ?? this.wakeLock,
    dualPageMode: dualPageMode ?? this.dualPageMode,
    dualPageSpacing: dualPageSpacing ?? this.dualPageSpacing,
    immersionMode: immersionMode ?? this.immersionMode,
    showStatusBar: showStatusBar ?? this.showStatusBar,
    fontSize: fontSize ?? this.fontSize,
    lineSpacing: lineSpacing ?? this.lineSpacing,
    leftMargin: leftMargin ?? this.leftMargin,
    topMargin: topMargin ?? this.topMargin,
    rightMargin: rightMargin ?? this.rightMargin,
    bottomMargin: bottomMargin ?? this.bottomMargin,
    textColor: textColor ?? this.textColor,
    bgColor: bgColor ?? this.bgColor,
    textStyleFilePath: clearTextStyleFilePath ? null : (textStyleFilePath ?? this.textStyleFilePath),
    textFamily: clearTextFamily ? null : (textFamily ?? this.textFamily),
    bgImagePath: bgImagePath ?? this.bgImagePath,
    readerDayBgImage: clearReaderDayBgImage ? null : (readerDayBgImage ?? this.readerDayBgImage),
    readerNightBgImage: clearReaderNightBgImage ? null : (readerNightBgImage ?? this.readerNightBgImage),
    readerDayTextColor: clearReaderDayTextColor ? null : (readerDayTextColor ?? this.readerDayTextColor),
    readerNightTextColor: clearReaderNightTextColor ? null : (readerNightTextColor ?? this.readerNightTextColor),
    readerDayBgColor: clearReaderDayBgColor ? null : (readerDayBgColor ?? this.readerDayBgColor),
    readerNightBgColor: clearReaderNightBgColor ? null : (readerNightBgColor ?? this.readerNightBgColor),
    readerParaIndent: readerParaIndent ?? this.readerParaIndent,
    readerParaSpacing: readerParaSpacing ?? this.readerParaSpacing,
    readerBottomStatusBarHorizontalSpacing: readerBottomStatusBarHorizontalSpacing ?? this.readerBottomStatusBarHorizontalSpacing,
    maxContentWidth: maxContentWidth ?? this.maxContentWidth,
  );

  ReaderSettingsState.init()
    : direction = LocalStorageService.instance.getReaderDirection(),
      pageTurningAnimation = LocalStorageService.instance.getReaderPageTurningAnimation(),
      volumeKeyPageTurning = LocalStorageService.instance.getReaderVolumeKeyPageTurning(),
      wakeLock = LocalStorageService.instance.getReaderWakeLock(),
      dualPageMode = LocalStorageService.instance.getReaderDualPageMode(),
      dualPageSpacing = LocalStorageService.instance.getReaderDualPageSpacing(),
      immersionMode = LocalStorageService.instance.getReaderImmersionMode(),
      showStatusBar = LocalStorageService.instance.getReaderStatusBar(),
      fontSize = LocalStorageService.instance.getReaderFontSize(),
      lineSpacing = LocalStorageService.instance.getReaderLineSpacing(),
      leftMargin = LocalStorageService.instance.getReaderLeftMargin(),
      topMargin = LocalStorageService.instance.getReaderTopMargin(),
      rightMargin = LocalStorageService.instance.getReaderRightMargin(),
      bottomMargin = LocalStorageService.instance.getReaderBottomMargin(),
      textColor = LocalStorageService.instance.getReaderDayTextColor(),
      bgColor = LocalStorageService.instance.getReaderDayBgColor(),
      textStyleFilePath = LocalStorageService.instance.getReaderTextStyleFilePath(),
      textFamily = LocalStorageService.instance.getReaderTextFamily(),
      bgImagePath = LocalStorageService.instance.getReaderDayBgImage(),
      readerDayBgImage = LocalStorageService.instance.getReaderDayBgImage(),
      readerNightBgImage = LocalStorageService.instance.getReaderNightBgImage(),
      readerDayTextColor = LocalStorageService.instance.getReaderDayTextColor(),
      readerNightTextColor = LocalStorageService.instance.getReaderNightTextColor(),
      readerDayBgColor = LocalStorageService.instance.getReaderDayBgColor(),
      readerNightBgColor = LocalStorageService.instance.getReaderNightBgColor(),
      readerParaIndent = LocalStorageService.instance.getReaderParaIndent(),
      readerParaSpacing = LocalStorageService.instance.getReaderParaSpacing(),
      readerBottomStatusBarHorizontalSpacing = LocalStorageService.instance.getReaderBottomStatusBarHorizontalSpacing(),
      maxContentWidth = LocalStorageService.instance.getReaderMaxContentWidth();
}
