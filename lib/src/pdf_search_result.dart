/// A single text-search hit inside a PDF document.
class PDFSearchResult {
  const PDFSearchResult({required this.page, required this.context});

  /// 1-indexed page number where the match was found.
  final int page;

  /// Up to ~160 characters of surrounding text with the match inside.
  /// May be empty for pages whose text layer is not extractable.
  final String context;

  factory PDFSearchResult.fromMap(Map<dynamic, dynamic> map) => PDFSearchResult(
    page: (map['page'] as num).toInt(),
    context: (map['context'] as String?) ?? '',
  );

  @override
  String toString() => 'PDFSearchResult(page: $page, context: "$context")';
}
