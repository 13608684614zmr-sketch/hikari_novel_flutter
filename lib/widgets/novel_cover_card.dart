import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/constants.dart';
import 'package:hikari_novel_flutter/common/extension.dart';
import 'package:hikari_novel_flutter/models/bookshelf.dart';
import 'package:hikari_novel_flutter/models/novel_cover.dart';
import 'package:hikari_novel_flutter/router/app_sub_router.dart';

class NovelCoverCard extends StatefulWidget {
  final NovelCover novelCover;

  const NovelCoverCard({super.key, required this.novelCover});

  @override
  State<NovelCoverCard> createState() => _NovelCoverCardState();
}

class _NovelCoverCardState extends State<NovelCoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDesktop = context.isDesktop;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: isDesktop ? (_) => setState(() => _hovered = true) : null,
      onExit: isDesktop ? (_) => setState(() => _hovered = false) : null,
      child: Tooltip(
        message: isDesktop ? widget.novelCover.title : "",
        waitDuration: const Duration(milliseconds: 500),
        child: AnimatedScale(
          scale: _hovered ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: InkWell(
            borderRadius: BorderRadius.circular(kCardBorderRadius),
            onTap: () {
              final isInsideSubPane = Navigator.maybeOf(context) == AppSubRouter.subNavigatorKey?.currentState;
              AppSubRouter.toNovelDetail(aid: widget.novelCover.aid, resetStack: !isInsideSubPane);
            },
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(kCardBorderRadius),
                side: _hovered ? BorderSide(color: colorScheme.primary.withValues(alpha: 0.7), width: 1.5) : BorderSide.none,
              ),
              elevation: _hovered ? 4 : 0,
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 9 / 13.5,
                    child: (widget.novelCover.imageUrl == null || widget.novelCover.imageUrl!.trim().isEmpty)
                        ? const Center(child: Icon(Icons.book_outlined))
                        : CachedNetworkImage(
                            imageUrl: widget.novelCover.imageUrl!,
                            httpHeaders: kUserAgent,
                            fit: BoxFit.cover,
                            progressIndicatorBuilder: (context, url, downloadProgress) => Center(child: CircularProgressIndicator(value: downloadProgress.progress)),
                            errorWidget: (context, url, error) => Column(children: [Icon(Icons.error_outline), Text(error.toString())]),
                          ),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.center,
                          end: Alignment.bottomCenter, // 渐变到图片一半
                          colors: [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: 0.88)],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    alignment: Alignment.bottomLeft,
                    width: double.infinity, //充满父组件宽度
                    child: Padding(
                      padding: EdgeInsets.all(isDesktop ? 8 : 6),
                      child: Text(
                        widget.novelCover.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.start,
                        style: TextStyle(fontSize: isDesktop ? 13 : 12, color: Colors.white, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class BookshelfCoverCard extends StatefulWidget {
  final BookshelfNovelInfo bookshelfNovelInfo;
  final Function() onTap;
  final Function() onLongPress;

  const BookshelfCoverCard({super.key, required this.bookshelfNovelInfo, required this.onTap, required this.onLongPress});

  @override
  State<BookshelfCoverCard> createState() => _BookshelfCoverCardState();
}

class _BookshelfCoverCardState extends State<BookshelfCoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDesktop = context.isDesktop;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: isDesktop ? (_) => setState(() => _hovered = true) : null,
      onExit: isDesktop ? (_) => setState(() => _hovered = false) : null,
      child: Tooltip(
        message: isDesktop ? widget.bookshelfNovelInfo.title : "",
        waitDuration: const Duration(milliseconds: 500),
        child: AnimatedScale(
          scale: _hovered ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 120),
          child: GestureDetector(
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            onSecondaryTap: isDesktop ? widget.onLongPress : null,
            child: Stack(
              children: [
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(kCardBorderRadius),
                    side: _hovered ? BorderSide(color: colorScheme.primary.withValues(alpha: 0.7), width: 1.5) : BorderSide.none,
                  ),
                  elevation: _hovered ? 4 : 0,
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 9 / 13.5,
                        child: CachedNetworkImage(
                          imageUrl: widget.bookshelfNovelInfo.img,
                          httpHeaders: kUserAgent,
                          fit: BoxFit.cover,
                          progressIndicatorBuilder: (context, url, downloadProgress) => Center(child: CircularProgressIndicator(value: downloadProgress.progress)),
                          errorWidget: (context, url, error) => Column(children: [Icon(Icons.error_outline), Text(error.toString())]),
                        ),
                      ),
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.center,
                              end: Alignment.bottomCenter, // 渐变到图片一半
                              colors: [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: 0.88)],
                            ),
                          ),
                        ),
                      ),
                      Container(
                        alignment: Alignment.bottomLeft,
                        width: double.infinity, //充满父组件宽度
                        child: Padding(
                          padding: EdgeInsets.all(isDesktop ? 8 : 6),
                          child: Text(
                            widget.bookshelfNovelInfo.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.start,
                            style: TextStyle(fontSize: isDesktop ? 13 : 12, color: Colors.white, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Obx(
                  () => Offstage(
                    offstage: !widget.bookshelfNovelInfo.isSelected.value,
                    child: Container(
                      decoration: ShapeDecoration(
                        shape: RoundedSuperellipseBorder(
                          borderRadius: BorderRadius.circular(kCardBorderRadius),
                          side: BorderSide(color: colorScheme.primary, width: 5),
                        ),
                        color: Colors.grey.withAlpha(128),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
