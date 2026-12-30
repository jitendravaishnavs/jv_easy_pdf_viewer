## 1.4.0

### Changed
- Upgraded to Flutter 3.50 / Dart 3.13+ (`sdk: ^3.13.0`, `flutter: ">=3.47.0"`).
- Upgraded direct dependencies to latest versions:
  - `flutter_cache_manager: ^3.6.0`
  - `path_provider: ^2.1.7`
  - `plugin_platform_interface: ^2.1.8`
- Modernized iOS Swift Package Manager & CocoaPods configuration:
  - Raised minimum iOS deployment target to `15.0` in `Package.swift`, `jv_easy_pdf_viewer.podspec`, and the example Xcode project.
  - Moved `PrivacyInfo.xcprivacy` into the SPM target sources and enabled it in both `Package.swift` and `jv_easy_pdf_viewer.podspec`.
  - Synced `jv_easy_pdf_viewer.podspec` version to `1.4.0`.
- Modernized Android Gradle configuration (matching Flutter 3.50.4):
  - Migrated plugin build script to `build.gradle.kts` with Gradle `9.5.0`, AGP `9.3.1`, Kotlin `2.4.20`, Java `17`, `compileSdk = 36`, and `minSdk = 24`.
  - Updated the example app to Gradle `9.5.0`, AGP `9.3.1`, Kotlin `2.4.20`, Java `17`, `flutter.ndkVersion`, `cupertino_icons: ^2.0.0`, and `flutter_lints: ^6.0.0`.

## 1.3.2
- Bumped package version to `1.3.2`.

## 1.3.1
- Added updated screenshot

## 1.3.0

### Added
- `PDFDocument.fromBytes(Uint8List bytes, {String? filename, bool clearPreviewCache})`
  for loading PDFs that are already held in memory.
- In-document text search on iOS:
  `PDFDocument.search(text, {caseSensitive, wholeWord})` uses PDFKit to search
  all pages and returns a `List<PDFSearchResult>`, with each entry holding a
  1-indexed page number and a context snippet around the match.
- `PDFSearchResult` model (`page`, `context`) is now exported from the top-level library.
- `PDFViewer.showSearch` (default `true`) adds an inline search overlay with
  debounced auto-search (400 ms), case-sensitive (`Aa`) and whole-word (`W`) toggles,
  previous/next match navigation, a result counter, expandable results list
  with highlighted context snippets, and search history for the last 10 queries.
- Android search stub: `search()` returns `null` on Android instead of throwing;
  the viewer shows a "not supported" notice.

### Changed
- Viewer UI simplified back to the original 4-button bottom navigation bar.
- `PDFDocument.getAll()` now streams pages 1 through N in order.
- URL-based examples now use a stable HTTPS sample PDF.
- iOS podspec version, summary, description, and source paths are synced with
  the package metadata.

### Fixed
- Removed an accidental double-assignment of `PDFDocument.count` in every
  loader.
- Use `Handler(Looper.getMainLooper())` on Android in place of the
  deprecated `Handler()` constructor.

### Platform
- iOS plugin source migrated to the Swift Package Manager layout (`Package.swift`)
  while retaining CocoaPods metadata for standard Flutter plugin publishing.
- CocoaPods integration removed from the example app.
- Dead `SwiftEasyPdfViewerPlugin.swift` template stub removed.
- Stale `flutter_advanced_networkimage` reference removed from README.
- `Function(double)` callback typedefs replaced with `ValueChanged<double>`.

## 1.2.3

- Linting issues

## 1.2.2

- Viewer page loading issue resolved

## 1.2.1

- Ios pdf loading issue

## 1.1.2

- ios method channel

## 1.1.1

- Readme file updated

## 1.1.0

- Ios compatibility

## 1.0.0

- Upgraded to latest version of flutter
