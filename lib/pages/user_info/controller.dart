import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/resource.dart';
import 'package:hikari_novel_flutter/models/user_info.dart';
import 'package:hikari_novel_flutter/parser/parser.dart';

import '../../models/page_state.dart';
import '../../service/api_service.dart';
import '../../service/local_storage_service.dart';

class UserInfoController extends GetxController {
  Rx<PageState> pageState = Rx(PageState.loading);
  String errorMsg = "";
  Rxn<UserInfo> userInfo = Rxn();

  @override
  void onReady() {
    super.onReady();

    userInfo.value = LocalStorageService.instance.getUserInfo();
    pageState.value = PageState.success;
  }

  void getPage() async {
    pageState.value = PageState.loading;
    final data = await ApiService.instance.getUserInfo();
    switch (data) {
      case Success():
        {
          try {
            final parsed = Parser.getUserInfo(data.data);
            userInfo.value = parsed;
            LocalStorageService.instance.setUserInfo(parsed);
            pageState.value = PageState.success;
          } catch (e) {
            errorMsg = e.toString();
            pageState.value = PageState.error;
          }
        }
      case Error():
        {
          errorMsg = data.error;
          pageState.value = PageState.error;
        }
    }
  }
}
