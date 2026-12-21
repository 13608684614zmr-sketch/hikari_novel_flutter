import 'dart:io';

import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/constants.dart';
import 'package:hikari_novel_flutter/models/common/language.dart';
import 'package:hikari_novel_flutter/models/common/wenku8_node.dart';
import 'package:hikari_novel_flutter/pages/reader/widgets/reader_setting.dart';
import 'package:hikari_novel_flutter/pages/setting/controller.dart';
import 'package:hikari_novel_flutter/widgets/custom_tile.dart';
import 'package:jiffy/jiffy.dart';

import '../../service/local_storage_service.dart';

class SettingPage extends StatelessWidget {
  SettingPage({super.key});

  final controller = Get.put(SettingController());

  static const List<Color> _themeColorPresets = <Color>[
    Colors.blue,
    Colors.indigo,
    Colors.deepPurple,
    Colors.purple,
    Colors.pink,
    Colors.red,
    Colors.deepOrange,
    Colors.orange,
    Colors.amber,
    Colors.teal,
    Colors.green,
    Colors.lightGreen,
    Colors.cyan,
    Colors.blueGrey,
    Colors.brown,
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text("setting".tr),
          titleSpacing: 0,
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerHeight: 0,
            tabs: [
              Tab(text: "general_settings".tr),
              Tab(text: "reader_basic".tr),
              Tab(text: "reader_theme".tr),
              Tab(text: "listen_to_books".tr),
              Tab(text: "margin".tr),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildGeneralSettings(context),
            const ReaderSettingBasicView(),
            const ReaderSettingThemeView(),
            const ReaderSettingListenView(),
            const ReaderSettingMarginView(),
          ],
        ),
      ),
    );
  }

  Widget _buildGeneralSettings(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Obx(() {
          final current = controller.language.value;
          final sub = switch (current) {
            Language.followSystem => "follow_system".tr,
            Language.simplifiedChinese => "简体中文",
            Language.traditionalChinese => "繁體中文",
          };
          return ExpansionTile(
            shape: const Border(),
            leading: const Icon(Icons.language),
            title: Text("language".tr, style: kBaseTileTitleTextStyle),
            subtitle: Text(sub, style: kBaseTileSubtitleTextStyle),
            children: [
              RadioGroup<Language>(
                groupValue: current,
                onChanged: (v) {
                  if (v != null) controller.changeLanguage(v);
                },
                child: Column(
                  children: [
                    RadioListTile<Language>(dense: true, value: Language.followSystem, title: Text("follow_system".tr)),
                    const RadioListTile<Language>(dense: true, value: Language.simplifiedChinese, title: Text("简体中文")),
                    const RadioListTile<Language>(dense: true, value: Language.traditionalChinese, title: Text("繁體中文")),
                  ],
                ),
              ),
            ],
          );
        }),
        Obx(() {
          final current = controller.themeMode.value;
          final sub = switch (current) {
            ThemeMode.system => "follow_system".tr,
            ThemeMode.light => "light_mode".tr,
            ThemeMode.dark => "dark_mode".tr,
          };
          return ExpansionTile(
            shape: const Border(),
            leading: const Icon(Icons.palette_outlined),
            title: Text("theme_mode".tr, style: kBaseTileTitleTextStyle),
            subtitle: Text(sub, style: kBaseTileSubtitleTextStyle),
            children: [
              RadioGroup<ThemeMode>(
                groupValue: current,
                onChanged: (v) {
                  if (v != null) controller.changeThemeMode(v);
                },
                child: Column(
                  children: [
                    RadioListTile<ThemeMode>(dense: true, value: ThemeMode.system, title: Text("follow_system".tr)),
                    RadioListTile<ThemeMode>(dense: true, value: ThemeMode.light, title: Text("light_mode".tr)),
                    RadioListTile<ThemeMode>(dense: true, value: ThemeMode.dark, title: Text("dark_mode".tr)),
                  ],
                ),
              ),
            ],
          );
        }),
        Offstage(
          offstage: !Platform.isAndroid,
          child: Obx(
            () => SwitchTile(
              title: "dynamic_color_mode".tr,
              leading: const Icon(Icons.colorize),
              onChanged: (value) => controller.changeIsDynamicColor(value),
              value: controller.isDynamicColor.value,
            ),
          ),
        ),
        Obx(
          () => Offstage(
            offstage: controller.isDynamicColor.value && Platform.isAndroid,
            child: ExpansionTile(
              shape: const Border(),
              leading: const Icon(Icons.format_color_fill_outlined),
              title: Text("theme_color".tr, style: kBaseTileTitleTextStyle),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    ColorIndicator(width: 16, height: 16, borderRadius: 100, color: controller.customColor.value),
                    const SizedBox(width: 8),
                    Text(
                      '#${controller.customColor.value.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                      style: kBaseTileSubtitleTextStyle,
                    ),
                  ],
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _themeColorPresets.map((c) {
                          final isSelected = controller.customColor.value.toARGB32() == c.toARGB32();
                          return InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => controller.changeCustomColor(c),
                            child: Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected ? colorScheme.onSurface : colorScheme.outline.withValues(alpha: 0.45),
                                  width: isSelected ? 2.5 : 1,
                                ),
                              ),
                              child: isSelected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                        onPressed: () => _buildColorPickerDialog(context),
                        icon: const Icon(Icons.color_lens_outlined, size: 16),
                        label: Text("more_colors".tr, style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Obx(() {
          final current = controller.wenku8Node.value;
          return ExpansionTile(
            shape: const Border(),
            leading: const Icon(Icons.lan_outlined),
            title: Text("node".tr, style: kBaseTileTitleTextStyle),
            subtitle: Text(current.node, style: kBaseTileSubtitleTextStyle),
            children: [
              RadioGroup<Wenku8Node>(
                groupValue: current,
                onChanged: (v) {
                  if (v != null) controller.changeWenku8Node(v);
                },
                child: Column(
                  children: [
                    RadioListTile<Wenku8Node>(dense: true, value: Wenku8Node.wwwWenku8Net, title: Text(Wenku8Node.wwwWenku8Net.node)),
                    RadioListTile<Wenku8Node>(dense: true, value: Wenku8Node.wwwWenku8Cc, title: Text(Wenku8Node.wwwWenku8Cc.node)),
                  ],
                ),
              ),
            ],
          );
        }),
        Obx(
          () => SwitchTile(
            title: "relative_time".tr,
            subtitle: "relative_time_tip".trParams({
              "relativeTime": Jiffy.parse(DateTime.parse("2026-01-25 16:27:00").toString()).fromNow().toString(),
              "normalTime": "2026-01-25 16:27:00",
            }),
            leading: const Icon(Icons.access_time_outlined),
            onChanged: (v) => controller.changeIsRelativeTime(v),
            value: controller.isRelativeTime.value,
          ),
        ),
        Obx(
          () => SwitchTile(
            title: "auto_check_update".tr,
            leading: const Icon(Icons.update),
            onChanged: (v) => controller.changeIsAutoCheckUpdate(v),
            value: controller.isAutoCheckUpdate.value,
          ),
        ),
      ],
    );
  }

  void _buildColorPickerDialog(BuildContext context) async {
    final initColor = LocalStorageService.instance.getCustomColor();
    final newColor = await showColorPickerDialog(
      context,
      initColor,
      showMaterialName: true,
      showColorName: true,
      showColorCode: true,
      materialNameTextStyle: Theme.of(context).textTheme.bodySmall,
      colorNameTextStyle: Theme.of(context).textTheme.bodySmall,
      colorCodeTextStyle: Theme.of(context).textTheme.bodySmall,
      pickersEnabled: const <ColorPickerType, bool>{
        ColorPickerType.both: false,
        ColorPickerType.primary: true,
        ColorPickerType.accent: false,
        ColorPickerType.bw: false,
        ColorPickerType.custom: false,
        ColorPickerType.wheel: true,
      },
      pickerTypeLabels: <ColorPickerType, String>{ColorPickerType.primary: "theme_color".tr, ColorPickerType.wheel: "custom".tr},
      enableShadesSelection: true,
      actionButtons: ColorPickerActionButtons(dialogOkButtonLabel: "save".tr, dialogCancelButtonLabel: "cancel".tr),
      copyPasteBehavior: ColorPickerCopyPasteBehavior().copyWith(copyFormat: ColorPickerCopyFormat.hexRRGGBB),
    );
    if (newColor == initColor) return;
    controller.changeCustomColor(newColor);
  }
}
