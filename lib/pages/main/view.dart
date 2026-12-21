import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/extension.dart';
import 'package:hikari_novel_flutter/pages/main/controller.dart';
import 'package:hikari_novel_flutter/pages/novel_detail/controller.dart';

import '../../common/log.dart';
import '../../common/common_widgets.dart';
import '../../router/app_pages.dart';
import '../../router/app_sub_router.dart';
import '../../router/route_path.dart';
import '../bookshelf/controller.dart';

class MainPage extends StatelessWidget {
  MainPage({super.key});

  final controller = Get.put(MainController());

  @override
  Widget build(BuildContext context) {
    final content = context.isLargeScreen() ? _buildLargeScreenScaffold(context) : _buildSmallScreenScaffold();
    if (!context.isDesktop) return content;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          final subNav = AppSubRouter.subNavigatorKey?.currentState;
          if (subNav != null && subNav.canPop()) {
            subNav.pop();
          } else if (controller.showContent.value) {
            AppSubRouter.closeContent();
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () {
          AppSubRouter.toSearch(author: null);
        },
      },
      child: Focus(autofocus: true, child: content),
    );
  }

  Widget _buildSmallScreenScaffold() {
    return Stack(
      children: [
        Obx(
          () => Scaffold(
            body: IndexedStack(index: controller.selectedIndex.value, children: controller.pages),
            bottomNavigationBar: Obx(() {
              if (controller.showBookshelfBottomActionBar.value) {
                BookshelfController bookshelfController = Get.find();
                BookshelfContentController currentTabController = Get.find(tag: "BookshelfContentController ${bookshelfController.tabController.index}");
                return CommonWidgets.bookshelfBottomActionBar(currentTabController, bookshelfController, edgeToEdge: true);
              } else {
                return NavigationBar(
                  selectedIndex: controller.selectedIndex.value,
                  onDestinationSelected: (index) => controller.selectedIndex.value = index,
                  destinations: [
                    NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: "home".tr),
                    NavigationDestination(icon: Icon(Icons.book_outlined), selectedIcon: Icon(Icons.book), label: "bookshelf".tr),
                    NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: "my".tr),
                  ],
                );
              }
            }),
          ),
        ),
        Obx(() => Offstage(offstage: !controller.showContent.value, child: _buildContentNavigator(controller))),
      ],
    );
  }

  Widget _buildLargeScreenScaffold(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDesktop = context.isDesktop;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Row(
        children: [
          Obx(
            () => NavigationRail(
              minWidth: isDesktop ? 76 : 72,
              backgroundColor: isDesktop ? colorScheme.surfaceContainerLowest : null,
              labelType: NavigationRailLabelType.all,
              leading: isDesktop
                  ? Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 16),
                      child: Tooltip(
                        message: "Hikari Novel",
                        child: Image.asset("assets/images/logo_transparent.png", width: 34, height: 34),
                      ),
                    )
                  : null,
              trailing: isDesktop
                  ? Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: "${"search".tr} (Ctrl+K)",
                                onPressed: () => AppSubRouter.toSearch(author: null),
                                icon: const Icon(Icons.search),
                              ),
                              const SizedBox(height: 4),
                              IconButton(
                                tooltip: isDark ? "light_mode".tr : "dark_mode".tr,
                                onPressed: () => controller.toggleLightDarkTheme(context),
                                icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                              ),
                              const SizedBox(height: 4),
                              IconButton(
                                tooltip: "setting".tr,
                                onPressed: AppSubRouter.toSetting,
                                icon: const Icon(Icons.settings_outlined),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : null,
              destinations: [
                NavigationRailDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: Text("home".tr)),
                NavigationRailDestination(icon: Icon(Icons.book_outlined), selectedIcon: Icon(Icons.book), label: Text("bookshelf".tr)),
                NavigationRailDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: Text("my".tr)),
              ],
              selectedIndex: controller.selectedIndex.value,
              onDestinationSelected: (index) => controller.selectedIndex.value = index,
            ),
          ),
          VerticalDivider(width: 1, thickness: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.45)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalWidth = constraints.maxWidth;
                return Obx(() {
                  final showRightPane = controller.showContent.value;
                  final isDragging = controller.isDraggingSplit.value;
                  final leftRatio = isDesktop ? controller.leftPaneRatio.value : 0.5;
                  final double dividerWidth = isDesktop ? (showRightPane ? 7.0 : 0.0) : 1.0;
                  final double availableForPanes = (totalWidth - dividerWidth).clamp(0.0, double.infinity);
                  final double targetOpenWidth = (availableForPanes * (1.0 - leftRatio)).clamp(
                    availableForPanes > 680 ? 340.0 : availableForPanes * 0.45,
                    availableForPanes > 680 ? availableForPanes - 340.0 : availableForPanes * 0.55,
                  );
                  final double rightWidth = (isDesktop && !showRightPane) ? 0.0 : targetOpenWidth;
                  final Duration animDuration = (!isDesktop || isDragging) ? Duration.zero : const Duration(milliseconds: 240);

                  return Row(
                    children: [
                      Expanded(
                        child: IndexedStack(index: controller.selectedIndex.value, children: controller.pages),
                      ),
                      if (isDesktop)
                        AnimatedContainer(
                          duration: animDuration,
                          curve: Curves.easeOutCubic,
                          width: showRightPane ? 7.0 : 0.0,
                          child: showRightPane
                              ? _DesktopSplitDivider(
                                  onDragDelta: (dx) => controller.updateLeftPaneRatio(dx, availableForPanes),
                                  onDragStateChanged: (active) => controller.isDraggingSplit.value = active,
                                )
                              : const SizedBox.shrink(),
                        )
                      else
                        VerticalDivider(width: 1, thickness: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.45)),
                      AnimatedContainer(
                        duration: animDuration,
                        curve: Curves.easeOutCubic,
                        width: rightWidth,
                        clipBehavior: Clip.hardEdge,
                        decoration: const BoxDecoration(),
                        child: OverflowBox(
                          minWidth: targetOpenWidth,
                          maxWidth: targetOpenWidth,
                          alignment: AlignmentDirectional.centerStart,
                          child: IgnorePointer(
                            ignoring: isDesktop && !showRightPane,
                            child: AnimatedOpacity(
                              duration: animDuration,
                              curve: Curves.easeOutCubic,
                              opacity: (!isDesktop || showRightPane) ? 1.0 : 0.0,
                              child: Column(
                                children: [
                                  if (isDesktop)
                                    Container(
                                      height: 36,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      decoration: BoxDecoration(
                                        color: colorScheme.surfaceContainerLow,
                                        border: Border(bottom: BorderSide(color: colorScheme.outlineVariant.withValues(alpha: 0.45))),
                                      ),
                                      child: Row(
                                        children: [
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            iconSize: 18,
                                            tooltip: "back_to_previous_web_page".tr,
                                            onPressed: () {
                                              final nav = AppSubRouter.subNavigatorKey?.currentState;
                                              if (nav != null && nav.canPop()) {
                                                nav.pop();
                                              }
                                            },
                                            icon: const Icon(Icons.arrow_back),
                                          ),
                                          const Spacer(),
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8),
                                            ),
                                            onPressed: AppSubRouter.closeContent,
                                            icon: const Icon(Icons.close, size: 16),
                                            label: Text("close_panel".tr, style: const TextStyle(fontSize: 12)),
                                          ),
                                        ],
                                      ),
                                    ),
                                  Expanded(child: _buildContentNavigator(controller)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopSplitDivider extends StatefulWidget {
  const _DesktopSplitDivider({required this.onDragDelta, required this.onDragStateChanged});

  final ValueChanged<double> onDragDelta;
  final ValueChanged<bool> onDragStateChanged;

  @override
  State<_DesktopSplitDivider> createState() => _DesktopSplitDividerState();
}

class _DesktopSplitDividerState extends State<_DesktopSplitDivider> {
  bool _hovered = false;
  bool _dragging = false;

  void _setDragging(bool value) {
    if (_dragging == value) return;
    setState(() => _dragging = value);
    widget.onDragStateChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final active = _hovered || _dragging;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _setDragging(true),
        onHorizontalDragUpdate: (details) => widget.onDragDelta(details.delta.dx),
        onHorizontalDragEnd: (_) => _setDragging(false),
        onHorizontalDragCancel: () => _setDragging(false),
        child: SizedBox(
          width: 7,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: active ? 3 : 1,
              color: active ? colorScheme.primary.withValues(alpha: 0.7) : colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}

//子路由
Widget _buildContentNavigator(MainController controller) {
  return PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) {
        //单独处理内层返回事件
        try {
          NovelDetailController novelDetailController = Get.find();
          if (novelDetailController.isSelectionMode.value) {
            novelDetailController.exitSelectionMode();
            return;
          }
        } catch (_) {
          Log.i("novelDetailController is null");
        }

        //下面是通用处理方式
        final ctx = Get.context;
        if (ctx != null && Navigator.canPop(ctx)) {
          Get.back();
          return;
        } else if (AppSubRouter.subNavigatorKey?.currentState?.canPop() == true) {
          AppSubRouter.subNavigatorKey!.currentState!.pop();
          return;
        }
      }
    },
    child: ClipRect(
      child: Navigator(
        key: AppSubRouter.subNavigatorKey,
        initialRoute: RoutePath.logo,
        observers: [SubNavigatorObserver()],
        onGenerateRoute: (settings) => AppRoutes.subRoutePages(settings),
      ),
    ),
  );
}

//子路由监听
class SubNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route route, Route? previousRoute) {
    super.didPush(route, previousRoute);
    if (previousRoute != null) {
      var routeName = route.settings.name ?? "";
      AppSubRouter.currentContentRouteName = routeName;
      Get.find<MainController>().showContent.value = routeName != RoutePath.logo;
    }
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    super.didPop(route, previousRoute);
    var routeName = previousRoute?.settings.name ?? "";
    AppSubRouter.currentContentRouteName = routeName;
    Get.find<MainController>().showContent.value = routeName != RoutePath.logo;
  }
}
