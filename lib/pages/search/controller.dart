import 'dart:async';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/novel_cover.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';
import 'package:hikari_novel_flutter/models/resource.dart';
import 'package:hikari_novel_flutter/parser/parser.dart';

import '../../common/database/database.dart';
import '../../service/api_service.dart';
import '../../service/db_service.dart';
import '../../widgets/state_page.dart';

class SearchController extends GetxController {
  SearchController({required this.author});

  final String? author;

  final keywordController = TextEditingController();

  RxInt searchMode = 0.obs;
  RxList<String> searchHistory = RxList();

  Rx<PageState> pageState = Rx(PageState.pleaseSelect);

  String errorMsg = "";

  int _generation = 0;
  String _keyword = '';
  int _mode = 0;
  int _maxNum = 1;
  int _index = 0;
  final RxBool isLoadingMore = false.obs;
  final RxList<NovelCover> data = RxList();

  bool get hasMore => _index < _maxNum;

  Future<void> triggerAutoLoadMore() async {
    if (isLoadingMore.value || !hasMore || pageState.value != PageState.success) return;
    await getPage(true);
  }

  @override
  void onReady() {
    super.onReady();

    DBService.instance.getAllSearchHistory().listen((sh) => searchHistory.assignAll(sh.reversed.map((e) => e.keyword)));

    checkIsAuthorSearch(author);
  }

  void checkIsAuthorSearch(String? author) {
    if (author != null) {
      keywordController.text = author;
      searchMode.value = 1;
      getPage(false);
    }
  }

  void searchFromHistory(String keyword) {
    keywordController.text = keyword;
    keywordController.selection = TextSelection.fromPosition(TextPosition(offset: keywordController.text.length));
    getPage(false);
    Get.focusScope?.unfocus();
  }

  Future<IndicatorResult> getPage(bool loadMore) async {
    if (loadMore && isLoadingMore.value) return IndicatorResult.none;
    if (!loadMore) {
      final keyword = keywordController.text.trim();
      if (keyword.isEmpty) return IndicatorResult.none;
      _generation++;
      _keyword = keyword;
      _mode = searchMode.value;
      isLoadingMore.value = false;
      pageState.value = PageState.loading;
      DBService.instance.upsertSearchHistory(SearchHistoryEntityData(keyword: _keyword));

      data.clear();
      _index = 0;
      _maxNum = 1;
    }
    if (_index >= _maxNum) {
      return IndicatorResult.noMore;
    }
    if (loadMore) isLoadingMore.value = true;
    _index += 1;

    final generation = _generation;
    try {
      final result =
          await (_mode == 0
                  ? ApiService.instance.searchNovelByTitle(title: _keyword, index: _index)
                  : ApiService.instance.searchNovelByAuthor(author: _keyword, index: _index))
              .timeout(const Duration(seconds: 32), onTimeout: () => Error('search_loading_too_long_tip'.tr));
      if (generation != _generation || isClosed) return IndicatorResult.none;
      if (result is Error) throw FormatException(result.error.toString());
      final html = result.data as String;
      final books = Parser.parseSearchResults(html);
      if (!loadMore) {
        _maxNum = Parser.getMaxNum(html);
        if (_maxNum < 1) _maxNum = 1;
      }
      if (books.isEmpty) {
        _maxNum = _index;
        if (!loadMore) pageState.value = PageState.empty;
        return IndicatorResult.noMore;
      }
      data.addAll(books);
      if (!loadMore) pageState.value = PageState.success;
      return hasMore ? IndicatorResult.success : IndicatorResult.noMore;
    } catch (error) {
      if (generation != _generation || isClosed) return IndicatorResult.none;
      _index--;
      final message = switch (error) {
        TimeoutException() => 'search_loading_too_long_tip'.tr,
        FormatException() => error.message,
        _ => error.toString(),
      };
      if (!loadMore) {
        errorMsg = message;
        pageState.value = PageState.error;
      } else {
        showErrorDialog(message, [TextButton(onPressed: Get.back, child: Text("confirm".tr))]);
      }
      return IndicatorResult.fail;
    } finally {
      if (loadMore && generation == _generation) isLoadingMore.value = false;
    }
  }
}
