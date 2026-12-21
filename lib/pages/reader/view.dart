import 'dart:io';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/extension.dart';
import 'package:hikari_novel_flutter/models/reader_direction.dart';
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
    if (!kIsDesktopPlatform) return KeyEventResult.ignored;
    if (event is KeyUpEvent) return KeyEventResult.ignored;

    final bool isDown = event is KeyDownEvent;
    final key = event.logicalKey;
    final bool isCtrl = HardwareKeyboard.instance.isControlPressed;
    final bool isAlt = HardwareKeyboard.instance.isAltPressed;
    final bool isShift = HardwareKeyboard.instance.isShiftPressed;

    if (key == LogicalKeyboardKey.f11 && isDown) {
      controller.toggleDesktopFullscreen();
      return KeyEventResult.handled;
    }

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

    if (isCtrl && !isAlt && isDown) {
      if (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add || key == LogicalKeyboardKey.numpadAdd) {
        controller.adjustFontSize(1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract) {
        controller.adjustFontSize(-1);
        return KeyEventResult.handled;
      }
    }

    if (!isCtrl && !isAlt && isDown) {
      if (key == LogicalKeyboardKey.keyC) {
        controller.toggleCatalogueDrawer();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyS) {
        controller.toggleSettingsDrawer();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyM || key == LogicalKeyboardKey.enter) {
        controller.showBar.value = !controller.showBar.value;
        return KeyEventResult.handled;
      }
    }

    // 侧边面板展开时不拦截阅读翻页按键
    if (controller.showCatalogueDrawer.value || controller.showSettingsDrawer.value) {
      return KeyEventResult.ignored;
    }
    if (controller.pageState.value != PageState.success) {
      return KeyEventResult.ignored;
    }

    final direction = controller.readerSettingsState.value.direction;
    if (direction == ReaderDirection.upToDown) {
      if (key == LogicalKeyboardKey.arrowDown) {
        _verticalReadPageKey.currentState?.scrollBy(140);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        _verticalReadPageKey.currentState?.scrollBy(-140);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageDown) {
        _verticalReadPageKey.currentState?.scrollPage(down: true);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageUp) {
        _verticalReadPageKey.currentState?.scrollPage(down: false);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.space) {
        _verticalReadPageKey.currentState?.scrollPage(down: !isShift);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.home && isDown) {
        _verticalReadPageKey.currentState?.scrollToTop();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.end && isDown) {
        _verticalReadPageKey.currentState?.scrollToBottom();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft && isDown) {
        controller.prevChapter();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowRight && isDown) {
        controller.nextChapter();
        return KeyEventResult.handled;
      }
    } else if (isDown) {
      final isRtl = direction == ReaderDirection.rightToLeft;
      if (key == LogicalKeyboardKey.arrowLeft) {
        isRtl ? controller.nextPage() : controller.prevPage();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowRight) {
        isRtl ? controller.prevPage() : controller.nextPage();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageDown || key == LogicalKeyboardKey.arrowDown || (key == LogicalKeyboardKey.space && !isShift)) {
        controller.nextPage();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.pageUp || key == LogicalKeyboardKey.arrowUp || (key == LogicalKeyboardKey.space && isShift)) {
        controller.prevPage();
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

  void _showShortcutHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.keyboard_outlined, size: 22),
            const SizedBox(width: 8),
            Text("keyboard_shortcuts".tr),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SelectableText(
            "shortcut_help_content".tr,
            style: const TextStyle(height: 1.7),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text("confirm".tr)),
        ],
      ),
    );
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
            Obx(() {
              //顶栏
              double statusBarHeight = MediaQuery.of(context).padding.top;
              return AnimatedPositioned(
                top: controller.showBar.value ? 0 : -(kToolbarHeight + statusBarHeight),
                left: 0,
                right: 0,
                duration: const Duration(milliseconds: 120),
                child: AppBar(
                  backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                  title: Text(controller.chapterTitle.value, overflow: TextOverflow.ellipsis),
                  titleSpacing: 0,
                  actions: isDesktop
                      ? [
                          IconButton(
                            tooltip: "${"catalogue".tr} (C)",
                            onPressed: () => _openCatalogue(context),
                            icon: const Icon(Icons.list_alt),
                          ),
                          IconButton(
                            tooltip: "${"setting".tr} (S)",
                            onPressed: () => _openSettings(context),
                            icon: const Icon(Icons.tune),
                          ),
                          Obx(
                            () => IconButton(
                              tooltip: "${controller.isDesktopFullscreen.value ? "exit_fullscreen".tr : "fullscreen".tr} (F11)",
                              onPressed: controller.toggleDesktopFullscreen,
                              icon: Icon(controller.isDesktopFullscreen.value ? Icons.fullscreen_exit : Icons.fullscreen),
                            ),
                          ),
                          IconButton(
                            tooltip: "keyboard_shortcuts".tr,
                            onPressed: () => _showShortcutHelp(context),
                            icon: const Icon(Icons.keyboard_outlined),
                          ),
                          const SizedBox(width: 6),
                        ]
                      : null,
                ),
              );
            }),
            Obx(() {
              //底栏
              double navigationBarHeight = MediaQuery.of(context).padding.bottom;
              int bottomBarHeight = 100;
              return AnimatedPositioned(
                left: 0,
                right: 0,
                bottom: controller.showBar.value ? 0 : -(navigationBarHeight + bottomBarHeight),
                duration: const Duration(milliseconds: 120),
                child: Container(
                  height: navigationBarHeight + bottomBarHeight,
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isDesktop ? 760 : double.infinity),
                    child: Obx(
                      () => Column(
                        children: [
                          SizedBox(width: double.infinity, child: _buildProgressBar(context)),
                          Row(
                            children: [
                              Expanded(
                                child: IconButton(
                                  tooltip: controller.readerSettingsState.value.direction == ReaderDirection.rightToLeft ? "next_chapter".tr : "prev_chapter".tr,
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
                                child: IconButton(
                                  tooltip: "catalogue".tr,
                                  onPressed: () => _openCatalogue(context),
                                  icon: const Icon(Icons.list_alt),
                                ),
                              ),
                              Expanded(
                                child: IconButton(
                                  tooltip: "setting".tr,
                                  onPressed: () => _openSettings(context),
                                  icon: const Icon(Icons.settings_outlined),
                                ),
                              ),
                              TtsService.instance.enabled.value
                                  ? Expanded(
                                      child: IconButton(
                                        tooltip: "listen_to_books".tr,
                                        onPressed: () async {
                                          final tts = TtsService.instance;
                                          final text = controller.text.value;
                                          final cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
                                          if (cleaned.isEmpty) {
                                            showSnackBar(message: "chapter_content_loading_tip".tr, context: context);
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
                                        },
                                        icon: Obx(() {
                                          final tts = TtsService.instance;
                                          if (tts.isPlaying.value) {
                                            return const Icon(Icons.stop_circle_outlined);
                                          }
                                          return const Icon(Icons.play_circle_outline);
                                        }),
                                      ),
                                    )
                                  : Container(),
                              Expanded(
                                child: IconButton(
                                  tooltip: controller.readerSettingsState.value.direction == ReaderDirection.rightToLeft ? "prev_chapter".tr : "next_chapter".tr,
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
                ),
              );
            }),
            if (isDesktop) _buildDesktopSidePanels(context),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopSidePanels(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Obx(() {
      final showCatalogue = controller.showCatalogueDrawer.value;
      final showSettings = controller.showSettingsDrawer.value;
      final isOpen = showCatalogue || showSettings;
      if (!isOpen) return const SizedBox.shrink();

      final double panelWidth = showSettings ? 400 : 360;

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
          //仅一页的情况下
          controller.horizontalProgress.value = 100;
          controller.setReadHistory(); //立即更新历史阅读记录
        } else if (max > 0) {
          controller.horizontalProgress.value = int.parse(((index + 1) / max * 100.0).toStringAsFixed(0)).clamp(0, 100);
          //由controller的debounce监听currentIndex变化，判断是否更新历史阅读记录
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
      // 菜单隐藏时不订阅进度变化，避免滚动过程中重建屏幕外的 Slider
      if (!controller.showBar.value || controller.pageState.value != PageState.success) {
        return const SizedBox(height: 48);
      }
      if (controller.readerSettingsState.value.direction == ReaderDirection.upToDown) {
        int value = controller.verticalProgress.value;

        return SizedBox(
          height: 48,
          child: Row(
            children: [
              SizedBox(width: 60, child: Center(child: Text("$value%"))),
              Expanded(
                child: Slider(
                  activeColor: Theme.of(context).colorScheme.primary,
                  inactiveColor: Theme.of(context).colorScheme.surface,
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
              const SizedBox(width: 60, child: Center(child: Text("100%"))),
            ],
          ),
        );
      } else {
        int value = controller.currentIndex.value + 1;
        int max = controller.maxPage.value;

        if (value > max || max == 1) {
          return SizedBox(height: 48, child: Center(child: Text("only_one_page".tr)));
        }
        return SizedBox(
          height: 48,
          child: Row(
            children: [
              SizedBox(
                width: 60,
                child: Center(
                  child: controller.readerSettingsState.value.direction == ReaderDirection.leftToRight ? Text(value.toString()) : Text(max.toString()),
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
                width: 60,
                child: Center(
                  child: controller.readerSettingsState.value.direction == ReaderDirection.leftToRight ? Text(max.toString()) : Text(value.toString()),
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
    final isDesktop = context.isDesktop;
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
        if (isDesktop) ...[
          const SizedBox(width: 16),
          Expanded(
            child: Obx(() {
              final textColor = (controller.currentTextColor.value ?? Theme.of(context).colorScheme.onSurface).withValues(alpha: 0.7);
              return Text(
                controller.chapterTitle.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: textColor),
              );
            }),
          ),
          const SizedBox(width: 16),
        ] else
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
      return const Icon(Icons.battery_6_bar, size: kSmallIconSize); // ~90%
    } else if (value >= 65) {
      return const Icon(Icons.battery_5_bar, size: kSmallIconSize); // ~80%
    } else if (value >= 45) {
      return const Icon(Icons.battery_4_bar, size: kSmallIconSize); // ~60%
    } else if (value >= 35) {
      return const Icon(Icons.battery_3_bar, size: kSmallIconSize); // ~50%
    } else if (value >= 25) {
      return const Icon(Icons.battery_2_bar, size: kSmallIconSize); // ~30%
    } else if (value >= 15) {
      return const Icon(Icons.battery_1_bar, size: kSmallIconSize); // ~20%
    } else {
      return const Icon(Icons.battery_0_bar, size: kSmallIconSize); // <15%
    }
  }
}
