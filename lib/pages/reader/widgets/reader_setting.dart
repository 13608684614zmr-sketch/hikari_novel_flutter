import 'dart:io';

import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/constants.dart';
import 'package:hikari_novel_flutter/common/extension.dart';
import 'package:hikari_novel_flutter/service/tts_service.dart';
import 'package:hikari_novel_flutter/widgets/custom_tile.dart';
import 'package:hikari_novel_flutter/widgets/state_page.dart';

import '../../../models/dual_page_mode.dart';
import '../../../models/reader_direction.dart';
import '../controller.dart';

class ReaderSettingPage extends StatefulWidget {
  const ReaderSettingPage({super.key});

  @override
  State<ReaderSettingPage> createState() => _ReaderSettingPageState();
}

class _ReaderSettingPageState extends State<ReaderSettingPage> {
  final ReaderController controller = Get.find();
  final TextEditingController _fontSearchController = TextEditingController();
  String _fontQuery = '';

  static const List<Color> _textColorPresets = <Color>[
    Color(0xFF1A1A1A),
    Color(0xFF333333),
    Color(0xFF4A3728),
    Color(0xFF1E3A2F),
    Color(0xFF1E2D40),
    Color(0xFFFFFFFF),
    Color(0xFFE6E6E6),
    Color(0xFFD8CCB8),
    Color(0xFFC7DEC8),
    Color(0xFFB8C0CC),
  ];

  static const List<Color> _bgColorPresets = <Color>[
    Color(0xFFFFFFFF),
    Color(0xFFFBF7EE),
    Color(0xFFF3E8D2),
    Color(0xFFCCE8CF),
    Color(0xFFE9F0F2),
    Color(0xFFEAECEF),
    Color(0xFF23262B),
    Color(0xFF181A1F),
    Color(0xFF0D0E10),
    Color(0xFF151B26),
  ];

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows) {
      controller.loadInstalledSystemFonts();
    }
  }

  @override
  void dispose() {
    _fontSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: TabBar(
          tabs: [
            Tab(icon: const Icon(Icons.settings_outlined), text: "basic".tr),
            Tab(icon: const Icon(Icons.palette_outlined), text: "theme".tr),
            Tab(icon: const Icon(Icons.record_voice_over_outlined), text: "listen_to_books".tr),
            Tab(icon: const Icon(Icons.padding), text: "margin".tr),
          ],
        ),
        body: TabBarView(children: [_buildBasic(context), _buildTheme(context), _buildListen(context), _buildPadding()]),
      ),
    );
  }

  Widget _buildBasic(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        SliderTile(
          title: "font_size".tr,
          leading: const Icon(Icons.format_size),
          min: 7,
          max: 48,
          divisions: 41,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.fontSize,
          onChangeEnd: (value) => controller.changeFontSize(value),
        ),
        SliderTile(
          title: "line_spacing".tr,
          leading: const Icon(Icons.format_line_spacing_outlined),
          min: 0.1,
          max: 3,
          divisions: 29,
          decimalPlaces: 1,
          initValue: controller.readerSettingsState.value.lineSpacing,
          onChangeEnd: (value) => controller.changeLineSpacing(value),
        ),
        SliderTile(
          title: "para_indent".tr,
          leading: const Icon(Icons.format_indent_increase),
          min: 0,
          max: 10,
          divisions: 10,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.readerParaIndent,
          onChangeEnd: (value) => controller.changeReaderParaIndent(value.toInt()),
        ),
        SliderTile(
          title: "para_spacing".tr,
          leading: const Icon(Icons.expand),
          min: 0,
          max: 50,
          divisions: 50,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.readerParaSpacing,
          onChangeEnd: (value) => controller.changeReaderParaSpacing(value.toInt()),
        ),
        Obx(() {
          final currentDir = controller.readerSettingsState.value.direction;
          final sub = switch (currentDir) {
            ReaderDirection.leftToRight => "left_to_right".tr,
            ReaderDirection.rightToLeft => "right_to_left".tr,
            ReaderDirection.upToDown => "scroll".tr,
          };
          return ExpansionTile(
            shape: const Border(),
            leading: const Icon(Icons.chrome_reader_mode_outlined),
            title: Text("reading_direction".tr, style: kBaseTileTitleTextStyle),
            subtitle: Text(sub, style: kBaseTileSubtitleTextStyle),
            children: [
              RadioGroup<ReaderDirection>(
                groupValue: currentDir,
                onChanged: (v) {
                  if (v != null) controller.changeReaderDirection(v);
                },
                child: Column(
                  children: [
                    RadioListTile<ReaderDirection>(dense: true, value: ReaderDirection.upToDown, title: Text("scroll".tr)),
                    RadioListTile<ReaderDirection>(dense: true, value: ReaderDirection.leftToRight, title: Text("left_to_right".tr)),
                    RadioListTile<ReaderDirection>(dense: true, value: ReaderDirection.rightToLeft, title: Text("right_to_left".tr)),
                  ],
                ),
              ),
            ],
          );
        }),
        Obx(
          () => Offstage(
            offstage: controller.readerSettingsState.value.direction == ReaderDirection.upToDown,
            child: SwitchTile(
              title: "page_turning_animation".tr,
              leading: const Icon(Icons.animation),
              onChanged: (enabled) => controller.changeReaderPageTurningAnimation(enabled),
              value: controller.readerSettingsState.value.pageTurningAnimation,
            ),
          ),
        ),
        Obx(
          () => Offstage(
            offstage: !kIsDesktopPlatform || controller.readerSettingsState.value.direction != ReaderDirection.upToDown,
            child: SliderTile(
              title: "${"reader_max_width".tr} (≥1380=${"reader_max_width_full".tr})",
              leading: const Icon(Icons.view_column_outlined),
              min: 560,
              max: 1400,
              divisions: 42,
              decimalPlaces: 0,
              initValue: controller.readerSettingsState.value.maxContentWidth.clamp(560.0, 1400.0),
              onChangeEnd: (value) => controller.changeReaderMaxContentWidth(value),
            ),
          ),
        ),
        Obx(
          () => Offstage(
            offstage: !Platform.isAndroid || controller.readerSettingsState.value.direction == ReaderDirection.upToDown,
            child: SwitchTile(
              title: "volume_key_page_turning".tr,
              leading: const Icon(Icons.volume_up_outlined),
              onChanged: _changeVolumeKeyPageTurning,
              value: controller.readerSettingsState.value.volumeKeyPageTurning,
            ),
          ),
        ),
        Offstage(
          offstage: kIsDesktopPlatform,
          child: Obx(
            () => SwitchTile(
              title: "screen_stays_on".tr,
              leading: const Icon(Icons.lightbulb_outlined),
              onChanged: (enabled) => controller.changeReaderWakeLock(enabled),
              value: controller.readerSettingsState.value.wakeLock,
            ),
          ),
        ),
        Offstage(
          offstage: !(Platform.isAndroid || Platform.isIOS),
          child: Obx(
            () => SwitchTile(
              title: "immersive_mode".tr,
              leading: const Icon(Icons.width_full_outlined),
              onChanged: (enabled) => controller.changeImmersionMode(enabled),
              value: controller.readerSettingsState.value.immersionMode,
            ),
          ),
        ),
        Obx(
          () => SwitchTile(
            title: "show_status_bar".tr,
            leading: const Icon(Icons.call_to_action_outlined),
            onChanged: (enabled) => controller.changeShowStatusBar(enabled),
            value: controller.readerSettingsState.value.showStatusBar,
          ),
        ),
        Obx(() {
          final isScroll = controller.readerSettingsState.value.direction == ReaderDirection.upToDown;
          final currentDual = controller.readerSettingsState.value.dualPageMode;
          return Offstage(
            offstage: isScroll,
            child: ExpansionTile(
              shape: const Border(),
              leading: const Icon(Icons.looks_two_outlined),
              title: Text("dual_page".tr, style: kBaseTileTitleTextStyle),
              subtitle: Text(currentDual.name.tr, style: kBaseTileSubtitleTextStyle),
              children: [
                RadioGroup<DualPageMode>(
                  groupValue: currentDual,
                  onChanged: (v) {
                    if (v != null) controller.changeDualPageMode(v);
                  },
                  child: Column(
                    children: [
                      RadioListTile<DualPageMode>(dense: true, value: DualPageMode.auto, title: Text("auto".tr)),
                      RadioListTile<DualPageMode>(dense: true, value: DualPageMode.enabled, title: Text("enable".tr)),
                      RadioListTile<DualPageMode>(dense: true, value: DualPageMode.disabled, title: Text("disable".tr)),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
        Obx(() {
          final dualPageMode = switch (controller.readerSettingsState.value.dualPageMode) {
            DualPageMode.auto => Get.context?.shouldAutoUseDualPage() ?? false,
            DualPageMode.enabled => true,
            DualPageMode.disabled => false,
          };
          return Offstage(
            offstage: !dualPageMode || controller.readerSettingsState.value.direction == ReaderDirection.upToDown,
            child: SliderTile(
              title: "dual_page_spacing".tr,
              leading: const Icon(Icons.space_bar_outlined),
              min: 0,
              max: 60,
              divisions: 120,
              decimalPlaces: 1,
              initValue: controller.readerSettingsState.value.dualPageSpacing,
              onChangeEnd: (value) => controller.changeDualPageSpacing(value),
            ),
          );
        }),
      ],
    );
  }

  void _changeVolumeKeyPageTurning(bool enabled) {
    if (enabled && !Platform.isAndroid) {
      Get.dialog(
        AlertDialog(
          icon: const Icon(Icons.warning_amber_outlined),
          title: Text("warning".tr),
          content: Text("volume_key_page_turning_android_only".tr),
          actions: [TextButton(onPressed: Get.back, child: Text("confirm".tr))],
        ),
      );
      return;
    }

    controller.changeReaderVolumeKeyPageTurning(enabled);
  }

  Widget _buildTheme(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // 1. 字体与文字颜色（合并为原地内联展开）
        Obx(() {
          final currentFamily = controller.readerSettingsState.value.textFamily;
          final currentColor = controller.currentTextColor.value;
          final subtitleText = (currentFamily != null && currentFamily.isNotEmpty) ? currentFamily : "system_font".tr;

          return ExpansionTile(
            initiallyExpanded: true,
            shape: const Border(),
            leading: const Icon(Icons.text_fields),
            title: Text("font_and_color".tr, style: kBaseTileTitleTextStyle),
            subtitle: Row(
              children: [
                Flexible(child: Text(subtitleText, style: kBaseTileSubtitleTextStyle, overflow: TextOverflow.ellipsis)),
                if (currentColor != null) ...[
                  const SizedBox(width: 8),
                  _ColorDotPreview(color: currentColor, size: 14),
                ],
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 已安装字体区
                    Row(
                      children: [
                        Text("installed_fonts".tr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        const Spacer(),
                        if (Platform.isWindows)
                          IconButton(
                            tooltip: "refresh".tr,
                            visualDensity: VisualDensity.compact,
                            iconSize: 18,
                            onPressed: () => controller.loadInstalledSystemFonts(force: true),
                            icon: const Icon(Icons.refresh),
                          ),
                      ],
                    ),
                    if (Platform.isWindows) ...[
                      const SizedBox(height: 6),
                      TextField(
                        controller: _fontSearchController,
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: "search_font_hint".tr,
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: _fontQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _fontSearchController.clear();
                                    setState(() => _fontQuery = '');
                                  },
                                )
                              : null,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        onChanged: (v) => setState(() => _fontQuery = v.trim().toLowerCase()),
                      ),
                      const SizedBox(height: 8),
                      _buildInstalledFontList(context, currentFamily),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () async {
                            final result = await controller.pickTextStyleFile();
                            if (!context.mounted) return;
                            switch (result) {
                              case null:
                                return;
                              case true:
                                showSnackBar(message: "set_font_successfully".tr, context: context);
                                controller.checkFontFile(false);
                              case false:
                                showSnackBar(message: "set_font_failed".tr, context: context);
                            }
                          },
                          icon: const Icon(Icons.upload_file, size: 16),
                          label: Text("import_font_file".tr, style: const TextStyle(fontSize: 12)),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () async {
                            await controller.selectSystemFont(null);
                            if (context.mounted) {
                              showSnackBar(message: "set_system_font_successfully".tr, context: context);
                            }
                          },
                          icon: const Icon(Icons.restart_alt, size: 16),
                          label: Text("system_font".tr, style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.45)),
                    const SizedBox(height: 12),
                    // 文字颜色调色板
                    Text("font_color".tr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    _buildColorPaletteSwatches(
                      context,
                      presets: _textColorPresets,
                      selectedColor: currentColor,
                      onSelect: (color) {
                        if (isDark) {
                          controller.changeReaderNightTextColor(color);
                        } else {
                          controller.changeReaderDayTextColor(color);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => _buildColorPickerDialog(context, true),
                          icon: const Icon(Icons.color_lens_outlined, size: 16),
                          label: Text("more_colors".tr, style: const TextStyle(fontSize: 12)),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () {
                            if (isDark) {
                              controller.changeReaderNightTextColor(null);
                            } else {
                              controller.changeReaderDayTextColor(null);
                            }
                            showSnackBar(message: "reset_font_color_successfully".tr, context: context);
                          },
                          icon: const Icon(Icons.restart_alt, size: 16),
                          label: Text("reset_font_color".tr, style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
        Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.35)),
        // 2. 背景颜色与背景图片（合并为原地内联展开）
        Obx(() {
          final currentBgColor = controller.currentBgColor.value;
          final currentBgImg = controller.currentBgImagePath.value;
          final hasBgImg = currentBgImg != null && currentBgImg.isNotEmpty;

          return ExpansionTile(
            initiallyExpanded: true,
            shape: const Border(),
            leading: const Icon(Icons.wallpaper_outlined),
            title: Text("background_and_image".tr, style: kBaseTileTitleTextStyle),
            subtitle: Row(
              children: [
                if (currentBgColor != null) ...[
                  _ColorDotPreview(color: currentBgColor, size: 14),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    hasBgImg ? "${"background_image".tr} · 已设置" : (currentBgColor != null ? "自定义背景色" : "跟随主题背景"),
                    style: kBaseTileSubtitleTextStyle,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("background_color".tr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    _buildColorPaletteSwatches(
                      context,
                      presets: _bgColorPresets,
                      selectedColor: currentBgColor,
                      onSelect: (color) {
                        if (isDark) {
                          controller.changeReaderNightBgColor(color);
                        } else {
                          controller.changeReaderDayBgColor(color);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () => _buildColorPickerDialog(context, false),
                          icon: const Icon(Icons.color_lens_outlined, size: 16),
                          label: Text("more_colors".tr, style: const TextStyle(fontSize: 12)),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () {
                            if (isDark) {
                              controller.changeReaderNightBgColor(null);
                            } else {
                              controller.changeReaderDayBgColor(null);
                            }
                            showSnackBar(message: "reset_background_color_successfully".tr, context: context);
                          },
                          icon: const Icon(Icons.restart_alt, size: 16),
                          label: Text("reset_background_color".tr, style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.45)),
                    const SizedBox(height: 12),
                    Text("background_image".tr, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    if (hasBgImg && File(currentBgImg).existsSync()) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: double.infinity,
                          height: 86,
                          child: Image.file(
                            File(currentBgImg),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: () async {
                            final result = await controller.pickBgImageFile(isDark);
                            if (!context.mounted) return;
                            switch (result) {
                              case null:
                                return;
                              case true:
                                showSnackBar(message: "set_background_successfully".tr, context: context);
                              case false:
                                showSnackBar(message: "set_background_failed".tr, context: context);
                            }
                          },
                          icon: const Icon(Icons.image_outlined, size: 16),
                          label: Text("change_background_image".tr, style: const TextStyle(fontSize: 12)),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: hasBgImg
                              ? () async {
                                  await controller.clearReaderBgImage(isDark);
                                  if (context.mounted) {
                                    showSnackBar(message: "reset_background_image_successfully".tr, context: context);
                                  }
                                }
                              : null,
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: Text("reset_background_image".tr, style: const TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildInstalledFontList(BuildContext context, String? currentFamily) {
    final colorScheme = Theme.of(context).colorScheme;
    return Obx(() {
      if (controller.isLoadingSystemFonts.value && controller.installedSystemFonts.isEmpty) {
        return const SizedBox(height: 80, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
      }
      final allFonts = controller.installedSystemFonts;
      final filtered = _fontQuery.isEmpty
          ? allFonts
          : allFonts.where((f) {
              final family = (f['family'] ?? '').toLowerCase();
              final display = (f['displayName'] ?? '').toLowerCase();
              return family.contains(_fontQuery) || display.contains(_fontQuery);
            }).toList();

      return Container(
        height: 190,
        decoration: BoxDecoration(
          border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(8),
          color: colorScheme.surfaceContainerLowest,
        ),
        child: filtered.isEmpty
            ? Center(child: Text("empty_content".tr, style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant)))
            : ListView.builder(
                itemCount: filtered.length + (_fontQuery.isEmpty ? 1 : 0),
                itemBuilder: (ctx, index) {
                  if (_fontQuery.isEmpty && index == 0) {
                    final selected = currentFamily == null || currentFamily.isEmpty;
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      selected: selected,
                      selectedTileColor: colorScheme.primaryContainer.withValues(alpha: 0.45),
                      title: Text("system_font".tr, style: const TextStyle(fontSize: 13)),
                      trailing: selected ? Icon(Icons.check, size: 16, color: colorScheme.primary) : null,
                      onTap: () => controller.selectSystemFont(null),
                    );
                  }
                  final item = filtered[_fontQuery.isEmpty ? index - 1 : index];
                  final family = item['family'] ?? '';
                  final displayName = item['displayName'] ?? family;
                  final selected = currentFamily == family;
                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    selected: selected,
                    selectedTileColor: colorScheme.primaryContainer.withValues(alpha: 0.45),
                    title: Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: family, fontSize: 13),
                    ),
                    trailing: selected ? Icon(Icons.check, size: 16, color: colorScheme.primary) : null,
                    onTap: () => controller.selectSystemFont(family),
                  );
                },
              ),
      );
    });
  }

  Widget _buildColorPaletteSwatches(
    BuildContext context, {
    required List<Color> presets,
    required Color? selectedColor,
    required ValueChanged<Color> onSelect,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: presets.map((c) {
        final bool isSelected = selectedColor?.toARGB32() == c.toARGB32();
        final bool isLightColor = c.computeLuminance() > 0.55;
        return Tooltip(
          message: '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onSelect(c),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? colorScheme.primary : colorScheme.outline.withValues(alpha: 0.55),
                  width: isSelected ? 2.5 : 1,
                ),
              ),
              child: isSelected ? Icon(Icons.check, size: 16, color: isLightColor ? Colors.black87 : Colors.white) : null,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildListen(BuildContext context) {
    final tts = TtsService.instance;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Obx(
          () => SwitchTile(
            title: "enabled_listening".tr,
            leading: const Icon(Icons.record_voice_over_outlined),
            onChanged: (v) => tts.setEnabled(v),
            value: tts.enabled.value,
          ),
        ),
        Offstage(
          offstage: !Platform.isAndroid,
          child: NormalTile(
            title: "open_tts_system_setting".tr,
            leading: const Icon(Icons.settings_applications_outlined),
            trailing: const Icon(Icons.open_in_new),
            onTap: tts.openAndroidTtsSettings,
          ),
        ),
        Obx(
          () => Offstage(
            offstage: !tts.enabled.value,
            child: Column(
              children: [
                Offstage(
                  offstage: !Platform.isAndroid,
                  child: Obx(
                    () => ExpansionTile(
                      shape: const Border(),
                      leading: const Icon(Icons.settings_outlined),
                      title: Text("tts_engine".tr, style: kBaseTileTitleTextStyle),
                      subtitle: Text(
                        tts.engine.value == null
                            ? (Platform.isAndroid ? "auto".tr : "unsupportable_os_tip".tr)
                            : tts.displayEngineName(tts.engine.value!),
                        style: kBaseTileSubtitleTextStyle,
                      ),
                      onExpansionChanged: (expanded) {
                        if (expanded) tts.refreshEngines();
                      },
                      children: [
                        ListTile(
                          dense: true,
                          title: Text("auto".tr),
                          trailing: tts.engine.value == null ? const Icon(Icons.check, size: 18) : null,
                          onTap: () => tts.applyEngine(null),
                        ),
                        ...tts.engines.map(
                          (e) => ListTile(
                            dense: true,
                            title: Text(tts.displayEngineName(e)),
                            trailing: tts.engine.value == e ? const Icon(Icons.check, size: 18) : null,
                            onTap: () async {
                              await tts.applyEngine(e);
                              await tts.refreshVoices();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Obx(
                  () => ExpansionTile(
                    shape: const Border(),
                    leading: const Icon(Icons.surround_sound_outlined),
                    title: Text("timbre".tr, style: kBaseTileTitleTextStyle),
                    subtitle: Text(
                      tts.voice.value == null ? "auto".tr : "${tts.voice.value!["name"]}(${tts.voice.value!["locale"]})",
                      style: kBaseTileSubtitleTextStyle,
                    ),
                    onExpansionChanged: (expanded) {
                      if (expanded) tts.refreshVoices();
                    },
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 200),
                        child: ListView(
                          shrinkWrap: true,
                          children: [
                            ListTile(
                              dense: true,
                              title: Text("auto".tr),
                              trailing: tts.voice.value == null ? const Icon(Icons.check, size: 18) : null,
                              onTap: () => tts.applyVoice(null),
                            ),
                            ...tts.voices.map((v) {
                              final selected = tts.voice.value?["name"] == v["name"] && tts.voice.value?["locale"] == v["locale"];
                              return ListTile(
                                dense: true,
                                title: Text("${v["name"]}(${v["locale"]})"),
                                trailing: selected ? const Icon(Icons.check, size: 18) : null,
                                onTap: () => tts.applyVoice(v),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                SliderTile(
                  title: "speech_rate".tr,
                  leading: const Icon(Icons.speed),
                  min: 0.1,
                  max: 1.0,
                  divisions: 18,
                  decimalPlaces: 1,
                  initValue: tts.rate.value,
                  onChangeEnd: (v) => tts.setRate(v),
                ),
                SliderTile(
                  title: "tone".tr,
                  leading: const Icon(Icons.graphic_eq),
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  decimalPlaces: 1,
                  initValue: tts.pitch.value,
                  onChangeEnd: (v) => tts.setPitch(v),
                ),
                SliderTile(
                  title: "volume".tr,
                  leading: const Icon(Icons.volume_up_outlined),
                  min: 0,
                  max: 1,
                  divisions: 20,
                  decimalPlaces: 2,
                  initValue: tts.volume.value,
                  onChangeEnd: (v) => tts.setVolume(v),
                ),
                const Divider(height: 1),
                NormalTile(title: "refresh_setting".tr, subtitle: "refresh_tts_setting_tip".tr, leading: const Icon(Icons.refresh)),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => tts.refreshSettings(restartIfPlaying: true),
                      icon: const Icon(Icons.refresh),
                      label: Text("refresh_setting".tr),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPadding() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        SliderTile(
          title: "left_margin".tr,
          leading: const Icon(Icons.border_left),
          min: 0,
          max: 100,
          divisions: 100,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.leftMargin,
          onChangeEnd: (value) => controller.changeLeftMargin(value),
        ),
        SliderTile(
          title: "top_margin".tr,
          leading: const Icon(Icons.border_top),
          min: 0,
          max: 100,
          divisions: 100,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.topMargin,
          onChangeEnd: (value) => controller.changeTopMargin(value),
        ),
        SliderTile(
          title: "right_margin".tr,
          leading: const Icon(Icons.border_right),
          min: 0,
          max: 100,
          divisions: 100,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.rightMargin,
          onChangeEnd: (value) => controller.changeRightMargin(value),
        ),
        SliderTile(
          title: "bottom_margin".tr,
          leading: const Icon(Icons.border_bottom),
          min: 0,
          max: 100,
          divisions: 100,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.bottomMargin,
          onChangeEnd: (value) => controller.changeBottomMargin(value),
        ),
        SliderTile(
          title: "bottomStatusBarHorizontalSpacing".tr,
          leading: const Icon(Icons.swap_horiz),
          min: 0,
          max: 100,
          divisions: 100,
          decimalPlaces: 0,
          initValue: controller.readerSettingsState.value.readerBottomStatusBarHorizontalSpacing,
          onChangeEnd: (value) => controller.changeReaderBottomStatusBarHorizontalSpacing(value.toInt()),
        ),
      ],
    );
  }

  /// [isChangeText] `true` 表示修改字体颜色，`false` 表示修改背景颜色
  void _buildColorPickerDialog(BuildContext context, bool isChangeText) async {
    final initColor = isChangeText
        ? controller.currentTextColor.value ?? Theme.of(context).colorScheme.onSurface
        : controller.currentBgColor.value ?? Theme.of(context).colorScheme.surface;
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
        ColorPickerType.bw: true,
        ColorPickerType.custom: false,
        ColorPickerType.wheel: true,
      },
      enableShadesSelection: true,
      actionButtons: ColorPickerActionButtons(dialogOkButtonLabel: "save".tr, dialogCancelButtonLabel: "cancel".tr),
      copyPasteBehavior: ColorPickerCopyPasteBehavior().copyWith(copyFormat: ColorPickerCopyFormat.hexRRGGBB),
    );
    if (!context.mounted || newColor == initColor) return;
    if (Theme.of(context).brightness == Brightness.dark) {
      isChangeText ? controller.changeReaderNightTextColor(newColor) : controller.changeReaderNightBgColor(newColor);
    } else {
      isChangeText ? controller.changeReaderDayTextColor(newColor) : controller.changeReaderDayBgColor(newColor);
    }

    showSnackBar(message: "color_set_successfully".tr, context: context);
  }
}

class _ColorDotPreview extends StatelessWidget {
  const _ColorDotPreview({required this.color, this.size = 16});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.6)),
      ),
    );
  }
}
