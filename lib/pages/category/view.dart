import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';
import 'package:hikari_novel_flutter/pages/category/controller.dart';
import 'package:responsive_grid_list/responsive_grid_list.dart';

import '../../widgets/keep_alive_wrapper.dart';
import '../../widgets/novel_cover_card.dart';
import '../../widgets/state_page.dart';

class CategoryView extends StatelessWidget {
  CategoryView({super.key});

  final controller = Get.put(CategoryController());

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
                label: Row(children: [Obx(() => Text(controller.category.value)), Icon(Icons.arrow_drop_down_outlined)]),
                onPressed: () {
                  showMenu(context: context, position: RelativeRect.fill, items: _getTagList());
                },
                padding: EdgeInsets.zero,
              ),
              SizedBox(width: 10),
              ActionChip(
                label: Row(children: [Obx(() => Text(controller.sortText.value)), Icon(Icons.arrow_drop_down_outlined)]),
                onPressed: () {
                  showMenu(context: context, position: RelativeRect.fill, items: _getSortList());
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

  List<PopupMenuItem> _getTagList() {
    final tagLabels = <String>[
      "school".tr,
      "youth".tr,
      "love".tr,
      "healing".tr,
      "group_portrait".tr,
      "sports".tr,
      "music".tr,
      "food".tr,
      "travel".tr,
      "joy".tr,
      "manage".tr,
      "workplace".tr,
      "battle_of_wits".tr,
      "brain_cavity".tr,
      "otaku_culture".tr,
      "pass_through".tr,
      "fantasy".tr,
      "magic".tr,
      "supernatural_ability".tr,
      "fighting".tr,
      "science_fiction".tr,
      "machine_warfare".tr,
      "warfare".tr,
      "adventure".tr,
      "dragon_proud_sky".tr,
      "suspense".tr,
      "crime".tr,
      "revenge".tr,
      "darkness".tr,
      "hunting_for_novelty".tr,
      "thrilling".tr,
      "spy".tr,
      "apocalypse".tr,
      "game".tr,
      "battle_royale_game".tr,
      "childhood_sweetheart".tr,
      "younger_sisiter".tr,
      "daughter".tr,
      "JK",
      "JC",
      "princess".tr,
      "sexual_conversion".tr,
      "cross_dressing".tr,
      "extra_human".tr,
      "harem".tr,
      "lily".tr,
      "danmei".tr,
      "ntr".tr,
      "female_perspective".tr,
    ];
    return [
      PopupMenuItem(
        onTap: controller.selectAllCategory,
        child: Text("all_category".tr),
      ),
      ...tagLabels.map(
        (label) => PopupMenuItem(
          onTap: () => controller.selectCategory(label),
          child: Text(label),
        ),
      ),
    ];
  }

  List<PopupMenuItem> _getSortList() {
    final sorts = <(String, String)>[
      ("0", "sort_by_update".tr),
      ("1", "sort_by_heat".tr),
      ("2", "sort_by_completion".tr),
      ("3", "sort_by_animated".tr),
    ];
    return sorts
        .map(
          (item) => PopupMenuItem(
            onTap: () => controller.selectSort(item.$1, item.$2),
            child: Text(item.$2),
          ),
        )
        .toList();
  }
}
