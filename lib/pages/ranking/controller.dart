import 'package:get/get.dart';
import 'package:hikari_novel_flutter/base/base_select_list_page_controller.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';

import '../../models/novel_cover.dart';
import '../../models/resource.dart';
import '../../service/api_service.dart';
import '../../parser/parser.dart';

class RankingController extends BaseSelectListPageController<NovelCover> {
  RxString ranking = "last_update".tr.obs;
  RxString arg = "lastupdate".obs;

  @override
  void onInit() {
    super.onInit();
    pageState.value = PageState.loading;
  }

  @override
  void onReady() {
    super.onReady();
    // 默认直接加载「最近更新」
    getPage(false);
  }

  void selectRanking(String label, String rankingArg) {
    ranking.value = label;
    arg.value = rankingArg;
    getPage(false);
  }

  @override
  Future<Resource> getData(int index) => ApiService.instance.getNovelByRanking(ranking: arg.value, index: index);

  @override
  List<NovelCover> getParser(String html) => Parser.parseToList(html);
}
