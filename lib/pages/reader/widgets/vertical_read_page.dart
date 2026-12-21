import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../common/constants.dart';
import '../../../common/extension.dart';
import '../../../router/route_path.dart';

class VerticalReadPage extends StatefulWidget {
  final String text;
  final List<String> images;
  final int initialOffset;
  final EdgeInsets padding;
  final TextStyle style;
  final int paraSpacing;
  final int paraIndent;
  final double? maxContentWidth;
  final String? chapterTitle;
  final bool hasPrevChapter;
  final bool hasNextChapter;
  final void Function(double position, double max) onScroll;
  final void Function(double position, double max)? onScrollEnd;
  final VoidCallback? onPrevChapter;
  final VoidCallback? onNextChapter;
  final VoidCallback? onOpenCatalogue;

  const VerticalReadPage(
    this.text,
    this.images, {
    required this.initialOffset,
    required this.padding,
    required this.style,
    required this.paraSpacing,
    required this.paraIndent,
    this.maxContentWidth,
    this.chapterTitle,
    this.hasPrevChapter = true,
    this.hasNextChapter = true,
    required this.onScroll,
    this.onScrollEnd,
    this.onPrevChapter,
    this.onNextChapter,
    this.onOpenCatalogue,
    super.key,
  });

  @override
  State<StatefulWidget> createState() => VerticalReadPageState();
}

class _VerticalReaderScrollBehavior extends ScrollBehavior {
  const _VerticalReaderScrollBehavior();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

class VerticalReadPageState extends State<VerticalReadPage> with SingleTickerProviderStateMixin {
  static const double _triggerOffset = 80.0;
  static const double _maxVisualOffset = 112.0;

  late final ScrollController controller;
  late final AnimationController _reboundController;
  final ValueNotifier<double> _edgePullOffset = ValueNotifier<double>(0.0);

  List<ReaderItem> _items = [];
  bool _restored = false;

  String text = "";
  List<String> images = [];
  TextStyle textStyle = const TextStyle();
  EdgeInsets padding = EdgeInsets.zero;
  EdgeInsets _paraBottomPadding = EdgeInsets.zero;
  late int paraIndent;
  late int paraSpacing;

  late String _lastLayoutSig;

  int _lastReportedProgress = -1;
  double _rawPullDistance = 0.0;
  double _reboundStartOffset = 0.0;
  bool _hapticTriggered = false;
  bool _chapterActionPending = false;

  @override
  void initState() {
    super.initState();
    _lastLayoutSig = _layoutSignature();
    controller = ScrollController();
    controller.addListener(_onScroll);
    _reboundController = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))
      ..addListener(() {
        final t = Curves.easeOutCubic.transform(_reboundController.value);
        _edgePullOffset.value = _reboundStartOffset * (1.0 - t);
      });
    resetPage();
  }

  @override
  void dispose() {
    controller.removeListener(_onScroll);
    controller.dispose();
    _reboundController.dispose();
    _edgePullOffset.dispose();
    super.dispose();
  }

  double get currentPositionPixels => controller.hasClients ? controller.position.pixels : 0.0;

  double get maxPositionPixels => controller.hasClients ? controller.position.maxScrollExtent : 0.0;

  void _onScroll() {
    if (!controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions) return;

    final max = position.maxScrollExtent;
    if (max <= 0) return;

    final pixels = position.pixels;
    final progress = ((pixels / max) * 100.0).clamp(0.0, 100.0).toInt();
    if (progress != _lastReportedProgress) {
      _lastReportedProgress = progress;
      widget.onScroll(pixels, max);
    }
  }

  bool _restoreInitialPosition() {
    if (!controller.hasClients) return false;

    final position = controller.position;
    if (!position.hasContentDimensions) return false;

    final max = position.maxScrollExtent;
    final targetOffset = widget.initialOffset.toDouble().clamp(0.0, max);

    controller.jumpTo(targetOffset);

    final pixels = position.pixels;
    _lastReportedProgress = max > 0 ? ((pixels / max) * 100.0).clamp(0.0, 100.0).toInt() : 100;
    widget.onScroll(pixels, max);
    return true;
  }

  /// 进度跳转
  /// - [value] 范围为0-100的值
  void jumpToProgress(double value) {
    if (!controller.hasClients) return;
    final max = maxPositionPixels;
    final targetOffset = (max * (value / 100.0)).clamp(0.0, max);
    controller.jumpTo(targetOffset);
  }

  void notifyScrollEndNow() {
    if (!controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions) return;
    widget.onScrollEnd?.call(position.pixels, position.maxScrollExtent);
  }

  /// 桌面端键盘平滑滚动偏移（正值向下，负值向上）
  void scrollBy(double delta, {bool animate = true}) {
    if (!controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions) return;
    final target = (position.pixels + delta).clamp(0.0, position.maxScrollExtent);
    if (animate) {
      controller.animateTo(target, duration: const Duration(milliseconds: 160), curve: Curves.easeOutCubic);
    } else {
      controller.jumpTo(target);
    }
  }

  /// 桌面端翻屏（Space / PageDown / PageUp）
  void scrollPage({required bool down}) {
    if (!controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions) return;
    final step = (position.viewportDimension * 0.82).clamp(180.0, 1200.0);
    scrollBy(down ? step : -step);
  }

  void scrollToTop() {
    if (!controller.hasClients) return;
    controller.animateTo(0.0, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
  }

  void scrollToBottom() {
    if (!controller.hasClients) return;
    final position = controller.position;
    if (!position.hasContentDimensions) return;
    controller.animateTo(position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic);
  }

  void resetPage() {
    text = widget.text;
    textStyle = widget.style;
    images = List<String>.from(widget.images);
    padding = widget.padding;
    paraIndent = widget.paraIndent;
    paraSpacing = widget.paraSpacing;
    _paraBottomPadding = paraSpacing > 0 ? EdgeInsets.only(bottom: paraSpacing.toDouble()) : EdgeInsets.zero;
    _lastReportedProgress = -1;
    _chapterActionPending = false;
    _resetEdgePullImmediate();

    if (text.isEmpty && images.isEmpty) {
      setState(() {
        _items = [];
      });
      return;
    }

    _splitItems();
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant VerticalReadPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final contentChanged = widget.text != oldWidget.text || !listEquals(widget.images, oldWidget.images);
    final newSig = _layoutSignature();
    if (contentChanged) {
      _lastLayoutSig = newSig;
      _restored = false;
      resetPage();
      return;
    }

    if (newSig != _lastLayoutSig) {
      _lastLayoutSig = newSig;
      resetPage();
    }
  }

  void _resetEdgePullImmediate() {
    _reboundController.stop();
    _rawPullDistance = 0.0;
    _hapticTriggered = false;
    _edgePullOffset.value = 0.0;
  }

  void _animateEdgePullBack() {
    _rawPullDistance = 0.0;
    _hapticTriggered = false;
    final current = _edgePullOffset.value;
    if (current.abs() < 0.5) {
      _edgePullOffset.value = 0.0;
      return;
    }
    _reboundStartOffset = current;
    _reboundController.forward(from: 0.0);
  }

  void _applyRawPull(double nextRaw) {
    _reboundController.stop();
    _rawPullDistance = nextRaw;
    final sign = nextRaw >= 0 ? 1.0 : -1.0;
    final absRaw = nextRaw.abs();
    final visual = sign * _maxVisualOffset * (1.0 - math.exp(-absRaw / 135.0));
    _edgePullOffset.value = visual;

    final armed = visual.abs() >= _triggerOffset;
    if (armed && !_hapticTriggered) {
      _hapticTriggered = true;
      if (!kIsDesktopPlatform) {
        HapticFeedback.lightImpact();
      }
    } else if (!armed && _hapticTriggered) {
      _hapticTriggered = false;
    }
  }

  void _triggerChapterSwitch(bool isPrev) {
    _chapterActionPending = true;
    _animateEdgePullBack();
    if (isPrev) {
      widget.onPrevChapter?.call();
    } else {
      widget.onNextChapter?.call();
    }
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        _chapterActionPending = false;
      }
    });
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }

    if (notification is OverscrollNotification) {
      // Only respond to active user drags (ignore ballistic fling overscroll).
      if (notification.dragDetails == null || _chapterActionPending) {
        return false;
      }

      final delta = notification.overscroll;
      if (delta < 0 && widget.onPrevChapter != null) {
        // Pulling down at top -> positive _rawPullDistance
        final base = _rawPullDistance > 0 ? _rawPullDistance : 0.0;
        _applyRawPull(base - delta);
      } else if (delta > 0 && widget.onNextChapter != null) {
        // Pulling up at bottom -> negative _rawPullDistance
        final base = _rawPullDistance < 0 ? _rawPullDistance : 0.0;
        _applyRawPull(base - delta);
      }
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      if (_rawPullDistance != 0.0 && notification.scrollDelta != null) {
        final delta = notification.scrollDelta!;
        if (_rawPullDistance > 0 && delta > 0) {
          final next = _rawPullDistance - delta;
          if (next <= 0) {
            _resetEdgePullImmediate();
          } else {
            _applyRawPull(next);
          }
        } else if (_rawPullDistance < 0 && delta < 0) {
          final next = _rawPullDistance - delta;
          if (next >= 0) {
            _resetEdgePullImmediate();
          } else {
            _applyRawPull(next);
          }
        }
      }
      return false;
    }

    if (notification is ScrollEndNotification) {
      final visual = _edgePullOffset.value;
      if (!_chapterActionPending && visual.abs() >= _triggerOffset) {
        _triggerChapterSwitch(visual > 0);
      } else if (_edgePullOffset.value != 0.0 || _rawPullDistance != 0.0) {
        _animateEdgePullBack();
      }

      if (notification.metrics.hasContentDimensions) {
        final pixels = notification.metrics.pixels;
        final max = notification.metrics.maxScrollExtent;
        if (max > 0) {
          final progress = ((pixels / max) * 100.0).clamp(0.0, 100.0).toInt();
          if (progress != _lastReportedProgress) {
            _lastReportedProgress = progress;
            widget.onScroll(pixels, max);
          }
        }
        widget.onScrollEnd?.call(pixels, max);
      }
      return false;
    }

    if (notification is UserScrollNotification && notification.direction == ScrollDirection.idle) {
      if (_edgePullOffset.value != 0.0 && !_reboundController.isAnimating) {
        final visual = _edgePullOffset.value;
        if (!_chapterActionPending && visual.abs() >= _triggerOffset) {
          _triggerChapterSwitch(visual > 0);
        } else {
          _animateEdgePullBack();
        }
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!_restored) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _restored) return;
        _restored = _restoreInitialPosition();
      });
    }

    final mediaSize = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final colorScheme = Theme.of(context).colorScheme;
    final topSafeInset = MediaQuery.paddingOf(context).top;
    final isDesktop = context.isDesktop;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double viewportWidth = constraints.maxWidth.isFinite && constraints.maxWidth > 0 ? constraints.maxWidth : mediaSize.width;
        final double? configuredMax = widget.maxContentWidth;
        final bool applyColumnLimit = isDesktop && configuredMax != null && configuredMax > 0 && configuredMax < 1380 && viewportWidth > configuredMax;
        final double extraSideInset = applyColumnLimit ? ((viewportWidth - configuredMax) / 2.0) : 0.0;
        final EdgeInsets effectivePadding = EdgeInsets.fromLTRB(
          padding.left + extraSideInset,
          padding.top + (isDesktop ? 16 : 0),
          padding.right + extraSideInset,
          padding.bottom + (isDesktop ? 28 : 0),
        );
        final double effectiveContentWidth = (viewportWidth - effectivePadding.left - effectivePadding.right).clamp(240.0, viewportWidth);
        final int imageCacheWidth = (effectiveContentWidth * dpr).round().clamp(360, 2160);

        Widget scrollView = CustomScrollView(
          controller: controller,
          dragStartBehavior: DragStartBehavior.down,
          scrollCacheExtent: const ScrollCacheExtent.viewport(1.5),
          physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            if (isDesktop && (widget.chapterTitle?.trim().isNotEmpty ?? false))
              SliverPadding(
                padding: EdgeInsets.fromLTRB(effectivePadding.left, effectivePadding.top, effectivePadding.right, 16),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.chapterTitle!,
                        style: textStyle.copyWith(
                          fontSize: (textStyle.fontSize ?? 16) + 6,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: (textStyle.color ?? colorScheme.onSurface).withValues(alpha: 0.16)),
                    ],
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                effectivePadding.left,
                isDesktop && (widget.chapterTitle?.trim().isNotEmpty ?? false) ? 8 : effectivePadding.top,
                effectivePadding.right,
                isDesktop ? 20 : effectivePadding.bottom,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, index) {
                    final item = _items[index];
                    switch (item.type) {
                      case ReaderItemType.text:
                        return _buildText(item.content);
                      case ReaderItemType.image:
                        return _buildImage(item.content, item.index!, imageCacheWidth);
                    }
                  },
                  childCount: _items.length,
                  addAutomaticKeepAlives: false,
                  addRepaintBoundaries: false,
                ),
              ),
            ),
            if (isDesktop)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(effectivePadding.left, 12, effectivePadding.right, effectivePadding.bottom + 24),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      Divider(height: 1, color: (textStyle.color ?? colorScheme.onSurface).withValues(alpha: 0.16)),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: widget.hasPrevChapter ? widget.onPrevChapter : null,
                            icon: const Icon(Icons.chevron_left),
                            label: Text("prev_chapter".tr),
                          ),
                          if (widget.onOpenCatalogue != null)
                            OutlinedButton.icon(
                              onPressed: widget.onOpenCatalogue,
                              icon: const Icon(Icons.list_alt, size: 18),
                              label: Text("catalogue".tr),
                            ),
                          FilledButton.icon(
                            onPressed: widget.hasNextChapter ? widget.onNextChapter : null,
                            icon: const Icon(Icons.chevron_right),
                            iconAlignment: IconAlignment.end,
                            label: Text("next_chapter".tr),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );

        if (isDesktop) {
          scrollView = Scrollbar(
            controller: controller,
            interactive: true,
            radius: const Radius.circular(4),
            child: scrollView,
          );
        }

        return Stack(
          children: [
            RepaintBoundary(
              child: NotificationListener<ScrollNotification>(
                onNotification: _handleScrollNotification,
                child: ScrollConfiguration(
                  behavior: const _VerticalReaderScrollBehavior(),
                  child: scrollView,
                ),
              ),
            ),
            // Top & bottom edge pull indicator for prev/next chapter (isolated from list rebuilds)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _edgePullOffset,
                    builder: (_, pull, _) {
                      if (pull.abs() < 2.0) {
                        return const SizedBox.shrink();
                      }
                      final isTop = pull > 0;
                      final progress = (pull.abs() / _triggerOffset).clamp(0.0, 1.0);
                      final armed = pull.abs() >= _triggerOffset;
                      return Align(
                        alignment: isTop ? Alignment.topCenter : Alignment.bottomCenter,
                        child: Transform.translate(
                          offset: Offset(
                            0,
                            isTop ? (topSafeInset + pull - 40.0) : (pull + 40.0),
                          ),
                          child: Opacity(
                            opacity: progress,
                            child: Transform.scale(
                              scale: armed ? 1.08 : (0.85 + 0.15 * progress),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: armed ? colorScheme.primary : colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                padding: const EdgeInsets.all(12),
                                child: Icon(
                                  isTop ? Icons.arrow_circle_up : Icons.arrow_circle_down,
                                  color: armed ? colorScheme.onPrimary : colorScheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildText(String content) {
    final textWidget = Text(
      content,
      style: textStyle,
      textScaler: TextScaler.noScaling,
    );
    if (paraSpacing <= 0) {
      return textWidget;
    }
    return Padding(
      padding: _paraBottomPadding,
      child: textWidget,
    );
  }

  Widget _buildImage(String url, int index, int cacheWidth) {
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: GestureDetector(
          onDoubleTap: () => Get.toNamed(RoutePath.photo, arguments: {"gallery_mode": true, "list": images, "index": index}),
          onLongPress: () => Get.toNamed(RoutePath.photo, arguments: {"gallery_mode": true, "list": images, "index": index}),
          child: CachedNetworkImage(
            width: double.infinity,
            imageUrl: url,
            httpHeaders: kUserAgent,
            fit: BoxFit.fitWidth,
            memCacheWidth: cacheWidth,
            maxWidthDiskCache: cacheWidth,
            fadeInDuration: const Duration(milliseconds: 120),
            progressIndicatorBuilder: (context, url, progress) => SizedBox(
              height: 240,
              child: Center(child: CircularProgressIndicator(value: progress.progress)),
            ),
            errorWidget: (context, url, error) => Column(children: [const Icon(Icons.error_outline), Text(error.toString())]),
          ),
        ),
      ),
    );
  }

  void _splitItems() {
    final indentPrefix = paraIndent > 0 ? '\u3000' * paraIndent : '';
    final paragraphs = widget.text.split('\n\n');

    final items = <ReaderItem>[];
    for (final para in paragraphs) {
      final trimmed = para.trimLeft();
      if (trimmed.isEmpty) continue;
      items.add(ReaderItem.text(indentPrefix.isEmpty ? trimmed : '$indentPrefix$trimmed'));
    }

    for (int i = 0; i < widget.images.length; i++) {
      items.add(ReaderItem.image(widget.images[i], i));
    }

    _items = items;
  }

  // 排版几何参数的签名
  String _layoutSignature() {
    final s = widget.style;
    final p = widget.padding;

    return [
      s.fontFamily,
      s.fontSize,
      s.height,
      s.letterSpacing,
      s.wordSpacing,
      s.color?.toARGB32(),
      p.left,
      p.right,
      p.top,
      p.bottom,
      widget.paraIndent,
      widget.paraSpacing,
      widget.maxContentWidth,
    ].join("|");
  }
}

enum ReaderItemType { text, image }

class ReaderItem {
  final ReaderItemType type;
  final String content;
  final int? index;

  const ReaderItem.text(this.content) : type = ReaderItemType.text, index = null;

  const ReaderItem.image(this.content, this.index) : type = ReaderItemType.image;
}
