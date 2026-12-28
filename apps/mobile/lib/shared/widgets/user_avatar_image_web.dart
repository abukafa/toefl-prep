import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

final Set<String> _registeredAvatarViews = <String>{};

Widget buildAvatarNetworkImage({
  required String url,
  required double size,
  required Widget fallback,
}) {
  final viewType = 'toefl-avatar-${url.hashCode}-${size.round()}';
  if (_registeredAvatarViews.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int _) {
      final img = web.HTMLImageElement()
        ..src = url
        ..referrerPolicy = 'no-referrer'
        ..alt = 'Profile avatar';
      img.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'cover'
        ..borderRadius = '50%'
        ..display = 'block';
      img.onerror = ((web.Event _) {
        img.style.display = 'none';
      }).toJS;
      return img;
    });
  }

  return SizedBox(
    width: size,
    height: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        fallback,
        IgnorePointer(child: HtmlElementView(viewType: viewType)),
      ],
    ),
  );
}
