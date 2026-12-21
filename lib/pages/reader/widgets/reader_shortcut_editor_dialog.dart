import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/reader_shortcuts.dart';
import 'package:hikari_novel_flutter/pages/reader/reader_settings_controller.dart';

class ReaderShortcutEditorDialog extends StatefulWidget {
  const ReaderShortcutEditorDialog({super.key, this.settingsController});

  final ReaderSettingsController? settingsController;

  @override
  State<ReaderShortcutEditorDialog> createState() => _ReaderShortcutEditorDialogState();
}

class _ReaderShortcutEditorDialogState extends State<ReaderShortcutEditorDialog> {
  final FocusNode _captureFocusNode = FocusNode();
  ReaderShortcutAction? _recordingAction;
  String? _statusMessage;

  ReaderSettingsController get _settings => widget.settingsController ?? ReaderSettingsController.instance;

  @override
  void dispose() {
    _captureFocusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onCaptureKey(FocusNode node, KeyEvent event) {
    if (_recordingAction == null) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.handled;

    final key = event.logicalKey;
    if (ShortcutBinding.isModifierKey(key)) {
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _recordingAction = null;
        _statusMessage = null;
      });
      return KeyEventResult.handled;
    }

    final target = _recordingAction!;
    final binding = ShortcutBinding.fromKey(
      key,
      ctrl: HardwareKeyboard.instance.isControlPressed,
      shift: HardwareKeyboard.instance.isShiftPressed,
      alt: HardwareKeyboard.instance.isAltPressed,
    );
    final conflict = _settings.shortcutConfig.value.findConflict(target, binding);
    _settings.updateShortcut(target, binding);
    setState(() {
      _recordingAction = null;
      _statusMessage = conflict != null
          ? '已绑定「${target.label}」为 ${binding.displayLabel()}（已与「${conflict.label}」互换）'
          : '已将「${target.label}」设为 ${binding.displayLabel()}';
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Focus(
      focusNode: _captureFocusNode,
      autofocus: true,
      onKeyEvent: _onCaptureKey,
      child: AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.keyboard_outlined, size: 22),
            const SizedBox(width: 8),
            Text("shortcut_settings".tr),
          ],
        ),
        content: SizedBox(
          width: 480,
          height: 460,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _recordingAction != null
                    ? "press_new_shortcut".tr
                    : (_statusMessage ?? "点击任意快捷键按钮后直接按下新按键即可修改；Esc 始终用于关闭/返回。"),
                style: TextStyle(
                  fontSize: 12,
                  color: _recordingAction != null ? colorScheme.primary : colorScheme.onSurfaceVariant,
                  fontWeight: _recordingAction != null ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Obx(() {
                  final cfg = _settings.shortcutConfig.value;
                  return ListView.separated(
                    itemCount: ReaderShortcutAction.values.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: colorScheme.outlineVariant.withValues(alpha: 0.35)),
                    itemBuilder: (_, index) {
                      final action = ReaderShortcutAction.values[index];
                      final isRecording = _recordingAction == action;
                      return ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        title: Text(action.label, style: const TextStyle(fontSize: 13)),
                        trailing: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: isRecording ? colorScheme.primaryContainer : null,
                            side: BorderSide(color: isRecording ? colorScheme.primary : colorScheme.outline),
                          ),
                          onPressed: () {
                            setState(() {
                              _recordingAction = isRecording ? null : action;
                              _statusMessage = null;
                            });
                            _captureFocusNode.requestFocus();
                          },
                          child: Text(
                            isRecording ? "按键中..." : cfg.labelOf(action),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isRecording ? colorScheme.onPrimaryContainer : null,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              _settings.resetShortcuts();
              setState(() {
                _recordingAction = null;
                _statusMessage = "已恢复默认快捷键";
              });
            },
            icon: const Icon(Icons.restart_alt, size: 18),
            label: Text("reset_default".tr),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text("confirm".tr),
          ),
        ],
      ),
    );
  }
}
