import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';
import 'package:hikari_novel_flutter/models/resource.dart';

import '../../base/base_select_list_page_controller.dart';
import '../../models/novel_cover.dart';
import '../../service/api_service.dart';
import '../../parser/parser.dart';

class CategoryController extends BaseSelectListPageController<NovelCover> {
  static const String allCategoryKey = "__all__";

  RxString categoryKey = allCategoryKey.obs;
  RxString category = "all_category".tr.obs;
  RxString sortText = "sort_by_update".tr.obs;
  String sortValue = "0";

  @override
  void onInit() {
    super.onInit();
    pageState.value = PageState.loading;
  }

  @override
  void onReady() {
    super.onReady();
    // 默认加载「全部 + 按更新查看」，无需先选择主题
    getPage(false);
  }

  void selectAllCategory() {
    categoryKey.value = allCategoryKey;
    category.value = "all_category".tr;
    getPage(false);
  }

  void selectCategory(String label) {
    categoryKey.value = label;
    category.value = label;
    getPage(false);
  }

  void selectSort(String value, String label) {
    sortValue = value;
    sortText.value = label;
    getPage(false);
  }

  @override
  Future<Resource> getData(int index) {
    if (categoryKey.value == allCategoryKey) {
      return switch (sortValue) {
        "0" => ApiService.instance.getNovelByRanking(ranking: "lastupdate", index: index),
        "1" => ApiService.instance.getNovelByRanking(ranking: "allvisit", index: index),
        "2" => ApiService.instance.getCompletionNovel(index: index),
        "3" => ApiService.instance.getNovelByRanking(ranking: "anime", index: index),
        _ => ApiService.instance.getNovelByRanking(ranking: "lastupdate", index: index),
      };
    }
    return ApiService.instance.getNovelByCategory(category: category.value, sort: sortValue, index: index);
  }

  @override
  List<NovelCover> getParser(String html) => Parser.parseToList(html);
}
