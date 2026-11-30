import 'package:flutter/material.dart';

import '../theme.dart';

class Cover extends StatelessWidget {
  final String? url;
  final double radius;
  const Cover({super.key, this.url, this.radius = 12});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.card,
      alignment: Alignment.center,
      child: const Icon(Icons.movie_filter, color: Colors.white24, size: 40),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null || url!.isEmpty
          ? placeholder
          : Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => placeholder),
    );
  }
}
