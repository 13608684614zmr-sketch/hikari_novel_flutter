import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/util.dart';
import 'package:hikari_novel_flutter/pages/bookshelf/view.dart';
import 'package:hikari_novel_flutter/pages/my/view.dart';
import 'package:hikari_novel_flutter/pages/reader/reader_settings_controller.dart';
import 'package:hikari_novel_flutter/service/local_storage_service.dart';

import '../home/view.dart';

class MainController extends GetxController {
  List<Widget> pages = <Widget>[];
  RxInt selectedIndex = 0.obs;

  RxBool showContent = false.obs;

  RxBool showBookshelfBottomActionBar = false.obs;

  /// 桌面分栏模式下左侧主内容占比（支持拖拽分隔线微调）
  RxDouble leftPaneRatio = 0.56.obs;

  /// 是否正在拖拽分栏分隔线（拖拽时关闭动画保持跟手）
  RxBool isDraggingSplit = false.obs;

  Rx<ThemeMode> themeMode = LocalStorageService.instance.getThemeMode().obs;

  @override
  void onInit() {
    super.onInit();

    pages = [HomePage(), BookshelfPage(), MyPage()];
  }

  @override
  void onReady() {
    super.onReady();
    if (LocalStorageService.instance.getIsAutoCheckUpdate()) Util.checkUpdate(false);
  }

  void updateLeftPaneRatio(double deltaPixels, double availableWidth) {
    if (availableWidth <= 0) return;
    final next = (leftPaneRatio.value + deltaPixels / availableWidth).clamp(0.36, 0.72);
    leftPaneRatio.value = next;
  }

  void toggleLightDarkTheme(BuildContext context) {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    final next = isCurrentlyDark ? ThemeMode.light : ThemeMode.dark;
    themeMode.value = next;
    LocalStorageService.instance.setThemeMode(next);
    Get.changeThemeMode(next);
    if (Get.isRegistered<ReaderSettingsController>()) {
      Get.find<ReaderSettingsController>().syncThemeColors(next == ThemeMode.dark);
    }
    Get.forceAppUpdate();
  }
}
