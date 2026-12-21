class ImageUrlHelper {
  static String normalize(String src) {
    final value = src.trim();
    if (value.isEmpty || value.startsWith('#') || value.startsWith('?')) return '';
    final uri = Uri.tryParse(value);
    if (uri == null || (uri.hasScheme && !['http', 'https'].contains(uri.scheme))) return '';
    final absolute = Uri.https('pic.wenku8.com', '/').resolveUri(uri);
    if (absolute.host.isEmpty || absolute.userInfo.isNotEmpty) return '';
    return absolute.replace(scheme: 'https').removeFragment().toString();
  }

  static String fallback(String url) {
    final normalized = normalize(url);
    final uri = Uri.parse(normalized);
    return uri.host == 'pic.777743.xyz' ? uri.replace(host: 'pic.wenku8.com').toString() : normalized;
  }
}
