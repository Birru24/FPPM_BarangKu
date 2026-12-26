import 'dart:async';

import 'package:app_links/app_links.dart';

class AppLinkService {
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  void start(void Function(String kode) onInviteCode) {
    _appLinks.getInitialLink().then((uri) {
      final code = extractInviteCode(uri);
      if (code != null) onInviteCode(code);
    }).catchError((_) {});

    _sub = _appLinks.uriLinkStream.listen((uri) {
      final code = extractInviteCode(uri);
      if (code != null) onInviteCode(code);
    }, onError: (_) {});
  }

  static String? extractInviteCode(Uri? uri) {
    if (uri == null) return null;
    // barangku://daftar/x7k2p
    if (uri.scheme == 'barangku' && uri.host == 'daftar' && uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.first.trim();
    }
    // http://<host>/l/x7k2p
    final segs = uri.pathSegments;
    final idx = segs.indexOf('l');
    if (idx >= 0 && idx + 1 < segs.length) {
      return segs[idx + 1].trim();
    }
    return null;
  }

  void dispose() {
    _sub?.cancel();
  }
}
