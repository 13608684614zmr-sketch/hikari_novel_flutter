import 'dart:io';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/extension.dart';
import 'package:hikari_novel_flutter/models/reader_direction.dart';
import 'package:hikari_novel_flutter/models/reader_shortcuts.dart';
import 'package:hikari_novel_flutter/pages/reader/controller.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/custom_header.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/custom_slider.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/horizontal_read_page.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/reader_background.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/reader_setting.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/vertical_read_page.dart';
import 'package:hikari_novel_flutter/widgets/state_page.dart';
import 'package:hikari_novel_flutter/service/tts_service.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/tts_floating_controller.dart';

import '../../common/constants.dart';
import '../../models/page_state.dart';
import '../../router/route_path.dart';

class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final controller = Get.put(ReaderController());

  final GlobalKey<VerticalReadPageState> _verticalReadPageKey = GlobalKey();
  final FocusNode _focusNode = FocusNode();
  DateTime _lastWheelTurn = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isShortcutDialogOpen = false;
  static const MethodChannel _volumeKeyChannel = MethodChannel('hikari/reader_volume_keys');

  @override
  void initState() {
    super.initState();
    _volumeKeyChannel.setMethodCallHandler(_handleVolumeKey);
    controller.changeReaderVolumeKeyPageTurning(controller.readerSettingsState.value.volumeKeyPageTurning);
  }

  Future<void> _handleVolumeKey(MethodCall call) async {
    if (!mounted || !controller.readerSettingsState.value.volumeKeyPageTurning || controller.readerSettingsState.value.direction == ReaderDirection.upToDown) {
      return;
    }
    switch (call.method) {
      case 'volumeUp':
        controller.prevPage();
      case 'volumeDown':
        controller.nextPage();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _volumeKeyChannel.setMethodCallHandler(null);
    super.dispose();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (!kIsDesktopPlatform || _isShortcutDialogOpen || Get.isDialogOpen == true) {
      return KeyEventResult.ignored;
    }
    if (event is KeyUpEvent) return KeyEventResult.ignored;

    final bool isDown = event is KeyDownEvent;
    final key = event.logicalKey;
    final bool isCtrl = HardwareKeyboard.instance.isControlPressed;
    final bool isAlt = HardwareKeyboard.instance.isAltPressed;
    final bool isShift = HardwareKeyboard.instance.isShiftPressed;

    // Esc 始终作为通用取消/退出键
    if (key == LogicalKeyboardKey.escape && isDown) {
      if (controller.showCatalogueDrawer.value || controller.showSettingsDrawer.value) {
        controller.closeDesktopDrawers();
        return KeyEventResult.handled;
      }
      if (controller.showBar.value) {
        controller.showBar.value = false;
        return KeyEventResult.handled;
      }
      if (controller.isDesktopFullscreen.value) {
        controller.setDesktopFullscreen(false);
        return KeyEventResult.handled;
      }
      Get.back();
      return KeyEventResult.handled;
    }

    // 在设置侧栏的字体搜索框里打字时不拦截字母键
    if (controller.showSettingsDrawer.value && FocusManager.instance.primaryFocus != _focusNode) {
      return KeyEventResult.ignored;
    }

    final config = controller.shortcutConfig.value;
    bool matches(ReaderShortcutAction action, {bool ignoreShift = false}) {
      if (!isDown && !action.allowRepeat) return false;
      return config.bindingOf(action).matches(
        key,
        isCtrl: isCtrl,
        isShift: isShift,
        isAlt: isAlt,
        ignoreShift: ignoreShift,
      );
    }

    if (matches(ReaderShortcutAction.toggleFullscreen)) {
      controller.toggleDesktopFullscreen();
      return KeyEventResult.handled;
    }
    if (matches(ReaderShortcutAction.fontSizeIncrease)) {
      controller.adjustFontSize(1);
      return KeyEventResult.handled;
    }
    if (matches(ReaderShortcutAction.fontSizeDecrease)) {
      controller.adjustFontSize(-1);
      return KeyEventResult.handled;
    }
    if (matches(ReaderShortcutAction.toggleCatalogue)) {
      controller.toggleCatalogueDrawer();
      return KeyEventResult.handled;
    }
    if (matches(ReaderShortcutAction.toggleSettings)) {
      controller.toggleSettingsDrawer();
      return KeyEventResult.handled;
    }
    if (matches(ReaderShortcutAction.toggleProgressBar)) {
      controller.showBar.value = !controller.showBar.value;
      return KeyEventResult.handled;
    }

    if (controller.showCatalogueDrawer.value || controller.showSettingsDrawer.value) {
      return KeyEventResult.ignored;
    }
    if (controller.pageState.value != PageState.success) {
      return KeyEventResult.ignored;
    }

    final direction = controller.readerSettingsState.value.direction;
    if (direction == ReaderDirection.upToDown) {
      if (matches(ReaderShortcutAction.scrollDown)) {
        _verticalReadPageKey.currentState?.scrollBy(140);
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.scrollUp)) {
        _verticalReadPageKey.currentState?.scrollBy(-140);
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.pageDown)) {
        _verticalReadPageKey.currentState?.scrollPage(down: true);
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.pageUp)) {
        _verticalReadPageKey.currentState?.scrollPage(down: false);
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.spacePageTurn, ignoreShift: !config.bindingOf(ReaderShortcutAction.spacePageTurn).shift)) {
        _verticalReadPageKey.currentState?.scrollPage(down: !isShift);
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.scrollTop)) {
        _verticalReadPageKey.currentState?.scrollToTop();
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.scrollBottom)) {
        _verticalReadPageKey.currentState?.scrollToBottom();
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.prevChapter)) {
        controller.prevChapter();
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.nextChapter)) {
        controller.nextChapter();
        return KeyEventResult.handled;
      }
    } else if (isDown) {
      final isRtl = direction == ReaderDirection.rightToLeft;
      if (matches(ReaderShortcutAction.prevChapter)) {
        isRtl ? controller.nextPage() : controller.prevPage();
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.nextChapter)) {
        isRtl ? controller.prevPage() : controller.nextPage();
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.pageDown) || matches(ReaderShortcutAction.scrollDown)) {
        controller.nextPage();
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.pageUp) || matches(ReaderShortcutAction.scrollUp)) {
        controller.prevPage();
        return KeyEventResult.handled;
      }
      if (matches(ReaderShortcutAction.spacePageTurn, ignoreShift: !config.bindingOf(ReaderShortcutAction.spacePageTurn).shift)) {
        isShift ? controller.prevPage() : controller.nextPage();
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  void _openCatalogue(BuildContext context) {
    if (context.isDesktop) {
      controller.toggleCatalogueDrawer();
    } else {
      _showCatalogue(context);
    }
  }

  void _openSettings(BuildContext context) {
    if (context.isDesktop) {
      controller.toggleSettingsDrawer();
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => Scaffold(
          appBar: AppBar(
            leading: IconButton(onPressed: Get.back, icon: const Icon(Icons.close)),
            title: Text("setting".tr),
          ),
          body: ReaderSettingPage(),
        ),
      );
    }
  }

  Future<void> _showShortcutEditor(BuildContext context) async {
    _isShortcutDialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        builder: (_) => _ReaderShortcutEditorDialog(controller: controller),
      );
    } finally {
      _isShortcutDialogOpen = false;
      if (mounted) {
        _focusNode.requestFocus();
      }
    }
  }

  Future<void> _showDesktopContextMenu(BuildContext context, Offset globalPos) async {
    final overlay = Navigator.of(context).overlay?.context.findRenderObject() as RenderBox?;
    if (overlay == null) return;
    final shortcuts = controller.shortcutConfig.value;
    final tts = TtsService.instance;

    PopupMenuItem<_ReaderContextAction> buildItem(
      _ReaderContextAction value,
      IconData icon,
      String title, {
      String? shortcutHint,
      bool enabled = true,
    }) {
      return PopupMenuItem<_ReaderContextAction>(
        value: value,
        enabled: enabled,
        height: 40,
        child: Row(
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 13))),
            if (shortcutHint != null && shortcutHint.isNotEmpty) ...[
              const SizedBox(width: 16),
              Text(
                shortcutHint,
                style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      );
    }

    final selected = await showMenu<_ReaderContextAction>(
      context: context,
      position: RelativeRect.fromRect(Rect.fromLTWH(globalPos.dx, globalPos.dy, 1, 1), Offset.zero & overlay.size),
      items: <PopupMenuEntry<_ReaderContextAction>>[
        buildItem(_ReaderContextAction.catalogue, Icons.list_alt, "catalogue".tr, shortcutHint: shortcuts.labelOf(ReaderShortcutAction.toggleCatalogue)),
        buildItem(_ReaderContextAction.settings, Icons.tune, "setting".tr, shortcutHint: shortcuts.labelOf(ReaderShortcutAction.toggleSettings)),
        buildItem(_ReaderContextAction.shortcuts, Icons.keyboard_outlined, "shortcut_settings".tr),
        const PopupMenuDivider(height: 8),
        buildItem(
          _ReaderContextAction.prevChapter,
          Icons.chevron_left,
          "prev_chapter".tr,
          shortcutHint: shortcuts.labelOf(ReaderShortcutAction.prevChapter),
          enabled: controller.hasPrevChapter,
        ),
        buildItem(
          _ReaderContextAction.nextChapter,
          Icons.chevron_right,
          "next_chapter".tr,
          shortcutHint: shortcuts.labelOf(ReaderShortcutAction.nextChapter),
          enabled: controller.hasNextChapter,
        ),
        buildItem(
          _ReaderContextAction.toggleProgressBar,
          Icons.linear_scale,
          "显隐进度条",
          shortcutHint: shortcuts.labelOf(ReaderShortcutAction.toggleProgressBar),
        ),
        if (tts.enabled.value)
          buildItem(
            _ReaderContextAction.toggleTts,
            tts.isPlaying.value ? Icons.stop_circle_outlined : Icons.play_circle_outline,
            tts.isPlaying.value ? "${"stop".tr}${"listen_to_books".tr}" : "listen_to_books".tr,
          ),
        const PopupMenuDivider(height: 8),
        buildItem(
          _ReaderContextAction.fullscreen,
          controller.isDesktopFullscreen.value ? Icons.fullscreen_exit : Icons.fullscreen,
          controller.isDesktopFullscreen.value ? "exit_fullscreen".tr : "fullscreen".tr,
          shortcutHint: shortcuts.labelOf(ReaderShortcutAction.toggleFullscreen),
        ),
        buildItem(_ReaderContextAction.back, Icons.arrow_back, "exit".tr, shortcutHint: "Esc"),
      ],
    );

    if (selected == null || !mounted) return;
    switch (selected) {
      case _ReaderContextAction.catalogue:
        controller.toggleCatalogueDrawer();
      case _ReaderContextAction.settings:
        controller.toggleSettingsDrawer();
      case _ReaderContextAction.shortcuts:
        if (context.mounted) await _showShortcutEditor(context);
      case _ReaderContextAction.prevChapter:
        controller.prevChapter();
      case _ReaderContextAction.nextChapter:
        controller.nextChapter();
      case _ReaderContextAction.toggleProgressBar:
        controller.showBar.value = !controller.showBar.value;
      case _ReaderContextAction.toggleTts:
        await _toggleTtsPlayback(context);
      case _ReaderContextAction.fullscreen:
        controller.toggleDesktopFullscreen();
      case _ReaderContextAction.back:
        Get.back();
    }
  }

  Future<void> _toggleTtsPlayback(BuildContext context) async {
    final tts = TtsService.instance;
    final text = controller.text.value;
    final cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) {
      if (context.mounted) showSnackBar(message: "chapter_content_loading_tip".tr, context: context);
      return;
    }
    if (tts.isPlaying.value) {
      await tts.stop();
      return;
    }
    if (tts.isPaused.value && tts.isSessionActive.value) {
      await tts.resumeSession();
      return;
    }
    await tts.startChapter(cleaned);
  }

  EdgeInsets _contentPadding(BuildContext context, {required bool inPageStatusBar}) => EdgeInsets.fromLTRB(
    controller.readerSettingsState.value.leftMargin,
    controller.readerSettingsState.value.topMargin,
    controller.readerSettingsState.value.rightMargin,
    controller.readerSettingsState.value.showStatusBar
        ? controller.readerSettingsState.value.bottomMargin + kStatusBarPadding + (inPageStatusBar ? MediaQuery.of(context).padding.bottom : 0)
        : controller.readerSettingsState.value.bottomMargin,
  );

  TextStyle _textStyle(BuildContext context) => TextStyle(
    fontFamily: controller.readerSettingsState.value.textFamily ?? (!Platform.isAndroid && Platform.isWindows ? "Microsoft YaHei" : null),
    height: controller.readerSettingsState.value.lineSpacing,
    fontSize: controller.readerSettingsState.value.fontSize,
    color: controller.currentTextColor.value ?? Theme.of(context).colorScheme.onSurface,
  );

  bool _useOverlayBottomStatusBar() {
    final settings = controller.readerSettingsState.value;
    return settings.showStatusBar && settings.direction == ReaderDirection.upToDown;
  }

  bool _useInPageBottomStatusBar() {
    final settings = controller.readerSettingsState.value;
    return settings.showStatusBar && settings.direction != ReaderDirection.upToDown;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = context.isDesktop;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onSecondaryTapUp: isDesktop ? (details) => _showDesktopContextMenu(context, details.globalPosition) : null,
        child: Scaffold(
          body: Stack(
            children: [
              Obx(
                () => controller.pageState.value == PageState.success
                    ? ReaderBackground(
                        child: Obx(
                          () => Padding(
                            padding: EdgeInsets.only(bottom: _useOverlayBottomStatusBar() ? kStatusBarPadding + MediaQuery.of(context).padding.bottom : 0),
                            child: _buildReadPage(context),
                          ),
                        ),
                      )
                    : Container(),
              ),
              Obx(() => Offstage(offstage: controller.pageState.value != PageState.loading, child: const LoadingPage())),
              Obx(
                () => Offstage(
                  offstage: controller.pageState.value != PageState.error,
                  child: ErrorMessage(msg: controller.errorMsg, action: controller.getContent),
                ),
              ),
              _buildBottomStatusBar(context),
              const TtsFloatingController(),
              if (isDesktop) ...[
                _buildDesktopMinimalTopControls(context),
                _buildDesktopMinimalProgressBar(context),
                _buildDesktopSidePanels(context),
              ] else ...[
                _buildMobileTopBar(context),
                _buildMobileBottomBar(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 桌面端极简顶部：无大栏、无左上角章节名；右上角仅保留一个全屏按钮，左上角在需要时仅提供极简返回图标
  Widget _buildDesktopMinimalTopControls(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Stack(
      children: [
        Obx(() {
          final showBack = controller.showBar.value;
          return AnimatedPositioned(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            top: showBack ? 12 : -52,
            left: 14,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 140),
              opacity: showBack ? 1.0 : 0.0,
              child: Material(
                color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.86),
                shape: const CircleBorder(),
                elevation: 2,
                child: IconButton(
                  tooltip: "${"exit".tr} (Esc)",
                  visualDensity: VisualDensity.compact,
                  onPressed: Get.back,
                  icon: const Icon(Icons.arrow_back, size: 19),
                ),
              ),
            ),
          );
        }),
        Positioned(
          top: 12,
          right: 14,
          child: Obx(() {
            final isFull = controller.isDesktopFullscreen.value;
            final fsShortcut = controller.shortcutConfig.value.labelOf(ReaderShortcutAction.toggleFullscreen);
            return Material(
              color: colorScheme.surfaceContainerHigh.withValues(alpha: controller.showBar.value ? 0.88 : 0.45),
              shape: const CircleBorder(),
              elevation: controller.showBar.value ? 2 : 0,
              child: IconButton(
                tooltip: "${isFull ? "exit_fullscreen".tr : "fullscreen".tr} ($fsShortcut)",
                visualDensity: VisualDensity.compact,
                onPressed: controller.toggleDesktopFullscreen,
                icon: Icon(isFull ? Icons.fullscreen_exit : Icons.fullscreen, size: 20),
              ),
            );
          }),
        ),
      ],
    );
  }

  /// 桌面端极简底部：去掉所有冗余按钮，只留一个清爽进度条（右键可唤出设置/目录/快捷键）
  Widget _buildDesktopMinimalProgressBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Obx(() {
      final visible = controller.showBar.value && controller.pageState.value == PageState.success;
      return AnimatedPositioned(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        left: 24,
        right: 24,
        bottom: visible ? 28 : -72,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: visible ? 1.0 : 0.0,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Material(
                elevation: 4,
                color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.94),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                  side: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.4)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _buildProgressBar(context),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildMobileTopBar(BuildContext context) {
    return Obx(() {
      double statusBarHeight = MediaQuery.of(context).padding.top;
      return AnimatedPositioned(
        top: controller.showBar.value ? 0 : -(kToolbarHeight + statusBarHeight),
        left: 0,
        right: 0,
        duration: const Duration(milliseconds: 100),
        child: AppBar(
          backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
          title: Text(controller.chapterTitle.value, overflow: TextOverflow.ellipsis),
          titleSpacing: 0,
        ),
      );
    });
  }

  Widget _buildMobileBottomBar(BuildContext context) {
    return Obx(() {
      double navigationBarHeight = MediaQuery.of(context).padding.bottom;
      int bottomBarHeight = 100;
      return AnimatedPositioned(
        left: 0,
        right: 0,
        bottom: controller.showBar.value ? 0 : -(navigationBarHeight + bottomBarHeight),
        duration: const Duration(milliseconds: 100),
        child: Container(
          height: navigationBarHeight + bottomBarHeight,
          color: Theme.of(context).colorScheme.secondaryContainer,
          alignment: Alignment.center,
          child: Obx(
            () => Column(
              children: [
                SizedBox(width: double.infinity, child: _buildProgressBar(context)),
                Row(
                  children: [
                    Expanded(
                      child: IconButton(
                        onPressed: () {
                          if (controller.readerSettingsState.value.direction == ReaderDirection.rightToLeft) {
                            controller.nextChapter();
                          } else {
                            controller.prevChapter();
                          }
                        },
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                    Expanded(
                      child: IconButton(onPressed: () => _openCatalogue(context), icon: const Icon(Icons.list_alt)),
                    ),
                    Expanded(
                      child: IconButton(onPressed: () => _openSettings(context), icon: const Icon(Icons.settings_outlined)),
                    ),
                    TtsService.instance.enabled.value
                        ? Expanded(
                            child: IconButton(
                              tooltip: "listen_to_books".tr,
                              onPressed: () => _toggleTtsPlayback(context),
                              icon: Obx(() {
                                final tts = TtsService.instance;
                                return Icon(tts.isPlaying.value ? Icons.stop_circle_outlined : Icons.play_circle_outline);
                              }),
                            ),
                          )
                        : Container(),
                    Expanded(
                      child: IconButton(
                        onPressed: () {
                          if (controller.readerSettingsState.value.direction == ReaderDirection.rightToLeft) {
                            controller.prevChapter();
                          } else {
                            controller.nextChapter();
                          }
                        },
                        icon: const Icon(Icons.arrow_forward),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildDesktopSidePanels(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Obx(() {
      final showCatalogue = controller.showCatalogueDrawer.value;
      final showSettings = controller.showSettingsDrawer.value;
      final isOpen = showCatalogue || showSettings;
      if (!isOpen) return const SizedBox.shrink();

      final double panelWidth = showSettings ? 420 : 360;

      return Positioned.fill(
        child: Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: controller.closeDesktopDrawers,
              child: ColoredBox(color: Colors.black.withValues(alpha: showSettings ? 0.14 : 0.28)),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Material(
                elevation: 12,
                color: colorScheme.surface,
                child: SizedBox(
                  width: panelWidth,
                  height: double.infinity,
                  child: Column(
                    children: [
                      Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerLow,
                          border: Border(bottom: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.45))),
                        ),
                        child: Row(
                          children: [
                            Icon(showSettings ? Icons.tune : Icons.list_alt, size: 20, color: colorScheme.primary),
                            const SizedBox(width: 10),
                            Text(
                              showSettings ? "setting".tr : "catalogue".tr,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                            ),
                            const Spacer(),
                            if (showSettings)
                              IconButton(
                                tooltip: "shortcut_settings".tr,
                                onPressed: () => _showShortcutEditor(context),
                                icon: const Icon(Icons.keyboard_outlined, size: 20),
                              ),
                            IconButton(
                              tooltip: "Esc",
                              onPressed: controller.closeDesktopDrawers,
                              icon: const Icon(Icons.close, size: 20),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: showSettings ? ReaderSettingPage() : _buildCatalogueList(context, isSidePanel: true),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildReadPage(BuildContext context) {
    return Obx(() {
      if (controller.pageState.value == PageState.success) {
        return controller.readerSettingsState.value.direction == ReaderDirection.upToDown ? _buildVertical(context) : _buildHorizontal(context);
      } else {
        return Container();
      }
    });
  }

  Widget _buildVertical(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => controller.showBar.value = !controller.showBar.value,
      child: SizedBox(
        height: double.infinity,
        child: VerticalReadPage(
          key: _verticalReadPageKey,
          controller.text.value,
          List<String>.of(controller.images),
          initialOffset: controller.initialVerticalOffset,
          padding: _contentPadding(context, inPageStatusBar: false),
          style: _textStyle(context),
          paraSpacing: controller.readerSettingsState.value.readerParaSpacing,
          paraIndent: controller.readerSettingsState.value.readerParaIndent,
          maxContentWidth: controller.readerSettingsState.value.maxContentWidth,
          chapterTitle: controller.chapterTitle.value,
          hasPrevChapter: controller.hasPrevChapter,
          hasNextChapter: controller.hasNextChapter,
          onPrevChapter: controller.prevChapter,
          onNextChapter: controller.nextChapter,
          onOpenCatalogue: () => _openCatalogue(context),
          onScroll: controller.updateVerticalScrollProgress,
          onScrollEnd: (position, max) => controller.saveVerticalReadHistoryIfNeeded(position: position, max: max),
        ),
      ),
    );
  }

  Widget _buildHorizontal(BuildContext context) {
    final usePaperCurl = controller.readerSettingsState.value.pageTurningAnimation;
    Widget horizontalReader = HorizontalReadPage(
      controller.text.value,
      controller.images,
      initIndex: controller.initialHorizontalIndex,
      padding: _contentPadding(context, inPageStatusBar: _useInPageBottomStatusBar()),
      style: _textStyle(context),
      reverse: controller.readerSettingsState.value.direction == ReaderDirection.rightToLeft,
      isDualPage: controller.isDualPage,
      dualPageSpacing: controller.readerSettingsState.value.dualPageSpacing,
      controller: controller.pageController,
      pageTurningAnimation: controller.readerSettingsState.value.pageTurningAnimation,
      paraSpacing: controller.readerSettingsState.value.readerParaSpacing,
      paraIndent: controller.readerSettingsState.value.readerParaIndent,
      paperCurlController: controller.paperCurlController,
      backgroundColor: controller.currentBgColor.value ?? Theme.of(context).colorScheme.surface,
      backsideColor: Color.lerp(
        controller.currentBgColor.value ?? Theme.of(context).colorScheme.surface,
        Theme.of(context).colorScheme.surfaceTint,
        Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.10,
      ),
      pageFooter: _useInPageBottomStatusBar() ? _buildInPageStatusBar(context) : null,
      onCenterTap: () => controller.showBar.value = !controller.showBar.value,
      onLeftTap: controller.prevPage,
      onRightTap: controller.nextPage,
      onReachStart: controller.prevChapter,
      onReachEnd: controller.nextChapter,
      onPageChanged: (index, max) {
        controller.currentIndex.value = index;
        controller.maxPage.value = max;
        if (max == 1 && index == 0) {
          controller.horizontalProgress.value = 100;
          controller.setReadHistory();
        } else if (max > 0) {
          controller.horizontalProgress.value = int.parse(((index + 1) / max * 100.0).toStringAsFixed(0)).clamp(0, 100);
        }
      },
      onViewImage: (index) => Get.toNamed(RoutePath.photo, arguments: {"gallery_mode": true, "list": controller.images, "index": index}),
    );

    if (context.isDesktop) {
      return Listener(
        onPointerSignal: (signal) {
          if (signal is PointerScrollEvent && signal.scrollDelta.dy.abs() > 10) {
            final now = DateTime.now();
            if (now.difference(_lastWheelTurn) > const Duration(milliseconds: 140)) {
              _lastWheelTurn = now;
              if (signal.scrollDelta.dy > 0) {
                controller.nextPage();
              } else {
                controller.prevPage();
              }
            }
          }
        },
        child: horizontalReader,
      );
    }

    if (usePaperCurl) {
      return horizontalReader;
    }

    return EasyRefresh(
      header: MaterialHeader2(
        triggerOffset: 80,
        child: Container(
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(24)),
          padding: const EdgeInsets.all(12),
          child: Icon(Icons.arrow_circle_left_outlined, color: Theme.of(context).colorScheme.primary),
        ),
      ),
      footer: MaterialFooter2(
        triggerOffset: 80,
        child: Container(
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(24)),
          padding: const EdgeInsets.all(12),
          child: Icon(Icons.arrow_circle_right_outlined, color: Theme.of(context).colorScheme.primary),
        ),
      ),
      refreshOnStart: false,
      onRefresh: controller.prevChapter,
      onLoad: controller.nextChapter,
      child: horizontalReader,
    );
  }

  Widget _buildProgressBar(BuildContext context) {
    return Obx(() {
      if (!controller.showBar.value || controller.pageState.value != PageState.success) {
        return const SizedBox(height: 44);
      }
      if (controller.readerSettingsState.value.direction == ReaderDirection.upToDown) {
        int value = controller.verticalProgress.value;

        return SizedBox(
          height: 44,
          child: Row(
            children: [
              SizedBox(width: 52, child: Center(child: Text("$value%", style: const TextStyle(fontSize: 12)))),
              Expanded(
                child: Slider(
                  activeColor: Theme.of(context).colorScheme.primary,
                  inactiveColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  value: value.toDouble(),
                  max: 100.0,
                  onChanged: (e) {
                    _verticalReadPageKey.currentState?.jumpToProgress(e);
                  },
                  onChangeEnd: (_) {
                    _verticalReadPageKey.currentState?.notifyScrollEndNow();
                  },
                  divisions: 99,
                ),
              ),
              const SizedBox(width: 52, child: Center(child: Text("100%", style: TextStyle(fontSize: 12)))),
            ],
          ),
        );
      } else {
        int value = controller.currentIndex.value + 1;
        int max = controller.maxPage.value;

        if (value > max || max == 1) {
          return SizedBox(height: 44, child: Center(child: Text("only_one_page".tr)));
        }
        return SizedBox(
          height: 44,
          child: Row(
            children: [
              SizedBox(
                width: 52,
                child: Center(
                  child: controller.readerSettingsState.value.direction == ReaderDirection.leftToRight
                      ? Text(value.toString(), style: const TextStyle(fontSize: 12))
                      : Text(max.toString(), style: const TextStyle(fontSize: 12)),
                ),
              ),
              Expanded(
                child: CustomSlider(
                  min: 1,
                  max: max.toDouble(),
                  value: value.toDouble(),
                  divisions: max - 1,
                  onChanged: (v) => controller.jumpToPage((v - 1).toInt()),
                  focusNode: null,
                  reversed: controller.readerSettingsState.value.direction != ReaderDirection.leftToRight,
                ),
              ),
              SizedBox(
                width: 52,
                child: Center(
                  child: controller.readerSettingsState.value.direction == ReaderDirection.leftToRight
                      ? Text(max.toString(), style: const TextStyle(fontSize: 12))
                      : Text(value.toString(), style: const TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        );
      }
    });
  }

  Widget _buildCatalogueList(BuildContext context, {required bool isSidePanel}) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListView.builder(
      shrinkWrap: !isSidePanel,
      physics: isSidePanel ? null : const NeverScrollableScrollPhysics(),
      itemCount: controller.catalogue.length,
      itemBuilder: (context, volumeIndex) {
        final volume = controller.catalogue[volumeIndex];

        return ExpansionTile(
          initiallyExpanded: isSidePanel && volumeIndex == controller.currentVolumeIndex,
          shape: const Border(),
          title: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(volume.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
          ),
          children: volume.chapters.asMap().entries.map((entry) {
            final chapterIndex = entry.key;
            final chapter = entry.value;
            final bool isCurrent = volumeIndex == controller.currentVolumeIndex && chapterIndex == controller.currentChapterIndex;

            return ListTile(
              selected: isCurrent,
              selectedTileColor: isSidePanel ? colorScheme.primaryContainer.withValues(alpha: 0.45) : null,
              title: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (isCurrent) ...[
                    SizedBox(height: 22, child: Icon(Icons.arrow_circle_right, size: 18, color: colorScheme.primary)),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      chapter.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: isCurrent
                          ? TextStyle(fontSize: isSidePanel ? 14 : 17, fontWeight: FontWeight.bold, color: colorScheme.primary)
                          : const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              contentPadding: EdgeInsets.only(left: isSidePanel ? 28.0 : 50.0, right: 14.0),
              onTap: () {
                controller.currentVolumeIndex = volumeIndex;
                controller.currentChapterIndex = chapterIndex;
                controller.clearInitLocation();
                controller.getContent();
                if (isSidePanel) {
                  controller.closeDesktopDrawers();
                } else {
                  Get.back();
                }
              },
            );
          }).toList(),
        );
      },
    );
  }

  void _showCatalogue(BuildContext context) {
    showModalBottomSheet(
      context: context,
      enableDrag: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: BottomSheet(
          onClosing: () {},
          builder: (_) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [_buildCatalogueList(context, isSidePanel: false)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomStatusBar(BuildContext context) {
    return Positioned(
      right: 8,
      left: 8,
      bottom: 4,
      child: RepaintBoundary(
        child: Obx(() {
          final visible = _useOverlayBottomStatusBar() && controller.pageState.value == PageState.success;
          final spacing = controller.readerSettingsState.value.readerBottomStatusBarHorizontalSpacing.toDouble();
          return Offstage(
            offstage: !visible,
            child: Padding(padding: EdgeInsets.fromLTRB(spacing, 0, spacing, MediaQuery.of(context).padding.bottom), child: _buildStatusBarContent(context)),
          );
        }),
      ),
    );
  }

  Widget _buildInPageStatusBar(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final spacing = controller.readerSettingsState.value.readerBottomStatusBarHorizontalSpacing.toDouble();
    return SizedBox(
      width: double.infinity,
      height: kStatusBarPadding.toDouble() + bottomInset,
      child: Padding(padding: EdgeInsets.fromLTRB(spacing, 0, spacing, bottomInset), child: _buildStatusBarContent(context)),
    );
  }

  Widget _buildStatusBarContent(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Obx(() {
          final textColor = controller.currentTextColor.value ?? Theme.of(context).colorScheme.onSurface;
          return Text(controller.currentTimeText.value, style: TextStyle(fontSize: 13, color: textColor));
        }),
        if (controller.showBatteryInStatusBar) ...[
          const SizedBox(width: 8),
          Obx(() {
            final textColor = controller.currentTextColor.value ?? Theme.of(context).colorScheme.onSurface;
            final level = controller.batteryLevel.value;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconTheme(data: IconThemeData(color: textColor), child: _buildBattery(context, level)),
                Text("$level%", style: TextStyle(fontSize: 13, color: textColor)),
              ],
            );
          }),
        ],
        const Spacer(),
        Obx(() {
          final textColor = controller.currentTextColor.value ?? Theme.of(context).colorScheme.onSurface;
          final style = TextStyle(fontSize: 13, color: textColor);
          return controller.readerSettingsState.value.direction == ReaderDirection.upToDown
              ? Text("${controller.verticalProgress.value} %", style: style)
              : Text("${controller.currentIndex.value + 1} / ${controller.maxPage.value}", style: style);
        }),
      ],
    );
  }

  Widget _buildBattery(BuildContext context, int value) {
    if (value >= 95) {
      return const Icon(Icons.battery_full, size: kSmallIconSize);
    } else if (value >= 85) {
      return const Icon(Icons.battery_6_bar, size: kSmallIconSize);
    } else if (value >= 65) {
      return const Icon(Icons.battery_5_bar, size: kSmallIconSize);
    } else if (value >= 45) {
      return const Icon(Icons.battery_4_bar, size: kSmallIconSize);
    } else if (value >= 35) {
      return const Icon(Icons.battery_3_bar, size: kSmallIconSize);
    } else if (value >= 25) {
      return const Icon(Icons.battery_2_bar, size: kSmallIconSize);
    } else if (value >= 15) {
      return const Icon(Icons.battery_1_bar, size: kSmallIconSize);
    } else {
      return const Icon(Icons.battery_0_bar, size: kSmallIconSize);
    }
  }
}

enum _ReaderContextAction {
  catalogue,
  settings,
  shortcuts,
  prevChapter,
  nextChapter,
  toggleProgressBar,
  toggleTts,
  fullscreen,
  back,
}

class _ReaderShortcutEditorDialog extends StatefulWidget {
  const _ReaderShortcutEditorDialog({required this.controller});

  final ReaderController controller;

  @override
  State<_ReaderShortcutEditorDialog> createState() => _ReaderShortcutEditorDialogState();
}

class _ReaderShortcutEditorDialogState extends State<_ReaderShortcutEditorDialog> {
  final FocusNode _captureFocusNode = FocusNode();
  ReaderShortcutAction? _recordingAction;
  String? _statusMessage;

  @override
  void dispose() {
    _captureFocusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onCaptureKey(FocusNode node, KeyEvent event) {
    if (_recordingAction == null) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.handled;

    final key = event.logicalKey;
    if (ShortcutBinding.isModifierKey(key)) {
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _recordingAction = null;
        _statusMessage = null;
      });
      return KeyEventResult.handled;
    }

    final target = _recordingAction!;
    final binding = ShortcutBinding.fromKey(
      key,
      ctrl: HardwareKeyboard.instance.isControlPressed,
      shift: HardwareKeyboard.instance.isShiftPressed,
      alt: HardwareKeyboard.instance.isAltPressed,
    );
    final conflict = widget.controller.shortcutConfig.value.findConflict(target, binding);
    widget.controller.updateShortcut(target, binding);
    setState(() {
      _recordingAction = null;
      _statusMessage = conflict != null
          ? '已绑定「${target.label}」为 ${binding.displayLabel()}（已与「${conflict.label}」互换）'
          : '已将「${target.label}」设为 ${binding.displayLabel()}';
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Focus(
      focusNode: _captureFocusNode,
      autofocus: true,
      onKeyEvent: _onCaptureKey,
      child: AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.keyboard_outlined, size: 22),
            const SizedBox(width: 8),
            Text("shortcut_settings".tr),
          ],
        ),
        content: SizedBox(
          width: 480,
          height: 460,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _recordingAction != null
                    ? "press_new_shortcut".tr
                    : (_statusMessage ?? "点击任意快捷键按钮后直接按下新按键即可修改；Esc 始终用于关闭/返回。"),
                style: TextStyle(
                  fontSize: 12,
                  color: _recordingAction != null ? colorScheme.primary : colorScheme.onSurfaceVariant,
                  fontWeight: _recordingAction != null ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Obx(() {
                  final cfg = widget.controller.shortcutConfig.value;
                  return ListView.separated(
                    itemCount: ReaderShortcutAction.values.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.35)),
                    itemBuilder: (_, index) {
                      final action = ReaderShortcutAction.values[index];
                      final isRecording = _recordingAction == action;
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        title: Text(action.label, style: const TextStyle(fontSize: 13)),
                        trailing: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: isRecording ? colorScheme.primaryContainer : null,
                            side: BorderSide(color: isRecording ? colorScheme.primary : colorScheme.outline),
                          ),
                          onPressed: () {
                            setState(() {
                              _recordingAction = isRecording ? null : action;
                              _statusMessage = null;
                            });
                            _captureFocusNode.requestFocus();
                          },
                          child: Text(
                            isRecording ? "按键中..." : cfg.labelOf(action),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isRecording ? colorScheme.onPrimaryContainer : null,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              widget.controller.resetShortcuts();
              setState(() {
                _recordingAction = null;
                _statusMessage = "已恢复默认快捷键";
              });
            },
            icon: const Icon(Icons.restart_alt, size: 18),
            label: Text("reset_default".tr),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text("confirm".tr),
          ),
        ],
      ),
    );
  }
}
