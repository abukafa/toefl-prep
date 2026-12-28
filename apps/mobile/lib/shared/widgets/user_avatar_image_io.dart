import 'package:flutter/material.dart';

Widget buildAvatarNetworkImage({
  required String url,
  required double size,
  required Widget fallback,
}) {
  return Image.network(
    url,
    width: size,
    height: size,
    fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => fallback,
  );
}
