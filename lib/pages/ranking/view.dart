import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/extension.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';
import 'package:hikari_novel_flutter/pages/ranking/controller.dart';
import 'package:responsive_grid_list/responsive_grid_list.dart';

import '../../widgets/keep_alive_wrapper.dart';
import '../../widgets/novel_cover_card.dart';
import '../../widgets/state_page.dart';

class RankingView extends StatelessWidget {
  RankingView({super.key});

  final controller = Get.put(RankingController());

  void _showAnchoredMenu(BuildContext anchorContext, List<PopupMenuEntry> items) {
    final RenderBox? button = anchorContext.findRenderObject() as RenderBox?;
    final RenderBox? overlay = Navigator.of(anchorContext).overlay?.context.findRenderObject() as RenderBox?;
    if (button == null || overlay == null) {
      showMenu(context: anchorContext, position: RelativeRect.fill, items: items);
      return;
    }
    final Offset topLeft = button.localToGlobal(Offset(0, button.size.height + 4), ancestor: overlay);
    final Offset bottomRight = button.localToGlobal(button.size.bottomRight(const Offset(0, 4)), ancestor: overlay);
    showMenu(
      context: anchorContext,
      constraints: const BoxConstraints(maxHeight: 420),
      position: RelativeRect.fromRect(Rect.fromPoints(topLeft, bottomRight), Offset.zero & overlay.size),
      items: items,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = context.isDesktop;

    return KeepAliveWrapper(
      child: Column(
        children: [
          const SizedBox(height: 6),
          Row(
            children: [
              const SizedBox(width: 14),
              Builder(
                builder: (chipCtx) => ActionChip(
                  label: Row(children: [Obx(() => Text(controller.ranking.value)), const Icon(Icons.arrow_drop_down_outlined)]),
                  onPressed: () => _showAnchoredMenu(chipCtx, _getRankingList()),
                  padding: EdgeInsets.zero,
                ),
              ),
              if (isDesktop) ...[
                const Spacer(),
                IconButton(
                  tooltip: "refresh".tr,
                  onPressed: () => controller.getPage(false),
                  icon: const Icon(Icons.refresh, size: 20),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Stack(
              children: [
                Obx(
                  () => Offstage(
                    offstage: controller.pageState.value != PageState.success,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(isDesktop ? 14 : 8, 0, isDesktop ? 14 : 8, 0),
                      child: EasyRefresh(
                        controller: controller.easyRefreshController,
                        onRefresh: () => controller.getPage(false),
                        onLoad: () => controller.getPage(true),
                        child: ResponsiveGridList(
                          minItemWidth: isDesktop ? 140 : 100,
                          horizontalGridSpacing: isDesktop ? 10 : 4,
                          verticalGridSpacing: isDesktop ? 10 : 4,
                          children: controller.data.map((item) {
                            return NovelCoverCard(novelCover: item);
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
                Obx(() => Offstage(offstage: controller.pageState.value != PageState.pleaseSelect, child: PleaseSelectPage())),
                Obx(() => Offstage(offstage: controller.pageState.value != PageState.loading, child: LoadingPage())),
                Obx(
                  () => Offstage(
                    offstage: controller.pageState.value != PageState.error,
                    child: ErrorMessage(msg: controller.errorMsg.value, action: () => controller.getPage(false)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<PopupMenuItem> _getRankingList() {
    final items = <(String, String)>[
      ("last_update".tr, "lastupdate"),
      ("post_date".tr, "postdate"),
      ("all_visit".tr, "allvisit"),
      ("all_vote".tr, "allvote"),
      ("good_num".tr, "goodnum"),
      ("day_visit".tr, "dayvisit"),
      ("day_vote".tr, "dayvote"),
      ("month_visit".tr, "monthvisit"),
      ("month_vote".tr, "monthvote"),
      ("week_visit".tr, "weekvisit"),
      ("week_vote".tr, "weekvote"),
      ("size".tr, "size"),
    ];
    return items
        .map(
          (item) => PopupMenuItem(
            child: Text(item.$1),
            onTap: () => controller.selectRanking(item.$1, item.$2),
          ),
        )
        .toList();
  }
}
