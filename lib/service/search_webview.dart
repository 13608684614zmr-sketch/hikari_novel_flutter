import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:hikari_novel_flutter/service/local_storage_service.dart';

bool _isCloudflareChallengeHtml(String html) {
  final lower = html.toLowerCase();
  return lower.contains('just a moment') ||
      lower.contains('cf-browser-verification') ||
      lower.contains('_cf_chl_opt') ||
      lower.contains('/cdn-cgi/challenge-platform');
}

/// 若原生 WebView Cookie 池中尚无登录态（例如移动端升级保留了本地配置但尚未重新走登录页），
/// 将已保存的登录 Cookie 补种进去；若 WebView 已含登录态则不覆盖，保留已有的 cf_clearance。
Future<void> _ensureWebViewCookies(WebViewEnvironment? environment, Uri targetUri) async {
  final rawCookie = LocalStorageService.instance.getCookie()?.trim() ?? '';
  if (rawCookie.isEmpty) return;

  try {
    final cookieManager = CookieManager.instance(webViewEnvironment: environment);
    final webUri = WebUri(targetUri.toString());
    final existing = await cookieManager.getCookies(url: webUri);
    final hasSession = existing.any(
      (c) => c.name.trim() == 'jieqiUserInfo' && (c.value?.toString().trim().isNotEmpty ?? false),
    );
    if (hasSession) return;

    final originUri = WebUri(targetUri.origin);
    for (final segment in rawCookie.split(';')) {
      final eq = segment.indexOf('=');
      if (eq <= 0) continue;
      final name = segment.substring(0, eq).trim();
      final value = segment.substring(eq + 1).trim();
      if (name.isEmpty || value.isEmpty) continue;
      await cookieManager.setCookie(
        url: originUri,
        name: name,
        value: value,
        domain: targetUri.host,
        path: '/',
        isSecure: targetUri.scheme == 'https',
      );
    }
  } catch (_) {
    // Cookie 补种失败时不阻塞后续 WebView 加载。
  }
}

/// 使用与登录页相同的原生 WebView（Windows WebView2 / Android WebView / iOS WKWebView），
/// 避免独立 HTTP 客户端在 www.wenku8.cc 搜索时只收到 Welcome。
Future<String> loadSearchPage(WebViewEnvironment? environment, String url) async {
  final result = Completer<String>();
  final targetUri = Uri.parse(url);
  final origin = targetUri.origin;

  await _ensureWebViewCookies(environment, targetUri);

  final view = HeadlessInAppWebView(
    webViewEnvironment: environment,
    initialSettings: InAppWebViewSettings(javaScriptEnabled: true),
    initialUrlRequest: URLRequest(url: WebUri(url)),
    onLoadStop: (controller, location) async {
      if (result.isCompleted || location == null || location.scheme == 'about') return;
      try {
        if (location.scheme != 'https' || location.origin != origin) {
          throw const FormatException('搜索页面跳转到了其他站点');
        }
        final html = await controller.evaluateJavascript(source: 'document.documentElement.outerHTML');
        if (html is! String || html.isEmpty) throw const FormatException('搜索页面为空');
        // 若遇到 Cloudflare 过渡质询页，等待自动跳转后的下一次 onLoadStop。
        if (_isCloudflareChallengeHtml(html)) return;
        if (!result.isCompleted) result.complete(html);
      } catch (error, stack) {
        if (!result.isCompleted) result.completeError(error, stack);
      }
    },
    onReceivedError: (_, request, error) {
      if (error.type == WebResourceErrorType.CANCELLED) return;
      if (request.isForMainFrame == true && !result.isCompleted) {
        result.completeError(StateError(error.description));
      }
    },
  );
  try {
    final response = await Future.wait<Object?>([view.run(), result.future], eagerError: true).timeout(const Duration(seconds: 30));
    return response.last as String;
  } finally {
    await view.dispose();
  }
}
