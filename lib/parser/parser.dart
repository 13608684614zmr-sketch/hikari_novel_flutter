import 'package:get/get.dart';
import 'package:hikari_novel_flutter/models/common/wenku8_node.dart';
import 'package:hikari_novel_flutter/models/novel_detail.dart';
import 'package:hikari_novel_flutter/models/recommend_block.dart';
import 'package:hikari_novel_flutter/models/reply_item.dart';
import 'package:hikari_novel_flutter/service/api_service.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';

import '../common/image_url_helper.dart';

import '../common/log.dart';
import '../common/util.dart';
import '../models/bookshelf.dart';
import '../models/cat_chapter.dart';
import '../models/cat_volume.dart';
import '../models/comment_item.dart';
import '../models/content.dart';
import '../models/novel_cover.dart';
import '../models/user_info.dart';

///此部分的代码基本都是沿用之前的逻辑，然后用AI转化了下
class Parser {
  static List<NovelCover> parseToList(String htmlContent) {
    final node = ApiService.instance.wenku8Node.node.replaceAll("https://", "");
    final List<NovelCover> result = [];
    final Document document = parse(htmlContent);

    final Element? contentElement = document.getElementById("content");
    if (contentElement == null) {
      return result;
    }
    const String targetStyle = "width:373px;height:136px;float:left;margin:5px 0px 5px 5px;";
    final List<Element> bookItems = contentElement.querySelectorAll('[style="$targetStyle"]');

    for (final Element novelItem in bookItems) {
      try {
        final Element? imgElement = novelItem.querySelector("img");
        final String rawImg = imgElement?.attributes['src'] ?? '';
        String img = rawImg;

        final Element? titleLinkElement = novelItem.querySelector("a");
        final String title = titleLinkElement?.attributes['title'] ?? "";

        final Element? divElement = novelItem.querySelector("div");
        final Element? detailLinkElement = divElement?.querySelector("a");
        final String href = detailLinkElement?.attributes['href'] ?? '';
        final String detailUrl = (href.isNotEmpty) ? "https://$node$href" : '';

        if (detailUrl.isEmpty) {
          continue;
        }

        if (rawImg == "/images/noimg.jpg" || img.isEmpty) {
          img = "https://$node/modules/article/images/nocover.jpg";
        } else {
          img = ImageUrlHelper.normalize(img);
        }

        String aid = "";

        final bookIndex = detailUrl.indexOf("book/");
        final htmIndex = detailUrl.indexOf(".htm");
        if (bookIndex != -1 && htmIndex != -1 && htmIndex > bookIndex + 5) {
          aid = detailUrl.substring(bookIndex + 5, htmIndex);
        } else {
          final aidIndex = detailUrl.indexOf("aid=");
          final bidIndex = detailUrl.indexOf("&bid=");
          if (aidIndex != -1 && bidIndex != -1 && bidIndex > aidIndex + 4) {
            aid = detailUrl.substring(aidIndex + 4, bidIndex);
          }
        }

        if (title != "" && detailUrl.isNotEmpty) {
          result.add(NovelCover(title, img, aid));
        }
      } catch (e, stackTrace) {
        Log.e(stackTrace);
      }
    }

    return result;
  }

  static List<NovelCover> parseOtherBookshelfToList(String html) {
    final List<NovelCover> list = [];
    final Document document = parse(html);
    final Element? content = document.getElementById('centerm');
    if (content != null) {
      final List<Element> trElements = content.getElementsByTagName('tr');
      for (int index = 1; index < trElements.length; index++) {
        final Element element = trElements[index];
        final List<Element> anchorElements = element.getElementsByTagName('a');
        if (anchorElements.length >= 2) {
          final String title = anchorElements[0].text.trim();
          final String href = anchorElements[1].attributes['href'] ?? '';
          final String aid = Uri.parse(href).queryParameters['bid'] ?? '';
          list.add(NovelCover(title, null, aid));
        }
      }
    }
    return list;
  }

  static String _describeUnexpectedPage(Document document, String fallback) {
    final blockTitles = document.getElementsByClassName('blocktitle').map((e) => e.text.trim()).where((e) => e.isNotEmpty).toList();
    final blockContents = document.getElementsByClassName('blockcontent').map((e) => e.text.trim()).where((e) => e.isNotEmpty).toList();
    if (blockTitles.isNotEmpty && blockContents.isNotEmpty) {
      return "${blockTitles.first}: ${blockContents.first}";
    }
    if (document.querySelector('form[name="frmlogin"]') != null || document.querySelector('input[name="password"]') != null) {
      return "登录状态未生效（服务器跳转回了登录页），请在登录页勾选有效期为一天及以上后重新登录";
    }
    final title = document.querySelector('title')?.text.trim() ?? '';
    if (title.isNotEmpty) {
      return "$fallback（页面标题：$title）";
    }
    return fallback;
  }

  static NovelDetail getNovelDetail(String html) {
    bool isOffShelves = false;
    final Document document = parse(html);
    final Element? t1 = document.getElementById('content');
    if (t1 == null) {
      throw FormatException(_describeUnexpectedPage(document, '未能解析小说详情页面'));
    }
    final tables = t1.getElementsByTagName('table');
    if (tables.isEmpty) {
      throw FormatException(_describeUnexpectedPage(document, '小说详情页面缺少表格内容'));
    }
    final Element t2 = tables[0];
    final String title = t2.querySelector('span > b')?.text.trim() ?? '';
    final trs = t2.getElementsByTagName('tr');
    final tds = trs.length > 2 ? trs[2].getElementsByTagName('td') : <Element>[];
    String safeSub(String s, int start) => s.length > start ? s.substring(start) : s;
    final String author = tds.length > 1 ? safeSub(tds[1].text.trim(), 5) : '';
    final String status = tds.length > 2 ? safeSub(tds[2].text.trim(), 5) : '';
    String finUpdate;
    try {
      finUpdate = tds[3].text.trim().substring(5) + "update".tr;
    } catch (_) {
      isOffShelves = true;
      finUpdate = "delisted".tr;
    }
    final imgs = t1.getElementsByTagName('img');
    String imgUrl = imgs.isNotEmpty ? (imgs[0].attributes['src'] ?? '') : '';
    imgUrl = ImageUrlHelper.normalize(imgUrl);
    final table2 = tables.length > 2 ? tables[2] : t2;
    final table2Tds = table2.getElementsByTagName('td');
    final td2 = table2Tds.length > 1 ? table2Tds[1] : table2;
    final spans = td2.getElementsByTagName('span');
    String introduce = "";
    try {
      introduce = spans[5].innerHtml.replaceAll("<br>", "\n");
    } catch (_) {}
    final String tag = spans.isNotEmpty ? spans[0].text : "";
    String tempHeat = spans.length > 1 ? spans[1].text : "";
    bool isAnimated = false;
    try {
      table2.getElementsByTagName('td')[0].getElementsByTagName('span')[0].text;
      isAnimated = true;
    } catch (_) {
      isAnimated = false;
    }

    String trending;
    String heat;
    if (isOffShelves) {
      //书籍下架
      introduce = tempHeat;
      heat = "not_trending".tr;
      trending = "not_trending".tr;
    } else {
      final rawDate = finUpdate.split("update".tr)[0];
      finUpdate = Util.getDateTime(rawDate) + "update".tr;
      finUpdate = finUpdate.trim();

      try {
        trending = "increase_rate".tr + tempHeat.substring(18, 20);
      } catch (_) {
        try {
          trending = "increase_rate".tr + tempHeat.substring(18, 19);
        } catch (_) {
          trending = "not_trending".tr;
        }
      }

      try {
        heat = "heat".tr + tempHeat.substring(5, 7);
      } catch (_) {
        heat = "not_trending".tr;
      }
    }

    final tags = tag.length > 7 ? tag.replaceRange(0, 7, "").split(" ") : <String>[];

    return NovelDetail(title, author, status, finUpdate, imgUrl, introduce, tags, heat, trending, isAnimated);
  }

  static int getMaxNum(String html) {
    final document = parse(html);
    final List<Element> lastPageElements = document.getElementsByClassName("last");
    int pageCount = 0;
    for (final tempElement in lastPageElements) {
      final String textContent = tempElement.text.trim();
      final int? parsedPage = int.tryParse(textContent);
      if (parsedPage != null) {
        pageCount = parsedPage;
      }
    }
    return pageCount;
  }

  static List<RecommendBlock> getRecommend(String html) {
    Document document = parse(html);
    Element? a = document.getElementById("centers");
    List<RecommendBlock> recommendBlockList = [];
    String extractAid(String url) {
      final bookIdx = url.indexOf("book/");
      final htmIdx = url.indexOf(".htm");
      if (bookIdx != -1 && htmIdx != -1 && htmIdx > bookIdx + 5) {
        return url.substring(bookIdx + 5, htmIdx);
      }
      return "";
    }

    final centerBlocks = a?.getElementsByClassName("block") ?? const <Element>[];
    for (int i = 1; i <= 3 && i < centerBlocks.length; i++) {
      List<NovelCover> blockList = [];
      Element block = centerBlocks[i];
      final titles = block.getElementsByClassName("blocktitle");
      String blockTitle = titles.isNotEmpty ? titles[0].text : "";
      if (i == 1) {
        blockTitle = blockTitle.split("(")[0];
      }
      List<Element> tempBlock1Content = block.querySelectorAll("div[style='float: left;text-align:center;width: 95px; height:155px;overflow:hidden;']");
      for (var j in tempBlock1Content) {
        try {
          final anchors = j.getElementsByTagName("a");
          final imgs = j.getElementsByTagName("img");
          if (anchors.length < 2 || imgs.isEmpty) continue;
          String title = anchors[1].text;
          String img = ImageUrlHelper.normalize(imgs[0].attributes["src"] ?? "");
          String url = anchors[0].attributes["href"] ?? "";
          String aid = extractAid(url);
          if (aid.isNotEmpty) {
            blockList.add(NovelCover(title, img, aid));
          }
        } catch (_) {
          continue;
        }
      }
      recommendBlockList.add(RecommendBlock(blockTitle, blockList));
    }
    final mainDivs = document.querySelectorAll("div.main");
    for (int i = 2; i <= 3 && i < mainDivs.length; i++) {
      Element b = mainDivs[i];
      List<NovelCover> blockList = [];
      String blockTitle = b.querySelector("div.blocktitle")?.text ?? "";
      if (i == 3) {
        blockTitle = blockTitle.split("(")[0];
      }
      List<Element> tempBlock1Content = b.querySelectorAll("div[style='float: left;text-align:center;width: 95px; height:155px;overflow:hidden;']");
      for (var j in tempBlock1Content) {
        try {
          final anchors = j.getElementsByTagName("a");
          final imgs = j.getElementsByTagName("img");
          if (anchors.length < 2 || imgs.isEmpty) continue;
          String title = anchors[1].text;
          final String img = ImageUrlHelper.normalize(imgs[0].attributes["src"] ?? "");
          String url = anchors[0].attributes["href"] ?? "";
          String aid = extractAid(url);
          if (aid.isNotEmpty) {
            blockList.add(NovelCover(title, img, aid));
          }
        } catch (_) {
          continue;
        }
      }
      recommendBlockList.add(RecommendBlock(blockTitle, blockList));
    }

    if (recommendBlockList.isEmpty && isError(html)) {
      throw FormatException(_describeUnexpectedPage(document, '未能解析推荐页面'));
    }

    return recommendBlockList;
  }

  static List<CatVolume> getCatalogue(String html) {
    final document = parse(html);

    final table = document.querySelector('table.css');
    if (table == null) return [];

    final rows = table.querySelectorAll('tr');
    final List<CatVolume> volumes = [];

    String? currentVolumeTitle;
    List<CatChapter> currentChapters = [];

    for (var row in rows) {
      final volTd = row.querySelector('td.vcss');
      if (volTd != null) {
        if (currentVolumeTitle != null) {
          volumes.add(CatVolume(title: currentVolumeTitle, chapters: currentChapters));
          currentChapters = [];
        }
        currentVolumeTitle = volTd.text.trim();
        continue;
      }

      final ccssTds = row.querySelectorAll('td.ccss');
      for (var td in ccssTds) {
        final linkEl = td.querySelector('a');
        if (linkEl == null) continue;

        final title = linkEl.text.trim();
        final href = linkEl.attributes['href']?.trim() ?? '';

        if (title.isEmpty || href.isEmpty) continue;

        String cid = '';
        final parts = href.split('&cid=');
        if (parts.length > 1) {
          cid = parts.last;
        }

        currentChapters.add(CatChapter(title: title, cid: cid));
      }
    }

    if (currentVolumeTitle != null) {
      volumes.add(CatVolume(title: currentVolumeTitle, chapters: currentChapters));
    }

    return volumes;
  }

  static List<CommentItem> getComment(String html) {
    final document = parse(html);
    final contentEl = document.getElementById('content');
    if (contentEl == null) {
      throw StateError('Element with id "content" not found');
    }
    final tables = contentEl.getElementsByTagName('table');
    if (tables.length < 3) {
      throw StateError('Expected at least 3 tables inside "content"');
    }
    final targetTable = tables[2];
    final rows = targetTable.getElementsByTagName('tr');
    final comments = <CommentItem>[];
    for (final row in rows) {
      if (row.attributes.containsKey('align')) continue;
      final tds = row.getElementsByTagName('td');
      if (tds.length < 4) continue;
      final a0 = tds[0].querySelector('a');
      var reply = a0?.attributes['href'] ?? '';
      RegExp regExp = RegExp(r"rid=(\d+)");
      RegExpMatch? match = regExp.firstMatch(reply);
      if (match != null) {
        reply = match.group(1) ?? reply;
      }
      final contentText = a0?.text.trim() ?? '';
      final viewAndReply = tds[1].text.trim();
      final idx = viewAndReply.indexOf('/');
      final replyCount = idx > 0 ? viewAndReply.substring(0, idx) : '';
      final viewCount = (idx >= 0 && idx + 1 < viewAndReply.length) ? viewAndReply.substring(idx + 1) : '';
      final a2 = tds[2].querySelector('a');
      final userName = a2?.text.trim() ?? '';
      final href2 = a2?.attributes['href'] ?? '';
      final uid = href2.contains('uid=') ? href2.split('uid=').last : '';
      final timeRaw = tds[3].text.trim();
      final time = Util.getDateTime(timeRaw);

      comments.add(CommentItem(rid: reply, content: contentText, replyCount: replyCount, viewCount: viewCount, userName: userName, uid: uid, time: time));
    }

    return comments;
  }

  static List<ReplyItem> getReply(String html) {
    final document = parse(html);
    final Element? a = document.getElementById("content");
    if (a == null) {
      return [];
    }
    final List<Element> b = a.getElementsByTagName("table");
    final List<Element> paddingTables = a.querySelectorAll("table[cellpadding='3']");
    if (paddingTables.length > 1) {
      final Element d = paddingTables[1];
      final Element? lastElement = d.querySelector(".last");
      if (lastElement != null) {}
    }
    final List<ReplyItem> tempR = [];
    int count = 0;
    for (final Element c in b) {
      count++;
      if (count < 4) {
        continue;
      } else if (count == b.length - 1) {
        break;
      }
      final List<Element> tds = c.querySelectorAll("td");
      if (tds.length < 2) {
        continue;
      }
      final Element firstTd = tds[0];
      final Element? userLink = firstTd.querySelector("a");
      String userName = userLink?.text ?? "";
      String uid = "";
      final String? href = userLink?.attributes["href"];
      if (href != null && href.contains("uid=")) {
        final List<String> parts = href.split("uid=");
        if (parts.length > 1) {
          uid = parts[1];
        }
      }
      final Element secondTd = tds[1];
      final List<Element> divsInSecondTd = secondTd.querySelectorAll("div");
      String rawTime = "";
      if (divsInSecondTd.length > 1) {
        final Element timeDiv = divsInSecondTd[1];
        rawTime = timeDiv.text;
        if (rawTime.contains("|")) {
          final int pipeIndex = rawTime.indexOf("|");
          if (pipeIndex > 0) {
            rawTime = rawTime.substring(0, pipeIndex - 1);
          }
        }
      }
      final String time = rawTime;
      String content = "";
      if (divsInSecondTd.length > 2) {
        final Element contentDiv = divsInSecondTd[2];
        content = contentDiv.text;
      }
      final String formattedTime = Util.getDateTime(time.trim());
      tempR.add(ReplyItem(content: content, userName: userName, uid: uid, time: formattedTime));
    }
    return tempR;
  }

  static Bookshelf getBookshelf(String html, int classId) {
    final document = parse(html);

    if (isError(html)) {
      throw FormatException(_describeUnexpectedPage(document, '获取书架失败'));
    }

    final content = document.getElementById('content');
    if (content == null) {
      throw FormatException(_describeUnexpectedPage(document, '未能解析书架页面（缺少 content 节点）'));
    }

    final List<BookshelfNovelInfo> novels = [];
    final rows = content.getElementsByTagName('tr');
    for (final row in rows) {
      if (row.attributes.containsKey('align')) continue;
      final tds = row.getElementsByTagName('td');
      if (tds.length < 2) continue;
      final firstTd = tds[0];
      if (firstTd.classes.contains('foot')) continue;

      final bid = firstTd.querySelector('input')?.attributes['value'] ?? '';

      final linkEl = tds[1].querySelector('a');
      final bookUrl = linkEl?.attributes['href'] ?? '';
      final title = linkEl?.text.trim() ?? '';
      if (bookUrl.isEmpty || title.isEmpty) continue;

      final aidKeyIdx = bookUrl.indexOf('aid=');
      String aid = '';
      if (aidKeyIdx != -1) {
        final aidStart = aidKeyIdx + 4;
        final aidEnd = bookUrl.indexOf('&', aidStart);
        aid = aidEnd > aidStart ? bookUrl.substring(aidStart, aidEnd) : bookUrl.substring(aidStart);
      }
      if (aid.isEmpty) continue;

      String imgUrl;
      if (aid.length <= 3) {
        imgUrl = 'https://img.wenku8.com/image/0/$aid/${aid}s.jpg';
      } else {
        imgUrl = 'https://img.wenku8.com/image/${aid[0]}/$aid/${aid}s.jpg';
      }

      novels.add(BookshelfNovelInfo(bid: bid, aid: aid, url: bookUrl, title: title, img: imgUrl));
    }

    return Bookshelf(list: novels, classId: classId.toString());
  }

  static String novelVote(String html) {
    Document document = parse(html);
    var blockContent = document.getElementsByClassName("blockcontent");
    if (blockContent.isNotEmpty) {
      var targetDiv = blockContent[0].querySelector("div[style='padding:10px']");
      return targetDiv?.text ?? blockContent[0].text.trim();
    }
    return "";
  }

  static UserInfo getUserInfo(String html) {
    if (html.trim().isEmpty) {
      throw const FormatException('获取用户信息失败：服务器返回空页面');
    }
    final Document document = parse(html);
    if (isError(html)) {
      throw FormatException(_describeUnexpectedPage(document, '获取用户信息失败'));
    }

    final Element? content = document.getElementById('content');
    if (content == null) {
      throw FormatException(_describeUnexpectedPage(document, '获取用户信息失败（未找到页面主体 content）'));
    }

    final Element? tableContainer = content.querySelector('tbody') ?? content.querySelector('table');
    if (tableContainer == null) {
      throw FormatException(_describeUnexpectedPage(document, '获取用户信息失败（未找到用户信息表格）'));
    }

    final List<Element> rows = tableContainer.querySelectorAll('tr');
    if (rows.isEmpty) {
      throw FormatException(_describeUnexpectedPage(document, '获取用户信息失败（用户信息表格为空）'));
    }

    // 同时支持按字段名匹配与原始行号兜底，避免站点微调表格行或缺少 <a>/<img> 标签时触发空指针异常
    final Map<String, Element> labelCells = {};
    for (final row in rows) {
      final tds = row.querySelectorAll('td');
      if (tds.length >= 2) {
        final normalizedKey = tds[0].text.replaceAll(RegExp(r'[\s：:]+'), '').trim().toLowerCase();
        if (normalizedKey.isNotEmpty) {
          labelCells.putIfAbsent(normalizedKey, () => tds[1]);
        }
      }
    }

    String readField(List<String> labels, int fallbackRowIndex, {bool preferLinkText = false}) {
      for (final label in labels) {
        final cell = labelCells[label.toLowerCase()];
        if (cell != null) {
          if (preferLinkText) {
            final linkText = cell.querySelector('a')?.text.trim() ?? '';
            if (linkText.isNotEmpty) return linkText;
          }
          final text = cell.text.trim();
          if (text.isNotEmpty) return text;
        }
      }
      if (fallbackRowIndex >= 0 && fallbackRowIndex < rows.length) {
        final row = rows[fallbackRowIndex];
        if (preferLinkText) {
          final linkText = row.querySelector('a')?.text.trim() ?? '';
          if (linkText.isNotEmpty) return linkText;
        }
        final tds = row.querySelectorAll('td');
        if (tds.length > 1) {
          return tds[1].text.trim();
        }
      }
      return '';
    }

    String? rawAvatar;
    final row0Tds = rows[0].querySelectorAll('td');
    if (row0Tds.length > 2) {
      rawAvatar = row0Tds[2].querySelector('img')?.attributes['src'];
    }
    rawAvatar ??= tableContainer.querySelector('img')?.attributes['src'];

    String avatar = '';
    if (rawAvatar != null && rawAvatar.trim().isNotEmpty) {
      final trimmed = rawAvatar.trim();
      if (trimmed.startsWith('/')) {
        avatar = '${ApiService.instance.wenku8Node.node}$trimmed';
      } else {
        avatar = ImageUrlHelper.normalize(trimmed);
      }
    }

    final String userID = readField(['用户id', '用戶id', 'uid'], 0);
    final String userName = readField(['昵称', '暱稱', '用户名', '用戶名'], 2);
    final String userLevel = readField(['等级', '等級', '头衔', '頭銜'], 4);
    final String email = readField(['email', '邮箱', '郵箱', '电子邮箱', '電子郵箱'], 7, preferLinkText: true);
    final String signUpDate = readField(['注册日期', '註冊日期'], 12);
    final String contribution = readField(['贡献值', '貢獻值'], 13);
    final String experience = readField(['经验值', '經驗值'], 14);
    final String score = readField(['现有积分', '現有積分', '当前积分', '當前積分', '积分', '積分'], 15);
    final String maxBookcase = readField(['书架最大收藏量', '書架最大收藏量'], 18);
    final String maxRecommend = readField(['每天允许推荐次数', '每天允許推薦次數'], 19);

    if (userID.isEmpty && userName.isEmpty) {
      throw FormatException(_describeUnexpectedPage(document, '未能从页面中解析出用户ID或用户名'));
    }

    return UserInfo(
      avatar: avatar,
      uid: userID,
      username: userName,
      userLevel: userLevel,
      email: email,
      registerDate: signUpDate,
      contribution: contribution,
      experience: experience,
      point: score,
      maxBookshelfNum: maxBookcase,
      maxRecommendNum: maxRecommend,
    );
  }

  static bool isError(String html) {
    Document document = parse(html);

    List<Element> elements = document.getElementsByClassName('blocktitle');

    String t;
    try {
      if (elements.isEmpty) throw StateError('No .blocktitle elements found');
      t = elements.first.text;
    } catch (_) {
      return false;
    }

    return t == '出现错误！' || t == '出現錯誤！';
  }

  /// 搜索结果可能是书目列表、直接跳转的详情页或站点提示。
  static List<NovelCover> parseSearchResults(String html) {
    final document = parse(html);
    final content = document.getElementById('content');
    final message = document.querySelector('.blockcontent')?.text.trim() ?? '';
    final noResults = RegExp(r'没有找到|沒有找到|未找到|没有符合|沒有符合|查无此书|查無此書|共\s*0\s*[条條本部]');
    if (isError(html)) {
      if (noResults.hasMatch(message)) return [];
      throw FormatException(_describeUnexpectedPage(document, '搜索失败'));
    }
    if (content == null) {
      if (document.body?.text.trim().toLowerCase() == 'welcome') {
        throw const FormatException('当前节点只返回了 Welcome 页面，未提供搜索结果。请稍后重试或在设置中切换节点。');
      }
      throw FormatException(_describeUnexpectedPage(document, '未收到搜索结果页，请检查登录状态或切换节点'));
    }

    final detailTitle = content.querySelector('table span b')?.text.trim() ?? '';
    final detailLink = content.querySelector('a[href*="bid="]')?.attributes['href'];
    final detailId = Uri.tryParse(detailLink ?? '')?.queryParameters['bid'];
    if (detailTitle.isNotEmpty && detailId != null && int.tryParse(detailId) != null) {
      return [NovelCover(detailTitle, ImageUrlHelper.normalize(content.querySelector('img')?.attributes['src'] ?? ''), detailId)];
    }

    // 同一本书的封面和文字通常各有一个链接，不依赖卡片的内联尺寸。
    final books = <String, NovelCover>{};
    for (final link in content.querySelectorAll('a[href]')) {
      final uri = Uri.tryParse(link.attributes['href']!);
      if (uri == null) continue;
      final id =
          RegExp(r'(?:^|/)book/(\d+)\.htm[l]?$').firstMatch(uri.path)?.group(1) ??
          (uri.path.endsWith('articleinfo.php') ? uri.queryParameters['id'] ?? uri.queryParameters['aid'] : null);
      if (id == null || int.tryParse(id) == null) continue;
      final image = link.querySelector('img');
      final previous = books[id];
      final title = [
        previous?.title,
        link.attributes['title'],
        link.text,
        image?.attributes['alt'],
      ].whereType<String>().map((s) => s.trim()).firstWhere((s) => s.isNotEmpty, orElse: () => '');
      final src = image?.attributes['data-src'] ?? image?.attributes['src'];
      books[id] = NovelCover(title, src == null ? previous?.imageUrl : ImageUrlHelper.normalize(src), id);
    }
    final results = books.values.where((book) => book.title.isNotEmpty).toList();
    if (results.isNotEmpty || noResults.hasMatch(content.text)) return results;
    throw FormatException(_describeUnexpectedPage(document, '无法识别搜索结果页，请稍后重试'));
  }

  static Content getContent(String html) {
    // 解析HTML并提取核心内容
    Document document = parse(html);
    if (isError(html)) {
      throw FormatException(_describeUnexpectedPage(document, '获取章节内容失败'));
    }
    Element? contentElement = document.getElementById('content');
    if (contentElement == null) {
      throw FormatException(_describeUnexpectedPage(document, '未能解析章节正文（缺少 content 节点）'));
    }

    contentElement.querySelectorAll('ul#contentdp').forEach((e) => e.remove());
    final imgSrcList = <String>[];
    for (final img in contentElement.querySelectorAll('img')) {
      for (final attribute in ['data-src', 'data-original', 'src']) {
        final url = ImageUrlHelper.normalize(img.attributes[attribute] ?? '');
        if (url.isEmpty) continue;
        imgSrcList.add(url);
        break;
      }
    }
    // 去除文本首尾的空行（核心处理）
    // 正则说明：^[\n\s]* 匹配开头的所有换行/空白；[\n\s]*$ 匹配结尾的所有换行/空白
    String trimmedText = contentElement.text.replaceAll(RegExp(r'^[\n\s]*|[\n\s]*$'), '');

    // 按空行分割成段落列表（兼容含空格的空行）
    List<String> paragraphs = trimmedText.split(RegExp(r'\n\s*\n'));

    // 处理每个段落，仅第一行加缩进
    List<String> processedParagraphs = paragraphs.map((paragraph) {
      String trimmedPara = paragraph.trim();
      if (trimmedPara.isEmpty) {
        return '';
      }
      List<String> lines = paragraph.split('\n');
      if (lines.isNotEmpty) {
        lines[0] = '   ${lines[0]}'; // 仅首行加3个空格
      }
      return lines.join('\n');
    }).toList();

    // 拼接段落，保留段落间空行，确保最终文本无首尾空行
    String finalText = processedParagraphs.join('\n\n').trim();

    // 从纯文本中移除图片链接
    for (var src in imgSrcList) {
      finalText = finalText.replaceAll(src, '');
    }

    return Content(text: finalText, images: imgSrcList);
  }
}
