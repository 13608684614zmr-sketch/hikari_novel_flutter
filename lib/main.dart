import 'package:dynamic_color/dynamic_color.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/app_translations.dart';
import 'package:hikari_novel_flutter/common/constants.dart';
import 'package:hikari_novel_flutter/common/log.dart';
import 'package:hikari_novel_flutter/common/util.dart';
import 'package:hikari_novel_flutter/service/api_service.dart';
import 'package:hikari_novel_flutter/service/search_webview.dart';
import 'package:hikari_novel_flutter/service/chapter_downloader_service.dart';
import 'package:hikari_novel_flutter/router/app_pages.dart';
import 'package:hikari_novel_flutter/router/route_path.dart';
import 'package:hikari_novel_flutter/service/db_service.dart';
import 'package:hikari_novel_flutter/service/local_storage_service.dart';
import 'package:hikari_novel_flutter/service/tts_service.dart';
import 'package:jiffy/jiffy.dart';
import 'package:path_provider/path_provider.dart';

final localhostServer = InAppLocalhostServer(documentRoot: 'assets');
WebViewEnvironment? webViewEnvironment;

bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

bool get _isWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

void main() async {
  WidgetsBinding widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  FlutterError.onError = (FlutterErrorDetails details) {
    Log.e("FlutterError: ${details.exceptionAsString()}\n${details.stack}");
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    Log.e("Unhandled platform error: $error\n$stack");
    return true;
  };

  await Get.put(LocalStorageService()).init();

  if (_isWindows) {
    try {
      final availableVersion = await WebViewEnvironment.getAvailableVersion();
      if (availableVersion != null) {
        final supportDir = await getApplicationSupportDirectory();
        webViewEnvironment = await WebViewEnvironment.create(
          settings: WebViewEnvironmentSettings(userDataFolder: "${supportDir.path}\\webview2"),
        );
      }
    } catch (e) {
      Log.e("WebViewEnvironment init failed: $e");
    }
  } else if (_isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(kDebugMode);
  }

  await _initUserAgent();
  final environment = webViewEnvironment;
  final bool supportsHeadlessSearch =
      !kIsWeb &&
      (_isWindows
          ? environment != null
          : (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS));
  Get.put(ApiService(searchPageLoader: supportsHeadlessSearch ? (url) => loadSearchPage(environment, url) : null));
  Get.put(ChapterDownloaderService());
  Get.put(DBService()).init();
  try {
    await Get.put(TtsService()).init();
  } catch (e) {
    Log.e("TtsService init failed: $e");
  }

  _init();
  await Jiffy.setLocale(Util.getCurrentLocale().toString());
  await ApiService.instance.initCookie(); //初始化cookie

  FlutterNativeSplash.remove();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    //自定义颜色
    Color brandColor = LocalStorageService.instance.getCustomColor();
    //深浅模式
    ThemeMode currentThemeValue = LocalStorageService.instance.getThemeMode();
    //是否动态取色
    bool isDynamicColor = LocalStorageService.instance.getIsDynamicColor();

    if (_isAndroid) {
      return AndroidApp(brandColor: brandColor, isDynamicColor: isDynamicColor, currentThemeValue: currentThemeValue);
    } else {
      return OtherApp(brandColor: brandColor, currentThemeValue: currentThemeValue);
    }
  }
}

class AndroidApp extends StatelessWidget {
  const AndroidApp({super.key, required this.brandColor, required this.isDynamicColor, required this.currentThemeValue});

  final Color brandColor;
  final bool isDynamicColor;
  final ThemeMode currentThemeValue;

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: ((ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        ColorScheme? lightColorScheme;
        ColorScheme? darkColorScheme;
        if (lightDynamic != null && darkDynamic != null && isDynamicColor) {
          // dynamic取色成功
          lightColorScheme = lightDynamic.harmonized();
          darkColorScheme = darkDynamic.harmonized();
        } else {
          // dynamic取色失败，采用品牌色
          lightColorScheme = ColorScheme.fromSeed(seedColor: brandColor, brightness: Brightness.light);
          darkColorScheme = ColorScheme.fromSeed(seedColor: brandColor, brightness: Brightness.dark);
        }
        return BuildMainApp(lightColorScheme: lightColorScheme, darkColorScheme: darkColorScheme, currentThemeValue: currentThemeValue);
      }),
    );
  }
}

class OtherApp extends StatelessWidget {
  const OtherApp({super.key, required this.brandColor, required this.currentThemeValue});

  final Color brandColor;
  final ThemeMode currentThemeValue;

  @override
  Widget build(BuildContext context) {
    return BuildMainApp(
      lightColorScheme: ColorScheme.fromSeed(seedColor: brandColor, brightness: Brightness.light),
      darkColorScheme: ColorScheme.fromSeed(seedColor: brandColor, brightness: Brightness.dark),
      currentThemeValue: currentThemeValue,
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };
}

class BuildMainApp extends StatelessWidget {
  const BuildMainApp({super.key, required this.lightColorScheme, required this.darkColorScheme, required this.currentThemeValue});

  final ColorScheme lightColorScheme;
  final ColorScheme darkColorScheme;
  final ThemeMode currentThemeValue;

  SnackBarThemeData _buildSnackBarTheme(ColorScheme scheme) {
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      actionTextColor: scheme.primary,
      backgroundColor: scheme.onSurface,
      closeIconColor: scheme.surface,
      contentTextStyle: TextStyle(color: scheme.surface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      showCloseIcon: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? desktopFont = _isWindows ? "Microsoft YaHei" : null;
    const pageTransitions = PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: ZoomPageTransitionsBuilder(allowEnterRouteSnapshotting: false),
      },
    );

    return GetMaterialApp(
      title: kAppName,
      scrollBehavior: const _AppScrollBehavior(),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: lightColorScheme,
        snackBarTheme: _buildSnackBarTheme(lightColorScheme),
        pageTransitionsTheme: pageTransitions,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        fontFamily: desktopFont,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: darkColorScheme,
        snackBarTheme: _buildSnackBarTheme(darkColorScheme),
        pageTransitionsTheme: pageTransitions,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        fontFamily: desktopFont,
      ),
      themeMode: currentThemeValue,
      translations: AppTranslations(),
      locale: Util.getCurrentLocale(),
      fallbackLocale: Locale("zh", "CN"),
      getPages: AppRoutes.mainRoutePages,
      initialRoute: LocalStorageService.instance.getCookie() != null ? RoutePath.main : RoutePath.welcome, //初始页面
    );
  }
}

Future<void> _initUserAgent() async {
  try {
    if (InAppWebViewController.isMethodSupported(PlatformInAppWebViewControllerMethod.getDefaultUserAgent)) {
      final ua = await InAppWebViewController.getDefaultUserAgent();
      setRuntimeUserAgent(ua);
    }
  } catch (_) {}
}

void _init() {
  // 小白条、导航栏沉浸
  if (_isAndroid) {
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

  EasyRefresh.defaultHeaderBuilder = () => MaterialHeader();
  EasyRefresh.defaultFooterBuilder = () => ClassicFooter(
    dragText: "drag_text_load".tr,
    armedText: "armed_text_load".tr,
    readyText: "ready_text_load".tr,
    processingText: "processing_text_load".tr,
    processedText: "processed_text_load".tr,
    noMoreText: "no_more_text".tr,
    failedText: "failed_text_load".tr,
    messageText: "message_text".tr,
  );
}
