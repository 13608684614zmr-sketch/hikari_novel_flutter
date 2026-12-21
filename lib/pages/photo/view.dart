import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/pages/photo/controller.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../../widgets/illustration.dart';

class PhotoPage extends StatefulWidget {
  const PhotoPage({super.key});

  @override
  State<PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<PhotoPage> {
  final attempts = <int, int>{};

  Widget _retry(int index) => IllustrationRetry(() => setState(() => attempts[index] = (attempts[index] ?? 0) + 1));

  final controller = Get.put(PhotoController());

  final RxInt currentIndex = 0.obs;

  double? _calcProgress(ImageChunkEvent? progress) {
    final total = progress?.expectedTotalBytes;
    if (progress == null || total == null || total <= 0) return null;
    return (progress.cumulativeBytesLoaded / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final bool isGallery = Get.arguments["gallery_mode"] == true;
    final List<dynamic> galleryList = isGallery ? (Get.arguments["list"] as List<dynamic>) : const [];

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): Get.back,
        if (isGallery)
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
            if (currentIndex.value > 0) {
              controller.pageController.previousPage(duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
            }
          },
        if (isGallery)
          const SingleActivator(LogicalKeyboardKey.arrowRight): () {
            if (currentIndex.value < galleryList.length - 1) {
              controller.pageController.nextPage(duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
            }
          },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            leading: IconButton.filledTonal(
              onPressed: Get.back,
              icon: Icon(Icons.close, size: 26, color: Theme.of(context).colorScheme.primary),
            ),
          ),
          extendBodyBehindAppBar: true,
          backgroundColor: Colors.black,
          body: isGallery
              ? Stack(
                  children: [
                    PhotoViewGallery.builder(
                      scrollPhysics: const BouncingScrollPhysics(),
                      itemCount: galleryList.length,
                      builder: (_, index) {
                        return PhotoViewGalleryPageOptions(
                          imageProvider: IllustrationProvider(galleryList[index], attempts[index] ?? 0),
                          errorBuilder: (_, _, _) => _retry(index),
                        );
                      },
                      loadingBuilder: (context, progress) => Center(child: CircularProgressIndicator(value: _calcProgress(progress))),
                      pageController: controller.pageController,
                      onPageChanged: (index) => currentIndex.value = index,
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          alignment: Alignment.bottomCenter,
                          padding: const EdgeInsets.all(20.0),
                          child: Obx(
                            () => Text(
                              "${currentIndex.value + 1} / ${galleryList.length}",
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                shadows: [Shadow(color: Colors.black.withValues(alpha: 0.6), offset: const Offset(1, 1), blurRadius: 6)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : PhotoView(
                  imageProvider: IllustrationProvider(Get.arguments["url"], attempts[0] ?? 0),
                  errorBuilder: (_, _, _) => _retry(0),
                  loadingBuilder: (context, progress) => Center(child: CircularProgressIndicator(value: _calcProgress(progress))),
                ),
        ),
      ),
    );
  }
}
