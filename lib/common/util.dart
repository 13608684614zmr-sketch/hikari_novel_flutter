import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/resource.dart';
import 'package:hikari_novel_flutter/service/local_storage_service.dart';
import 'package:jiffy/jiffy.dart';
import 'package:markdown_widget/markdown_widget.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../models/common/language.dart';
import '../service/api_service.dart';

class Util {
  static String getDateTime(String dateStr) {
    if (!LocalStorageService.instance.getIsRelativeTime()) {
      return dateStr;
    }
    final DateTime inputDate = DateTime.parse(dateStr);
    return Jiffy.parse(inputDate.toString()).fromNow();
  }

  static Locale getCurrentLocale() {
    final language = LocalStorageService.instance.getLanguage();
    if (language == Language.followSystem) {
      if (Get.deviceLocale == Locale("zh", "CN")) {
        return Locale("zh", "CN");
      } else if (Get.deviceLocale == Locale("zh", "TW")) {
        return Locale("zh", "TW");
      } else {
        return Locale("zh", "CN");
      }
    }
    return switch (language) {
      Language.simplifiedChinese => Locale("zh", "CN"),
      Language.traditionalChinese => Locale("zh", "TW"),
      _ => Locale("zh", "CN"),
    };
  }

  static Future<void> checkUpdate(bool mustNotification) async {
    final response = await ApiService.instance.fetchLatestRelease();
    if (response is Success) {
      final data = response.data;
      if (data is! Map || data["tag_name"] == null) return;
      final remoteStr = data["tag_name"].toString().trim(); // e.g. "v0.5.0-beta.1-build16" or "1.2.3-beta.2+2"

      final info = await PackageInfo.fromPlatform();
      final localVer = info.version.trim(); // e.g. "0.5.0-beta.1"
      final localBuild = info.buildNumber.trim();

      String normalizeTag(String raw) {
        var s = raw.startsWith('v') || raw.startsWith('V') ? raw.substring(1) : raw;
        final plusIdx = s.indexOf("+");
        if (plusIdx > 0) s = s.substring(0, plusIdx);
        final buildIdx = s.indexOf("-build");
        if (buildIdx > 0) s = s.substring(0, buildIdx);
        return s.trim();
      }

      int? extractBuild(String raw) {
        final plusMatch = RegExp(r'\+(\d+)$').firstMatch(raw);
        if (plusMatch != null) return int.tryParse(plusMatch.group(1)!);
        final buildMatch = RegExp(r'-build(\d+)$').firstMatch(raw);
        if (buildMatch != null) return int.tryParse(buildMatch.group(1)!);
        return null;
      }

      final remoteBaseVer = normalizeTag(remoteStr);
      final remoteBuild = extractBuild(remoteStr);
      final localBuildInt = int.tryParse(localBuild);
      final bool sameVersion = localVer == remoteBaseVer;
      final bool hasNewBuild = sameVersion && remoteBuild != null && localBuildInt != null && remoteBuild > localBuildInt;
      bool hasNewVersion = !sameVersion || hasNewBuild;

      //不需要通知且没有新版本，直接返回
      if (!mustNotification && !hasNewVersion) return;

      Get.dialog(
        AlertDialog(
          title: Text("check_update".tr),
          content: hasNewVersion
              ? SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text("${"new_version_available".tr}: $remoteStr", style: const TextStyle(fontSize: 16)),
                      const SizedBox(height: 8),
                      MarkdownBlock(data: (data["body"] ?? "").toString()),
                    ],
                  ),
                )
              : Text("no_new_version_available".tr),
          actions: [TextButton(onPressed: Get.back, child: Text("confirm".tr))],
        ),
      );
    } else {
      if (mustNotification) {
        Get.dialog(
          AlertDialog(
            title: Text("check_update".tr),
            content: Text(response.error.toString()),
            actions: [TextButton(onPressed: Get.back, child: Text("confirm".tr))],
          ),
        );
      }
    }
  }
}
