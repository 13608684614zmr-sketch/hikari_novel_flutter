import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart' as dio;

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hikari_novel_flutter/common/database/database.dart';
import 'package:hikari_novel_flutter/models/common/language.dart';
import 'package:hikari_novel_flutter/models/common/wenku8_node.dart';
import 'package:hikari_novel_flutter/models/page_state.dart';
import 'package:hikari_novel_flutter/service/local_storage_service.dart';
import 'package:hikari_novel_flutter/models/resource.dart';
import 'package:hikari_novel_flutter/pages/search/controller.dart';
import 'package:hikari_novel_flutter/parser/parser.dart';
import 'package:hikari_novel_flutter/service/api_service.dart';
import 'package:hikari_novel_flutter/service/db_service.dart';

class _Settings extends LocalStorageService {
  @override
  Wenku8Node getWenku8Node() => node;
  Wenku8Node node = Wenku8Node.wwwWenku8Cc;

  @override
  Language getLanguage() => Language.simplifiedChinese;
}

class _History extends DBService {
  @override
  Future<void> upsertSearchHistory(SearchHistoryEntityData data) async {}
}

class _Search extends ApiService {
  final first = Completer<Resource>();
  @override
  Future<Resource> searchNovelByTitle({required String title, required int index}) async {
    if (title == 'first') return first.future;
    return const Success('<div id="content"><a href="/book/123.htm">刀剑</a></div>');
  }
}

void main() {
  test('first page matches the browser URL and later pages keep pagination', () async {
    addTearDown(Get.reset);
    Get.put<LocalStorageService>(_Settings());
    final api = ApiService();
    final urls = <String>[];
    api.dio.interceptors.insert(
      0,
      dio.InterceptorsWrapper(
        onRequest: (options, handler) {
          urls.add(options.uri.toString());
          handler.resolve(dio.Response(requestOptions: options, statusCode: 200, data: Uint8List(0)));
        },
      ),
    );
    await api.searchNovelByTitle(title: '不死', index: 1);
    await api.searchNovelByTitle(title: '不死', index: 2);
    await api.searchNovelByAuthor(author: '不死', index: 1);
    const first = 'https://www.wenku8.cc/modules/article/search.php?searchtype=articlename&searchkey=%B2%BB%CB%C0';
    expect(urls, [first, '$first&page=2', first.replaceFirst('articlename', 'author')]);
  });

  test('only the cc node uses the supplied web view', () async {
    addTearDown(Get.reset);
    final settings = _Settings();
    Get.put<LocalStorageService>(settings);
    final web = <String>[];
    final direct = <String>[];
    final api = ApiService(
      searchPageLoader: (url) async {
        web.add(url);
        return '<div id="content">没有找到</div>';
      },
    );
    api.dio.interceptors.insert(
      0,
      dio.InterceptorsWrapper(
        onRequest: (options, handler) {
          direct.add(options.uri.host);
          handler.resolve(dio.Response(requestOptions: options, statusCode: 200, data: Uint8List(0)));
        },
      ),
    );
    await api.searchNovelByTitle(title: '不死', index: 1);
    settings.node = Wenku8Node.wwwWenku8Net;
    await api.searchNovelByTitle(title: '不死', index: 1);
    expect(web, ['https://www.wenku8.cc/modules/article/search.php?searchtype=articlename&searchkey=%B2%BB%CB%C0']);
    expect(direct, ['www.wenku8.net']);
  });

  test('unexpected response is not an empty search', () {
    for (final html in [
      '<h1>Welcome</h1>',
      '<form name="frmlogin"></form>',
      '<div id="content">?</div>',
      '<div class="blocktitle">出现错误！</div><div class="blockcontent">请登录</div>',
    ]) {
      expect(() => Parser.parseSearchResults(html), throwsFormatException);
    }
    expect(Parser.parseSearchResults('<div id="content">没有找到符合条件的小说</div>'), isEmpty);
  });

  test('book links survive layout changes and duplicates', () {
    final books = Parser.parseSearchResults('''
    <div id="content">
      <a href="/book/123.htm"><img src="//example.org/1.jpg"></a>
      <a href="https://www.wenku8.cc/book/123.htm">不死男孩与公主</a>
      <a href="/book/123.htm">我要阅读</a>
      <a href="/modules/article/articleinfo.php?id=45" title="另一部"></a>
    </div>''');
    expect(books.map((book) => book.aid), ['123', '45']);
    expect(books.first.title, '不死男孩与公主');
    expect(books.first.imageUrl, 'https://example.org/1.jpg');
  });

  test('single result uses only the numeric book id', () {
    final books = Parser.parseSearchResults('<div id="content"><table><tr><td><span><b>刀剑</b></span></td></tr></table><a href="/x?bid=12&amp;y=3"></a></div>');
    expect(books.single.aid, '12');
  });

  testWidgets('a late welcome page cannot replace a newer search', (tester) async {
    addTearDown(Get.reset);
    final api = _Search();
    Get.put<ApiService>(api);
    Get.put<DBService>(_History());
    final controller = SearchController(author: null);
    controller.keywordController.text = 'first';
    final pending = controller.getPage(false);
    controller.keywordController.text = '刀剑';
    await controller.getPage(false);
    api.first.complete(const Success('<h1>Welcome</h1>'));
    await pending;
    expect(controller.pageState.value, PageState.success);
    expect(controller.data.single.aid, '123');
    controller.keywordController.text = 'first';
    await controller.getPage(false);
    expect(controller.pageState.value, PageState.error);
    expect(controller.errorMsg, contains('Welcome'));
  });
}
