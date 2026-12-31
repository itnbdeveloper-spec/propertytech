import 'package:flutter/foundation.dart';

import 'app_env.dart';

class AppConfig {
  static const String publicShareBaseUrl = "https://propkart.nbpropertytech.com/share";
  static const String backupShareBaseUrl = "https://propkart.nbpropertytech.com/share";

  /// Local sessions live on the local API, so the link has to open this app.
  static String get shareLinkBase {
    if (kIsWeb && AppEnv.isLocal) {
      final origin = Uri.base.origin;
      if (origin.isNotEmpty && !origin.startsWith('file:')) {
        return '$origin/share';
      }
    }
    return publicShareBaseUrl;
  }
}
