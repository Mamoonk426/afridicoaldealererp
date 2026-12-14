import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;

const notoSansRegularAsset = 'assets/fonts/pdf/NotoSans-Regular.ttf';
const notoSansBoldAsset = 'assets/fonts/pdf/NotoSans-Bold.ttf';

Future<pw.ThemeData>? _cachedTheme;

/// Loads the ERP PDF theme once and reuses it for every generated document.
///
/// The bundled Noto Sans TTFs provide Unicode coverage for characters such as
/// em dashes, bullets, and multiplication signs that the built-in Helvetica
/// cannot render.
Future<pw.ThemeData> loadErpPdfTheme() {
  return _cachedTheme ??= _loadTheme();
}

Future<pw.ThemeData> _loadTheme() async {
  final regular = await rootBundle.load(notoSansRegularAsset);
  final bold = await rootBundle.load(notoSansBoldAsset);
  return pw.ThemeData.withFont(
    base: pw.Font.ttf(regular),
    bold: pw.Font.ttf(bold),
  );
}
