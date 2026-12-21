import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/widgets/state_page.dart';

import '../models/page_state.dart';
import '../models/resource.dart';
import '../parser/parser.dart';

abstract class BaseSelectListPageController<T> extends GetxController {
  final EasyRefreshController easyRefreshController = EasyRefreshController();

  /// ###### 页面初始状态
  Rx<PageState> pageState = Rx(PageState.pleaseSelect);
  RxString errorMsg = "".obs;

  int _maxNum = 1;
  int _index = 0;
  int _requestToken = 0;
  final RxList<T> data = RxList();

  Future<Resource> getData(int index);

  List<T> getParser(String html);

  Future<IndicatorResult> getPage(bool loadMore) async {
    final int token = loadMore ? _requestToken : ++_requestToken;
    if (!loadMore) {
      pageState.value = PageState.loading;
      data.clear();
      _index = 0;
      _maxNum = 1;
    }
    if (_index >= _maxNum) {
      return IndicatorResult.noMore;
    }
    _index += 1;
    final result = await getData(_index);
    if (token != _requestToken) {
      return IndicatorResult.none;
    }

    switch (result) {
      case Success():
        {
          try {
            if (!loadMore) {
              _maxNum = Parser.getMaxNum(result.data);
              if (_maxNum <= 0) _maxNum = 1;
            }
            data.addAll(getParser(result.data));

            pageState.value = PageState.success;
            return IndicatorResult.success;
          } catch (e) {
            if (!loadMore) {
              errorMsg.value = e.toString();
              pageState.value = PageState.error;
            }
            if (_index > 0) {
              _index -= 1;
            }
            return IndicatorResult.fail;
          }
        }
      case Error():
        {
          if (!loadMore) {
            errorMsg.value = result.error;
            pageState.value = PageState.error;
          } else {
            showErrorDialog(result.error.toString(), [TextButton(onPressed: Get.back, child: Text("confirm".tr))]);
          }
          if (_index > 0) {
            _index -= 1;
          }
          return IndicatorResult.fail;
        }
    }
  }
}
