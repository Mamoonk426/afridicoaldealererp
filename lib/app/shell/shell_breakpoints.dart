import 'package:flutter/material.dart';

abstract final class ShellBreakpoints {
  static const compact = 980.0;
  static const mobile = 600.0;

  static bool isCompact(BoxConstraints constraints) =>
      constraints.maxWidth < compact;

  static bool isMobile(BuildContext context, BoxConstraints constraints) =>
      constraints.maxWidth < mobile ||
      MediaQuery.sizeOf(context).shortestSide < mobile;
}
