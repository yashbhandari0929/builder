import 'package:flutter/material.dart';

class OfflineStatusBar extends StatelessWidget {
  const OfflineStatusBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Completely removed refresh / reconnecting banner per user requirement
    return const SizedBox.shrink();
  }
}
