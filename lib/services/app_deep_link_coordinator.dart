import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_navigator.dart';
import 'deep_link_parser.dart';

/// Subscribes to incoming URIs and pushes [ListingDetailScreen] via [appNavigatorKey].
class AppDeepLinkCoordinator {
  AppDeepLinkCoordinator._();
  static final AppDeepLinkCoordinator instance = AppDeepLinkCoordinator._();

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  void start() {
    if (kIsWeb) {
      return;
    }
    _sub ??= _appLinks.uriLinkStream.listen(_onUri);
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }

  void _onUri(Uri uri) {
    final String? id = DeepLinkParser.listingIdFromUri(uri);
    if (id == null || id.isEmpty) return;
    final NavigatorState? nav = appNavigatorKey.currentState;
    if (nav == null) return;
    nav.pushNamed('/listing-detail', arguments: id);
  }
}
