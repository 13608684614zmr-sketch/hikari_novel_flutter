import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/pages/user_info/controller.dart';
import 'package:hikari_novel_flutter/pages/user_info/widgets/item_text.dart';

import '../../models/page_state.dart';
import '../../widgets/state_page.dart';

class UserInfoPage extends StatelessWidget {
  UserInfoPage({super.key});

  final controller = Get.put(UserInfoController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("user_information".tr), titleSpacing: 0),
      body: Stack(
        children: [
          Obx(() => Offstage(offstage: controller.pageState.value != PageState.success, child: _buildPage())),
          Obx(() => Offstage(offstage: controller.pageState.value != PageState.loading, child: LoadingPage())),
          Obx(
            () => Offstage(
              offstage: controller.pageState.value != PageState.error,
              child: ErrorMessage(msg: controller.errorMsg, action: controller.getPage),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage() {
    final info = controller.userInfo.value;
    if (info == null) return Container();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          ItemText(title: "UID", desc: info.uid),
          ItemText(title: "username".tr, desc: info.username),
          ItemText(title: "level".tr, desc: info.userLevel),
          ItemText(title: "Email", desc: info.email),
          ItemText(title: "register_date".tr, desc: info.registerDate),
          ItemText(title: "contribution_point".tr, desc: info.contribution),
          ItemText(title: "experience_point".tr, desc: info.experience),
          ItemText(title: "current_point".tr, desc: info.point),
          ItemText(title: "max_bookshelf_capacity".tr, desc: info.maxBookshelfNum),
          ItemText(title: "daily_recommendation_limit".tr, desc: info.maxRecommendNum),
        ],
      ),
    );
  }
}
