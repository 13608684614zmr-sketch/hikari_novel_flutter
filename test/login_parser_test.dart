import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hikari_novel_flutter/parser/parser.dart';
import 'package:hikari_novel_flutter/service/api_service.dart';

void main() {
  group('ApiService.sanitizeCookieValue', () {
    test('preserves already URL-encoded Jieqi cookies without double encoding', () {
      const raw = 'jieqiUserId%3D12345%2CjieqiUserUname%3Ddemo_user';
      final sanitized = ApiService.sanitizeCookieValue(raw);
      expect(sanitized, raw);
      expect(() => Cookie('jieqiUserInfo', sanitized), returnsNormally);
    });

    test('percent-encodes commas, spaces, quotes, and non-ASCII safely', () {
      const raw = 'a=1, b="测试"';
      final sanitized = ApiService.sanitizeCookieValue(raw);
      expect(sanitized.contains(','), isFalse);
      expect(sanitized.contains(' '), isFalse);
      expect(sanitized.contains('"'), isFalse);
      expect(() => Cookie('jieqiUserInfo', sanitized), returnsNormally);
    });
  });

  group('Parser.getUserInfo', () {
    test('parses profile when avatar img and email <a> are absent', () {
      const html = '''
      <html><head><title>用户信息</title></head><body>
      <div id="content">
        <table><tbody>
          <tr><td>用户ID：</td><td>123456</td><td rowspan="5">暂无头像</td></tr>
          <tr><td>用户名：</td><td>login_user</td></tr>
          <tr><td>昵称：</td><td>Renki</td></tr>
          <tr><td>性别：</td><td>保密</td></tr>
          <tr><td>等级：</td><td>普通会员</td></tr>
          <tr><td>Email：</td><td>plain@example.com</td></tr>
          <tr><td>注册日期：</td><td>2024-01-01</td></tr>
          <tr><td>贡献值：</td><td>10</td></tr>
          <tr><td>经验值：</td><td>200</td></tr>
          <tr><td>现有积分：</td><td>50</td></tr>
          <tr><td>书架最大收藏量：</td><td>100</td></tr>
          <tr><td>每天允许推荐次数：</td><td>3</td></tr>
        </tbody></table>
      </div></body></html>
      ''';
      final info = Parser.getUserInfo(html);
      expect(info.uid, '123456');
      expect(info.username, 'Renki');
      expect(info.userLevel, '普通会员');
      expect(info.email, 'plain@example.com');
      expect(info.avatar, '');
      expect(info.registerDate, '2024-01-01');
      expect(info.maxBookshelfNum, '100');
      expect(info.maxRecommendNum, '3');
    });

    test('parses profile with absolute avatar and mailto link', () {
      const html = '''
      <html><body><div id="content"><table><tbody>
        <tr><td>用户ID：</td><td>999</td><td><img src="https://img.wenku8.com/avatar/999.jpg" /></td></tr>
        <tr><td>昵称：</td><td>Hikari</td></tr>
        <tr><td>Email：</td><td><a href="mailto:a@b.com">a@b.com</a></td></tr>
      </tbody></table></div></body></html>
      ''';
      final info = Parser.getUserInfo(html);
      expect(info.uid, '999');
      expect(info.username, 'Hikari');
      expect(info.email, 'a@b.com');
      expect(info.avatar, 'https://img.wenku8.com/avatar/999.jpg');
    });

    test('throws descriptive FormatException on Jieqi error box instead of null check', () {
      const html = '''
      <html><head><title>错误提示</title></head><body>
      <div id="content">
        <div class="blocktitle">出现错误！</div>
        <div class="blockcontent">对不起，您还没有登录！</div>
      </div></body></html>
      ''';
      expect(
        () => Parser.getUserInfo(html),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('您还没有登录'))),
      );
    });

    test('throws descriptive FormatException on 404 page instead of null check', () {
      const html = '<html><head><title>404 Not Found</title></head><body><h1>404 Not Found</h1></body></html>';
      expect(
        () => Parser.getUserInfo(html),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('404 Not Found'))),
      );
    });

    test('throws descriptive FormatException on login redirect page', () {
      const html = '<html><head><title>登录</title></head><body><form name="frmlogin"><input name="password" /></form></body></html>';
      expect(
        () => Parser.getUserInfo(html),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('登录'))),
      );
    });
  });

  group('Parser.getBookshelf', () {
    test('ignores malformed rows with fewer than 2 tds and parses valid entries', () {
      const html = '''
      <html><body><div id="content"><table>
        <tr><td colspan="5">空书架提示行</td></tr>
        <tr>
          <td><input type="checkbox" value="bid1" /></td>
          <td><a href="https://www.wenku8.cc/modules/article/readbookcase.php?aid=1234&bid=bid1">文学少女</a></td>
        </tr>
      </table></div></body></html>
      ''';
      final shelf = Parser.getBookshelf(html, 0);
      expect(shelf.list.length, 1);
      expect(shelf.list.first.aid, '1234');
      expect(shelf.list.first.bid, 'bid1');
      expect(shelf.list.first.title, '文学少女');
    });
  });
}
