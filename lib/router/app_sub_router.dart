import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/pages/main/controller.dart';
import 'package:hikari_novel_flutter/router/route_path.dart';

class AppSubRouter {
  //当前内容路由的名称
  static String currentContentRouteName = RoutePath.logo;

  //当前右侧子路由深度（0 表示仅剩 logo）
  static int contentStackDepth = 0;

  //正在替换右侧根页面时，屏蔽中间 popUntil 导致的折叠闪烁
  static bool isReplacingRoot = false;

  //子路由ID
  static final int subNavigatorId = 1;

  //子路由Key
  static final GlobalKey<NavigatorState>? subNavigatorKey = Get.nestedKey(subNavigatorId);

  static void _toContentPage(String name, {dynamic arg, bool resetStack = false}) {
    if (resetStack) {
      final nav = subNavigatorKey?.currentState;
      if (nav != null) {
        final isShowing = Get.isRegistered<MainController>() && Get.find<MainController>().showContent.value;
        if (arg == null && name != RoutePath.search && currentContentRouteName == name && contentStackDepth == 1 && isShowing) {
          return;
        }
        isReplacingRoot = true;
        try {
          nav.popUntil((route) => route.isFirst || route.settings.name == RoutePath.logo);
        } finally {
          isReplacingRoot = false;
        }
        nav.pushNamed(name, arguments: arg);
        return;
      }
    }

    if (currentContentRouteName == name) {
      Get.offAndToNamed(name, arguments: arg, id: subNavigatorId);
    } else {
      Get.toNamed(name, arguments: arg, id: subNavigatorId);
    }
  }

  static void closeContent() {
    final nav = subNavigatorKey?.currentState;
    if (nav != null) {
      nav.popUntil((route) => route.isFirst || route.settings.name == RoutePath.logo);
    }
    currentContentRouteName = RoutePath.logo;
    contentStackDepth = 0;
    if (Get.isRegistered<MainController>()) {
      Get.find<MainController>().showContent.value = false;
    }
  }

  static void toNovelDetail({required String aid, bool resetStack = false}) =>
      _toContentPage(RoutePath.novelDetail, arg: aid, resetStack: resetStack);

  static void toComment({required String aid}) => _toContentPage(RoutePath.comment, arg: aid);

  static void toReply({required String aid, required String rid}) => _toContentPage(RoutePath.reply, arg: [aid, rid]);

  static void toUserBookshelf({required String uid}) => _toContentPage(RoutePath.userBookshelf, arg: uid);

  static void toBrowsingHistory({bool resetStack = true}) => _toContentPage(RoutePath.browsingHistory, resetStack: resetStack);

  static void toUserInfo({bool resetStack = true}) => _toContentPage(RoutePath.userInfo, resetStack: resetStack);

  static void toAbout({bool resetStack = true}) => _toContentPage(RoutePath.about, resetStack: resetStack);

  static void toSetting({bool resetStack = true}) => _toContentPage(RoutePath.setting, resetStack: resetStack);

  static void toSearch({required String? author, bool resetStack = false}) =>
      _toContentPage(RoutePath.search, arg: author, resetStack: resetStack);

  static void toCacheQueue() => _toContentPage(RoutePath.cacheQueue);
}
