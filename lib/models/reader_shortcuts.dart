import 'dart:convert';

import 'package:flutter/services.dart';

enum ReaderShortcutAction {
  scrollDown,
  scrollUp,
  pageDown,
  pageUp,
  spacePageTurn,
  prevChapter,
  nextChapter,
  toggleCatalogue,
  toggleSettings,
  toggleProgressBar,
  toggleFullscreen,
  fontSizeIncrease,
  fontSizeDecrease,
  scrollTop,
  scrollBottom,
}

extension ReaderShortcutActionMeta on ReaderShortcutAction {
  String get label => switch (this) {
    ReaderShortcutAction.scrollDown => '向下滚动 / 下一页',
    ReaderShortcutAction.scrollUp => '向上滚动 / 上一页',
    ReaderShortcutAction.pageDown => '向下翻屏 / 下一页',
    ReaderShortcutAction.pageUp => '向上翻屏 / 上一页',
    ReaderShortcutAction.spacePageTurn => '快捷翻屏（配合 Shift 向上）',
    ReaderShortcutAction.prevChapter => '上一章（横向模式左翻页）',
    ReaderShortcutAction.nextChapter => '下一章（横向模式右翻页）',
    ReaderShortcutAction.toggleCatalogue => '打开 / 关闭目录',
    ReaderShortcutAction.toggleSettings => '打开 / 关闭阅读设置',
    ReaderShortcutAction.toggleProgressBar => '显隐进度条',
    ReaderShortcutAction.toggleFullscreen => '全屏切换',
    ReaderShortcutAction.fontSizeIncrease => '增大字号',
    ReaderShortcutAction.fontSizeDecrease => '减小字号',
    ReaderShortcutAction.scrollTop => '回到本章顶部',
    ReaderShortcutAction.scrollBottom => '跳到本章底部',
  };

  bool get allowRepeat => switch (this) {
    ReaderShortcutAction.scrollDown ||
    ReaderShortcutAction.scrollUp ||
    ReaderShortcutAction.pageDown ||
    ReaderShortcutAction.pageUp ||
    ReaderShortcutAction.spacePageTurn => true,
    _ => false,
  };
}

class ShortcutBinding {
  final int keyId;
  final bool ctrl;
  final bool shift;
  final bool alt;

  const ShortcutBinding({
    required this.keyId,
    this.ctrl = false,
    this.shift = false,
    this.alt = false,
  });

  factory ShortcutBinding.fromKey(
    LogicalKeyboardKey key, {
    bool ctrl = false,
    bool shift = false,
    bool alt = false,
  }) {
    return ShortcutBinding(keyId: key.keyId, ctrl: ctrl, shift: shift, alt: alt);
  }

  LogicalKeyboardKey get logicalKey => LogicalKeyboardKey.findKeyByKeyId(keyId) ?? LogicalKeyboardKey(keyId);

  bool matches(
    LogicalKeyboardKey key, {
    required bool isCtrl,
    required bool isShift,
    required bool isAlt,
    bool ignoreShift = false,
  }) {
    if (ctrl != isCtrl || alt != isAlt) return false;
    if (!ignoreShift && shift != isShift) return false;
    if (key.keyId == keyId) return true;
    // 兼容主键盘 +/- 与小键盘 +/-
    if ((keyId == LogicalKeyboardKey.equal.keyId || keyId == LogicalKeyboardKey.add.keyId) &&
        (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add || key == LogicalKeyboardKey.numpadAdd)) {
      return true;
    }
    if (keyId == LogicalKeyboardKey.minus.keyId &&
        (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract)) {
      return true;
    }
    return false;
  }

  String displayLabel() {
    final parts = <String>[];
    if (ctrl) parts.add('Ctrl');
    if (alt) parts.add('Alt');
    if (shift) parts.add('Shift');
    parts.add(_formatKeyName(logicalKey));
    return parts.join(' + ');
  }

  static bool isModifierKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.control ||
        key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.shift ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.alt ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.meta ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight;
  }

  static String _formatKeyName(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowUp) return '↑';
    if (key == LogicalKeyboardKey.arrowDown) return '↓';
    if (key == LogicalKeyboardKey.arrowLeft) return '←';
    if (key == LogicalKeyboardKey.arrowRight) return '→';
    if (key == LogicalKeyboardKey.space) return 'Space';
    if (key == LogicalKeyboardKey.pageUp) return 'PageUp';
    if (key == LogicalKeyboardKey.pageDown) return 'PageDown';
    if (key == LogicalKeyboardKey.home) return 'Home';
    if (key == LogicalKeyboardKey.end) return 'End';
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) return 'Enter';
    if (key == LogicalKeyboardKey.escape) return 'Esc';
    if (key == LogicalKeyboardKey.tab) return 'Tab';
    if (key == LogicalKeyboardKey.backspace) return 'Backspace';
    if (key == LogicalKeyboardKey.equal || key == LogicalKeyboardKey.add || key == LogicalKeyboardKey.numpadAdd) return '+';
    if (key == LogicalKeyboardKey.minus || key == LogicalKeyboardKey.numpadSubtract) return '-';
    final label = key.keyLabel.trim();
    if (label.isNotEmpty) return label.toUpperCase();
    return key.debugName ?? 'Key(${key.keyId})';
  }

  Map<String, dynamic> toJson() => {
    'keyId': keyId,
    'ctrl': ctrl,
    'shift': shift,
    'alt': alt,
  };

  factory ShortcutBinding.fromJson(Map<String, dynamic> json) {
    return ShortcutBinding(
      keyId: (json['keyId'] as num).toInt(),
      ctrl: json['ctrl'] == true,
      shift: json['shift'] == true,
      alt: json['alt'] == true,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ShortcutBinding &&
        other.keyId == keyId &&
        other.ctrl == ctrl &&
        other.shift == shift &&
        other.alt == alt;
  }

  @override
  int get hashCode => Object.hash(keyId, ctrl, shift, alt);
}

class ReaderShortcutConfig {
  final Map<ReaderShortcutAction, ShortcutBinding> bindings;

  const ReaderShortcutConfig(this.bindings);

  factory ReaderShortcutConfig.defaults() {
    return ReaderShortcutConfig({
      ReaderShortcutAction.scrollDown: ShortcutBinding.fromKey(LogicalKeyboardKey.arrowDown),
      ReaderShortcutAction.scrollUp: ShortcutBinding.fromKey(LogicalKeyboardKey.arrowUp),
      ReaderShortcutAction.pageDown: ShortcutBinding.fromKey(LogicalKeyboardKey.pageDown),
      ReaderShortcutAction.pageUp: ShortcutBinding.fromKey(LogicalKeyboardKey.pageUp),
      ReaderShortcutAction.spacePageTurn: ShortcutBinding.fromKey(LogicalKeyboardKey.space),
      ReaderShortcutAction.prevChapter: ShortcutBinding.fromKey(LogicalKeyboardKey.arrowLeft),
      ReaderShortcutAction.nextChapter: ShortcutBinding.fromKey(LogicalKeyboardKey.arrowRight),
      ReaderShortcutAction.toggleCatalogue: ShortcutBinding.fromKey(LogicalKeyboardKey.keyC),
      ReaderShortcutAction.toggleSettings: ShortcutBinding.fromKey(LogicalKeyboardKey.keyS),
      ReaderShortcutAction.toggleProgressBar: ShortcutBinding.fromKey(LogicalKeyboardKey.keyM),
      ReaderShortcutAction.toggleFullscreen: ShortcutBinding.fromKey(LogicalKeyboardKey.f11),
      ReaderShortcutAction.fontSizeIncrease: ShortcutBinding.fromKey(LogicalKeyboardKey.equal, ctrl: true),
      ReaderShortcutAction.fontSizeDecrease: ShortcutBinding.fromKey(LogicalKeyboardKey.minus, ctrl: true),
      ReaderShortcutAction.scrollTop: ShortcutBinding.fromKey(LogicalKeyboardKey.home),
      ReaderShortcutAction.scrollBottom: ShortcutBinding.fromKey(LogicalKeyboardKey.end),
    });
  }

  ShortcutBinding bindingOf(ReaderShortcutAction action) {
    return bindings[action] ?? ReaderShortcutConfig.defaults().bindings[action]!;
  }

  String labelOf(ReaderShortcutAction action) => bindingOf(action).displayLabel();

  ReaderShortcutAction? findConflict(ReaderShortcutAction target, ShortcutBinding candidate) {
    for (final entry in bindings.entries) {
      if (entry.key != target && entry.value == candidate) {
        return entry.key;
      }
    }
    return null;
  }

  ReaderShortcutConfig withBinding(ReaderShortcutAction action, ShortcutBinding binding) {
    final next = Map<ReaderShortcutAction, ShortcutBinding>.from(bindings);
    final oldTarget = next[action];
    final conflict = findConflict(action, binding);
    if (conflict != null && oldTarget != null) {
      // 冲突时自动交换两个操作的快捷键，避免出现按键失效或冲突
      next[conflict] = oldTarget;
    }
    next[action] = binding;
    return ReaderShortcutConfig(next);
  }

  String toJsonString() {
    final map = <String, dynamic>{};
    for (final entry in bindings.entries) {
      map[entry.key.name] = entry.value.toJson();
    }
    return jsonEncode(map);
  }

  factory ReaderShortcutConfig.fromJsonString(String? raw) {
    final defaults = ReaderShortcutConfig.defaults();
    if (raw == null || raw.trim().isEmpty) return defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return defaults;
      final merged = Map<ReaderShortcutAction, ShortcutBinding>.from(defaults.bindings);
      for (final action in ReaderShortcutAction.values) {
        final item = decoded[action.name];
        if (item is Map<String, dynamic>) {
          merged[action] = ShortcutBinding.fromJson(item);
        } else if (item is Map) {
          merged[action] = ShortcutBinding.fromJson(item.map((k, v) => MapEntry(k.toString(), v)));
        }
      }
      return ReaderShortcutConfig(merged);
    } catch (_) {
      return defaults;
    }
  }
}
