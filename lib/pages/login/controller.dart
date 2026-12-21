import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/main.dart';
import 'package:hikari_novel_flutter/models/common/wenku8_node.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';
import 'package:hikari_novel_flutter/router/route_path.dart';
import 'package:hikari_novel_flutter/service/api_service.dart';

import '../../common/database/database.dart';
import '../../common/log.dart';
import '../../models/resource.dart';
import '../../parser/parser.dart';
import '../../service/db_service.dart';
import '../../service/local_storage_service.dart';

class LoginController extends GetxController {
  RxBool showLoading = true.obs;
  RxInt loadingProgress = 0.obs;
  final CookieManager cookieManager = CookieManager.instance(webViewEnvironment: webViewEnvironment);
  InAppWebViewController? inAppWebViewController;
  final GlobalKey webViewKey = GlobalKey();
  final InAppWebViewSettings settings = InAppWebViewSettings(isInspectable: kDebugMode, javaScriptEnabled: true);
  RxString currentUrl = "".obs;

  Rx<PageState> pageState = PageState.success.obs;
  RxString errorMsg = "".obs;
  bool _isProcessingLogin = false;

  String get url => "${ApiService.instance.wenku8Node.node}/login.php";

  @override
  void onInit() {
    super.onInit();
    cookieManager.deleteAllCookies();
  }

  Future<void> saveCookie(WebUri uri) async {
    showLoading.value = false;
    if (_isProcessingLogin) return;

    String stage = "checkUri";
    try {
      //存储cookie
      if (uri.toString().contains("wenku8") == true) {
        stage = "getCookies";
        final getCookie = await cookieManager.getCookies(url: uri);

        stage = "checkHasCookie";
        bool hasCookie = ["jieqiUserInfo", "jieqiVisitInfo"].every(
          (keyword) => getCookie.any(
            (cookieItem) => cookieItem.name.trim() == keyword && (cookieItem.value?.toString().trim().isNotEmpty ?? false),
          ),
        );
        if (hasCookie) {
          _isProcessingLogin = true;
          pageState.value = PageState.loading;
          try {
            await inAppWebViewController?.stopLoading();
          } catch (_) {}

          // 保留当前域下的全部有效 Cookie（如 PHPSESSID、jieqiUserInfo、jieqiVisitInfo 等），
          // 避免丢失会话 Cookie 导致后续请求重定向回登录页。
          stage = "buildCookieString";
          final Map<String, String> cookieMap = {};
          for (final item in getCookie) {
            final name = item.name.trim();
            final rawValue = item.value?.toString().trim() ?? "";
            if (name.isEmpty || rawValue.isEmpty) continue;
            cookieMap[name] = ApiService.sanitizeCookieValue(rawValue);
          }
          final cookie = cookieMap.entries.map((e) => "${e.key}=${e.value}").join("; ");

          stage = "saveLocalCookie";
          LocalStorageService.instance.setCookie(cookie);
          stage = "initCookie";
          await ApiService.instance.initCookie();

          stage = "getUserInfo";
          await _getUserInfo();
          stage = "refreshBookshelf";
          await _refreshBookshelf();

          stage = "navigateToMain";
          Get.offAllNamed(RoutePath.main);
        }
      }
    } catch (e, st) {
      Log.e("Login failed ($stage): $e\n$st");

      LocalStorageService.instance.setCookie(null); //清空cookie
      try {
        await ApiService.instance.deleteCookie();
      } catch (_) {}
      _isProcessingLogin = false;

      try {
        await inAppWebViewController?.stopLoading();
      } catch (_) {}

      errorMsg.value = e.toString();
      pageState.value = PageState.error;
    }
  }

  Future<void> _getUserInfo() async {
    final data = await ApiService.instance.getUserInfo();
    switch (data) {
      case Success():
        final info = Parser.getUserInfo(data.data);
        LocalStorageService.instance.setUserInfo(info);
      case Error():
        {
          throw data.error;
        }
    }
  }

  Future<void> _refreshBookshelf() async {
    await DBService.instance.deleteAllBookshelf();

    // 按顺序拉取 6 个书架，避免同时发出 6 个带 PHPSESSID 的并发请求触发站点限流或会话锁阻塞
    for (int index = 0; index < 6; index++) {
      await _insertAll(index);
    }
  }

  Future<void> _insertAll(int index) async {
    final result = await ApiService.instance.getBookshelf(classId: index);
    switch (result) {
      case Success():
        {
          final bookshelf = Parser.getBookshelf(result.data, index);
          if (bookshelf.list.isNotEmpty) {
            final insertData = bookshelf.list.map((e) {
              return BookshelfEntityData(aid: e.aid, bid: e.bid, url: e.url, title: e.title, img: e.img, classId: bookshelf.classId.toString());
            });
            await DBService.instance.insertAllBookshelf(insertData);
          }
        }
      case Error():
        {
          throw result.error;
        }
    }
  }
}
