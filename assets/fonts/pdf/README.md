# PDF Fonts

- **Noto Sans** (Regular and Bold) by The Noto Project Authors.
- License: SIL Open Font License, Version 1.1 (`OFL-1.1`).
- Sources:
  - https://raw.githubusercontent.com/notofonts/notofonts.github.io/main/fonts/NotoSans/hinted/ttf/NotoSans-Regular.ttf
  - https://raw.githubusercontent.com/notofonts/notofonts.github.io/main/fonts/NotoSans/hinted/ttf/NotoSans-Bold.ttf

These static TTFs are registered as Flutter assets and embedded into generated
PDFs by `lib/core/pdf/pdf_theme.dart`. They are not registered as a Flutter
`fonts:` family. Replace them only with other OFL-compatible static TTF files.
