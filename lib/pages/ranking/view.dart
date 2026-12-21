import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';
import 'package:hikari_novel_flutter/pages/ranking/controller.dart';
import 'package:responsive_grid_list/responsive_grid_list.dart';

import '../../widgets/keep_alive_wrapper.dart';
import '../../widgets/novel_cover_card.dart';
import '../../widgets/state_page.dart';

class RankingView extends StatelessWidget {
  RankingView({super.key});

  final controller = Get.put(RankingController());

  @override
  Widget build(BuildContext context) {
    return KeepAliveWrapper(
      child: Column(
        children: [
          SizedBox(height: 4),
          Row(
            children: [
              SizedBox(width: 14),
              ActionChip(
                label: Row(children: [Obx(() => Text(controller.ranking.value)), Icon(Icons.arrow_drop_down_outlined)]),
                onPressed: () {
                  showMenu(context: context, position: RelativeRect.fill, items: _getRankingList());
                },
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          SizedBox(height: 4),
          Expanded(
            child: Stack(
              children: [
                Obx(
                  () => Offstage(
                    offstage: controller.pageState.value != PageState.success,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(8, 0, 8, 0),
                      child: EasyRefresh(
                        controller: controller.easyRefreshController,
                        onRefresh: () => controller.getPage(false),
                        onLoad: () => controller.getPage(true),
                        child: ResponsiveGridList(
                          minItemWidth: 100,
                          horizontalGridSpacing: 4,
                          verticalGridSpacing: 4,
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
