import 'package:flutter/material.dart';
import 'package:hikari_novel_flutter/common/constants.dart';
import 'package:hikari_novel_flutter/common/extension.dart';

class NormalTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget leading;
  final Widget? trailing;
  final void Function()? onTap;

  const NormalTile({required this.title, this.subtitle, required this.leading, this.trailing, this.onTap, super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      title: Text(title, style: kBaseTileTitleTextStyle),
      subtitle: subtitle == null ? null : Text(subtitle!, style: kBaseTileSubtitleTextStyle),
      leading: leading,
      trailing: Padding(
        padding: EdgeInsets.only(right: 4),
        child: Transform.scale(scale: 0.9, alignment: .centerRight, child: trailing),
      ),
    );
  }
}

class SwitchTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget leading;
  final void Function()? onTap;
  final void Function(bool value) onChanged;
  final bool value;

  const SwitchTile({super.key, required this.title, this.subtitle, required this.leading, this.onTap, required this.onChanged, required this.value});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      title: Text(title, style: kBaseTileTitleTextStyle),
      subtitle: subtitle == null ? null : Text(subtitle!, style: kBaseTileSubtitleTextStyle),
      leading: leading,
      trailing: Transform.scale(
        scale: 0.9,
        alignment: .centerRight,
        child: Switch(value: value, onChanged: onChanged),
      ),
    );
  }
}

class SliderTile extends StatefulWidget {
  final String title;
  final Widget leading;
  final num min;
  final num max;
  final int divisions;
  final int decimalPlaces;
  final num initValue;
  final void Function(double value)? onChangeEnd;

  const SliderTile({
    super.key,
    required this.title,
    required this.leading,
    required this.min,
    required this.max,
    required this.divisions,
    this.decimalPlaces = 2,
    required this.initValue,
    this.onChangeEnd,
  });

  @override
  State<StatefulWidget> createState() => _SliderTileState();
}

class _SliderTileState extends State<SliderTile> {
  late num interValue;

  @override
  void initState() {
    super.initState();
    interValue = widget.initValue.clamp(widget.min, widget.max);
  }

  @override
  void didUpdateWidget(covariant SliderTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initValue != widget.initValue) {
      interValue = widget.initValue.clamp(widget.min, widget.max);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: widget.leading,
      title: Row(
        children: [
          Expanded(child: Text(widget.title, style: kBaseTileTitleTextStyle, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Text(interValue.toStringAsFixed(widget.decimalPlaces), style: kBaseTileSubtitleTextStyle),
        ],
      ),
      subtitle: Slider(
        min: widget.min.toDouble(),
        max: widget.max.toDouble(),
        divisions: widget.divisions,
        value: interValue.toDouble().clamp(widget.min.toDouble(), widget.max.toDouble()),
        onChanged: (v) => setState(() => interValue = v),
        onChangeEnd: (v) => widget.onChangeEnd?.call(v),
      ),
    );
  }
}

Future<T?> showRadioListSheet<T>(
  BuildContext context, {
  required T value,
  required List<(T, String)> values,
  required String title,
  Widget Function(BuildContext, int)? subtitleBuilder,
  bool toggleable = false,
}) {
  if (kIsDesktopPlatform) {
    return showDialog<T>(
      context: context,
      builder: (dialogContext) {
        final titleMedium = TextTheme.of(dialogContext).titleMedium!;
        return AlertDialog(
          title: Text(title),
          contentPadding: const EdgeInsets.only(top: 12, bottom: 12),
          content: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 320, maxWidth: 420, maxHeight: 480),
            child: SingleChildScrollView(
              child: RadioGroup<T>(
                onChanged: (v) => Navigator.of(dialogContext).pop(v ?? value),
                groupValue: value,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(values.length, (index) {
                    final item = values[index];
                    return RadioListTile<T>(
                      toggleable: toggleable,
                      value: item.$1,
                      title: Text(item.$2, style: titleMedium),
                      subtitle: subtitleBuilder?.call(dialogContext, index),
                    );
                  }),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text("关闭"),
            ),
          ],
        );
      },
    );
  }

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    enableDrag: true,
    builder: (_) {
      final titleMedium = TextTheme.of(context).titleMedium!;
      return SafeArea(
        child: _defaultBottomSheetColumn([
          _defaultBottomSheetTitlePadding(context, title),
          RadioGroup<T>(
            onChanged: (v) => Navigator.of(context).pop(v ?? value),
            groupValue: value,
            child: Column(
              mainAxisSize: .min,
              children: List.generate(values.length, (index) {
                final item = values[index];
                return RadioListTile<T>(
                  toggleable: toggleable,
                  value: item.$1,
                  title: Text(item.$2, style: titleMedium),
                  subtitle: subtitleBuilder?.call(context, index),
                );
              }),
            ),
          ),
        ]),
      );
    },
  );
}

Future<T?> showNormalListSheet<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> values,
  Widget Function(BuildContext, int)? subtitleBuilder,
}) {
  if (kIsDesktopPlatform) {
    return showDialog<T>(
      context: context,
      builder: (dialogContext) {
        final titleMedium = TextTheme.of(dialogContext).titleMedium!;
        return AlertDialog(
          title: Text(title),
          contentPadding: const EdgeInsets.only(top: 12, bottom: 12),
          content: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 320, maxWidth: 420, maxHeight: 480),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(values.length, (index) {
                  final item = values[index];
                  return ListTile(
                    title: Text(item.$2, style: titleMedium),
                    subtitle: subtitleBuilder?.call(dialogContext, index),
                    onTap: () => Navigator.of(dialogContext).pop(item.$1),
                  );
                }),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text("关闭"),
            ),
          ],
        );
      },
    );
  }

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    enableDrag: true,
    builder: (_) {
      final titleMedium = TextTheme.of(context).titleMedium!;
      return SafeArea(
        child: _defaultBottomSheetColumn([
          _defaultBottomSheetTitlePadding(context, title),
          Column(
            mainAxisSize: .min,
            children: List.generate(values.length, (index) {
              final item = values[index];
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: ListTile(
                  title: Text(item.$2, style: titleMedium),
                  subtitle: subtitleBuilder?.call(context, index),
                  onTap: () => Navigator.of(context).pop(item.$1),
                ),
              );
            }),
          ),
        ]),
      );
    },
  );
}

Widget _defaultBottomSheetTitlePadding(BuildContext context, String title) {
  final titleLarge = TextTheme.of(context).titleLarge!;
  return Padding(
    padding: const EdgeInsets.fromLTRB(20, 10, 0, 20),
    child: Text(title, style: titleLarge.copyWith(fontWeight: FontWeight.bold)),
  );
}

Widget _defaultBottomSheetColumn(List<Widget> children) =>
    Column(mainAxisSize: .min, crossAxisAlignment: .start, children: [...children, SizedBox(height: 10)]);
