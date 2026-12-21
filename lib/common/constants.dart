import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

const String kAppName = "Hikari Novel";

const String kLatestUrl = "https://api.github.com/repos/13608684614zmr-sketch/hikari_novel_flutter/releases/latest";

String get kFallbackUserAgent {
  if (kIsWeb) {
    return "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Safari/537.36";
  }
  return switch (defaultTargetPlatform) {
    TargetPlatform.windows => "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Safari/537.36 Edg/135.0.0.0",
    TargetPlatform.iOS => "Mozilla/5.0 (iPad; CPU OS 15_8 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Mobile/15E148 Safari/604.1",
    TargetPlatform.macOS => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15",
    _ => "Mozilla/5.0 (Linux; Android 14; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/135.0.0.0 Mobile Safari/537.36",
  };
}

String? _runtimeUserAgent;

String get kUserAgentString => _runtimeUserAgent ?? kFallbackUserAgent;

Map<String, String> get kUserAgent => {"User-Agent": kUserAgentString};

void setRuntimeUserAgent(String? userAgent) {
  final trimmed = userAgent?.trim() ?? "";
  if (trimmed.isNotEmpty) {
    _runtimeUserAgent = trimmed;
  }
}

const int kStatusBarPadding = 30;

const double kSmallIconSize = 16.0;

final TextStyle kBaseTileTitleTextStyle = TextStyle(fontSize: 15, fontWeight: FontWeight.w500);

final TextStyle kBaseTileSubtitleTextStyle = TextStyle(fontSize: 13);

const double kCardBorderRadius = 6.0;

const EdgeInsets kCommentAndReplyCardPadding = EdgeInsets.fromLTRB(20, 16, 20, 16);

TextStyle get kCommentAndReplyUsernameTextStyle {
  final ctx = Get.context;
  final primaryColor = ctx != null ? Theme.of(ctx).colorScheme.primary : Colors.blue;
  return TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: primaryColor);
}

const int kScrollReadMode = 1;

const int kPageReadMode = 2;
