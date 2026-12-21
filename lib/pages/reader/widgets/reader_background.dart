import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controller.dart';

class ReaderBackground extends StatelessWidget {
  final Widget child;

  final ReaderController controller = Get.find();

  ReaderBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mediaSize = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final int decodeWidth = (mediaSize.width * dpr).round().clamp(360, 2160);

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: Obx(() {
            final bgImage = controller.currentBgImagePath.value;
            final fallbackColor = controller.currentBgColor.value ?? Theme.of(context).colorScheme.surface;
            if (bgImage != null && bgImage.isNotEmpty) {
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: fallbackColor,
                  image: DecorationImage(
                    image: ResizeImage(FileImage(File(bgImage)), width: decodeWidth),
                    fit: BoxFit.cover,
                    onError: (_, _) {},
                  ),
                ),
              );
            }
            return ColoredBox(color: fallbackColor);
          }),
        ),
        child,
      ],
    );
  }
}
