import 'package:flutter/material.dart';

abstract final class ShellBreakpoints {
  static const desktop = 900.0;
  static const mobileSafety = 600.0;

  static bool isCompact(BoxConstraints constraints) =>
      constraints.maxWidth < desktop;

  static bool isMobile(BuildContext context, BoxConstraints constraints) =>
      constraints.maxWidth < mobileSafety ||
      MediaQuery.sizeOf(context).shortestSide < mobileSafety;
}
