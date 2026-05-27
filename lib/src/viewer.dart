import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jv_easy_pdf_viewer/jv_easy_pdf_viewer.dart';
import 'package:jv_easy_pdf_viewer/src/page_picker.dart';

/// Position of the page indicator chip.
enum IndicatorPosition { topLeft, topRight, bottomLeft, bottomRight }

/// A built-in PDF viewer widget.
///
/// ```dart
/// PDFViewer(document: document)
/// ```
///
/// Set [showSearch] to `true` (the default) to display a search icon that
/// lets users find text inside the PDF (iOS only; Android shows an
/// explanatory message).
class PDFViewer extends StatefulWidget {
  final PDFDocument document;
  final Color indicatorText;
  final Color indicatorBackground;
  final Color? pickerButtonColor;
  final Color? pickerIconColor;
  final IndicatorPosition indicatorPosition;
  final Widget numberPickerConfirmWidget;
  final bool showIndicator;
  final bool showPicker;
  final bool showNavigation;

  /// Show a search icon button that opens the in-document text search panel.
  /// Text search uses PDFKit on iOS. On Android a "not supported" notice is
  /// shown instead.
  final bool showSearch;

  final PDFViewerTooltip tooltip;
  final bool enableSwipeNavigation;
  final Axis? scrollDirection;
  final bool lazyLoad;
  final PageController? controller;
  final int? zoomSteps;
  final double? minScale;
  final double? maxScale;
  final double? panLimit;
  final ValueChanged<int>? onPageChanged;
  final Color? backgroundColor;
  final Function(double)? onZoomChanged;
  final bool? resizeToAvoidBottomInset;

  final Widget Function(
    BuildContext,
    int? pageNumber,
    int? totalPages,
    void Function({int page}) jumpToPage,
    void Function({int? page}) animateToPage,
  )?
  navigationBuilder;

  final Widget? progressIndicator;

  final Widget Function(BuildContext, int? pageNumber, int? totalPages)?
  indicatorBuilder;

  const PDFViewer({
    super.key,
    required this.document,
    this.scrollDirection,
    this.lazyLoad = true,
    this.indicatorText = Colors.white,
    this.indicatorBackground = Colors.black54,
    this.numberPickerConfirmWidget = const Text('OK'),
    this.showIndicator = true,
    this.showPicker = true,
    this.showNavigation = true,
    this.showSearch = true,
    this.enableSwipeNavigation = true,
    this.tooltip = const PDFViewerTooltip(),
    this.navigationBuilder,
    this.controller,
    this.indicatorPosition = IndicatorPosition.topRight,
    this.zoomSteps,
    this.minScale,
    this.maxScale,
    this.panLimit,
    this.progressIndicator,
    this.pickerButtonColor,
    this.pickerIconColor,
    this.onPageChanged,
    this.backgroundColor,
    this.indicatorBuilder,
    this.onZoomChanged,
    this.resizeToAvoidBottomInset = true,
  });

  @override
  State<PDFViewer> createState() => _PDFViewerState();
}

class _PDFViewerState extends State<PDFViewer> {
  bool _isLoading = true;
  late int _pageNumber;
  bool _swipeEnabled = true;
  List<PDFPage?>? _pages;
  late PageController _pageController;
  Duration animationDuration = const Duration(milliseconds: 200);
  final Curve animationCurve = Curves.easeIn;

  // ── Search state ───────────────────────────────────────────────────────────
  bool _searchActive = false;
  List<PDFSearchResult> _searchResults = <PDFSearchResult>[];
  int _currentMatchIndex = 0;
  bool _searchCaseSensitive = false;
  bool _searchWholeWord = false;
  bool _searchLoading = false;
  bool _searchNotSupported = false;
  bool _showResultsList = false;
  bool _searchFocused = false;
  late TextEditingController _searchController;
  late FocusNode _searchFocusNode;
  final List<String> _searchHistory = <String>[];
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _pages = List<PDFPage?>.filled(widget.document.count, null);
    _pageController = widget.controller ?? PageController();
    _pageNumber = _pageController.initialPage + 1;
    if (!widget.lazyLoad) _preloadPages();
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode()
      ..addListener(() {
        if (mounted) setState(() => _searchFocused = _searchFocusNode.hasFocus);
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pageNumber = _pageController.initialPage + 1;
    _isLoading = true;
    _pages = List<PDFPage?>.filled(widget.document.count, null);
    _loadPage();
  }

  @override
  void didUpdateWidget(PDFViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void onZoomChanged(double scale) {
    widget.onZoomChanged?.call(scale);
    if (scale != 1.0) {
      setState(() => _swipeEnabled = false);
    } else {
      setState(() => _swipeEnabled = true);
    }
  }

  Future<void> _preloadPages() async {
    int countvar = 1;
    for (final Null _ in List<dynamic>.filled(widget.document.count, null)) {
      final PDFPage data = await widget.document.get(
        page: countvar,
        onZoomChanged: onZoomChanged,
        zoomSteps: widget.zoomSteps,
        minScale: widget.minScale,
        maxScale: widget.maxScale,
        panLimit: widget.panLimit,
      );
      _pages![countvar - 1] = data;
      countvar++;
    }
  }

  Future<void> _loadPage() async {
    if (_pages![_pageNumber - 1] != null) return;
    setState(() => _isLoading = true);
    final PDFPage data = await widget.document.get(
      page: _pageNumber,
      onZoomChanged: onZoomChanged,
      zoomSteps: widget.zoomSteps,
      minScale: widget.minScale,
      maxScale: widget.maxScale,
      panLimit: widget.panLimit,
    );
    _pages![_pageNumber - 1] = data;
    if (mounted) setState(() => _isLoading = false);
  }

  void _animateToPage({int? page}) {
    _pageController.animateToPage(
      page ?? _pageNumber - 1,
      duration: animationDuration,
      curve: animationCurve,
    );
  }

  void _jumpToPage({int? page}) {
    _pageController.jumpToPage(page ?? _pageNumber - 1);
  }

  // ── Indicator ─────────────────────────────────────────────────────────────

  Widget _drawIndicator() {
    if (widget.indicatorBuilder != null) {
      return widget.indicatorBuilder!(
        context,
        _pageNumber,
        widget.document.count,
      );
    }

    final Widget chip = GestureDetector(
      onTap: widget.showPicker && widget.document.count > 1 ? _pickPage : null,
      child: Container(
        padding: const EdgeInsets.only(
          top: 4.0,
          left: 16.0,
          bottom: 4.0,
          right: 16.0,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4.0),
          color: widget.indicatorBackground,
        ),
        child: Text(
          '$_pageNumber/${widget.document.count}',
          style: TextStyle(
            color: widget.indicatorText,
            fontSize: 16.0,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );

    switch (widget.indicatorPosition) {
      case IndicatorPosition.topLeft:
        return Positioned(top: 20, left: 20, child: chip);
      case IndicatorPosition.topRight:
        return Positioned(top: 20, right: 20, child: chip);
      case IndicatorPosition.bottomLeft:
        return Positioned(bottom: 20, left: 20, child: chip);
      case IndicatorPosition.bottomRight:
        return Positioned(bottom: 20, right: 20, child: chip);
    }
  }

  void _pickPage() {
    showDialog<int>(
      context: context,
      builder: (BuildContext ctx) {
        return PagePicker(
          title: widget.tooltip.pick,
          maxValue: widget.document.count,
          initialValue: _pageNumber,
          numberPickerConfirmWidget: widget.numberPickerConfirmWidget,
        );
      },
    ).then((int? value) {
      if (value != null) {
        _pageNumber = value;
        _jumpToPage();
      }
    });
  }

  // ── Search logic ──────────────────────────────────────────────────────────

  void _openSearch() {
    setState(() {
      _searchActive = true;
      _searchResults = <PDFSearchResult>[];
      _currentMatchIndex = 0;
      _searchNotSupported = false;
      _showResultsList = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.requestFocus();
    });
  }

  void _closeSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _searchActive = false;
      _searchResults = <PDFSearchResult>[];
      _currentMatchIndex = 0;
      _searchLoading = false;
      _searchNotSupported = false;
      _showResultsList = false;
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _searchResults = <PDFSearchResult>[];
        _currentMatchIndex = 0;
        _searchNotSupported = false;
        _searchLoading = false;
        _showResultsList = false;
      });
      return;
    }
    setState(() => _searchLoading = true);
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      _performSearch(value.trim());
    });
  }

  Future<void> _performSearch(String query) async {
    if (!mounted || query.isEmpty) return;
    setState(() {
      _searchLoading = true;
      _searchNotSupported = false;
      _currentMatchIndex = 0;
    });

    final List<PDFSearchResult>? results = await widget.document.search(
      query,
      caseSensitive: _searchCaseSensitive,
      wholeWord: _searchWholeWord,
    );

    if (!mounted) return;

    if (results != null && results.isNotEmpty) {
      _searchHistory.remove(query);
      _searchHistory.insert(0, query);
      if (_searchHistory.length > 10) _searchHistory.removeLast();
    }

    setState(() {
      _searchLoading = false;
      if (results == null) {
        _searchNotSupported = true;
        _searchResults = <PDFSearchResult>[];
      } else {
        _searchResults = results;
        _searchNotSupported = false;
        if (results.isNotEmpty) {
          _currentMatchIndex = 0;
          final PDFSearchResult first = results.first;
          if (_pageNumber != first.page) {
            _pageNumber = first.page;
            _jumpToPage(page: first.page - 1);
            _loadPage();
          }
        }
      }
    });
  }

  void _navigateToMatch(int index) {
    if (_searchResults.isEmpty) return;
    final int clamped = index.clamp(0, _searchResults.length - 1);
    final PDFSearchResult match = _searchResults[clamped];
    setState(() => _currentMatchIndex = clamped);
    if (_pageNumber != match.page) {
      setState(() => _pageNumber = match.page);
      _jumpToPage(page: match.page - 1);
      _loadPage();
    }
  }

  void _nextMatch() {
    if (_searchResults.isEmpty) return;
    _navigateToMatch((_currentMatchIndex + 1) % _searchResults.length);
  }

  void _prevMatch() {
    if (_searchResults.isEmpty) return;
    _navigateToMatch(
      (_currentMatchIndex - 1 + _searchResults.length) % _searchResults.length,
    );
  }

  // ── Search UI ─────────────────────────────────────────────────────────────

  Widget _buildSearchButton() {
    return Positioned(
      top: 20,
      left: 20,
      child: GestureDetector(
        onTap: _openSearch,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: widget.indicatorBackground,
            borderRadius: BorderRadius.circular(4.0),
          ),
          child: Icon(Icons.search, color: widget.indicatorText, size: 20),
        ),
      ),
    );
  }

  Widget _buildSearchOverlay() {
    final bool showHistory =
        _searchFocused &&
        _searchController.text.isEmpty &&
        _searchHistory.isNotEmpty;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Material(
        elevation: 6,
        child: SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _buildSearchBarRow(),
              if (_searchNotSupported)
                _buildNotSupportedRow()
              else if (_searchLoading && _searchResults.isEmpty)
                const LinearProgressIndicator(minHeight: 2)
              else if (_searchResults.isNotEmpty)
                _buildSearchNavRow(),
              if (_showResultsList && _searchResults.isNotEmpty)
                const Divider(height: 1)
              else
                const SizedBox.shrink(),
              if (_showResultsList && _searchResults.isNotEmpty)
                _buildResultsList()
              else if (showHistory)
                _buildHistoryList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBarRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
      child: Row(
        children: <Widget>[
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Close search',
            onPressed: _closeSearch,
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              textInputAction: TextInputAction.search,
              onChanged: _onSearchChanged,
              onSubmitted: (String v) {
                final String q = v.trim();
                if (q.isNotEmpty) _performSearch(q);
              },
              decoration: InputDecoration(
                hintText: 'Search in document…',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Tooltip(
            message: 'Case sensitive',
            child: _optionChip('Aa', _searchCaseSensitive, () {
              setState(() => _searchCaseSensitive = !_searchCaseSensitive);
              final String q = _searchController.text.trim();
              if (q.isNotEmpty) _performSearch(q);
            }),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: 'Whole word',
            child: _optionChip('W', _searchWholeWord, () {
              setState(() => _searchWholeWord = !_searchWholeWord);
              final String q = _searchController.text.trim();
              if (q.isNotEmpty) _performSearch(q);
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchNavRow() {
    final int total = _searchResults.length;
    final int current = total == 0 ? 0 : _currentMatchIndex + 1;
    final int onThisPage = _searchResults
        .where((PDFSearchResult r) => r.page == _pageNumber)
        .length;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
      color: Colors.grey[100],
      child: Row(
        children: <Widget>[
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up, size: 20),
            tooltip: 'Previous match',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: total == 0 ? null : _prevMatch,
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down, size: 20),
            tooltip: 'Next match',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            onPressed: total == 0 ? null : _nextMatch,
          ),
          const SizedBox(width: 4),
          Expanded(
            child: total == 0
                ? Text(
                    'No results found',
                    style: TextStyle(color: Colors.grey[600], fontSize: 12),
                  )
                : RichText(
                    text: TextSpan(
                      style: TextStyle(color: Colors.grey[800], fontSize: 12),
                      children: <TextSpan>[
                        TextSpan(
                          text: '$current of $total',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (onThisPage > 0)
                          TextSpan(
                            text:
                                ' · $onThisPage match${onThisPage == 1 ? "" : "es"} on page',
                          ),
                      ],
                    ),
                  ),
          ),
          if (total > 0)
            IconButton(
              icon: Icon(
                _showResultsList ? Icons.expand_less : Icons.expand_more,
                size: 20,
              ),
              tooltip: _showResultsList ? 'Hide list' : 'Show all results',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: () =>
                  setState(() => _showResultsList = !_showResultsList),
            ),
        ],
      ),
    );
  }

  Widget _buildResultsList() {
    final String query = _searchController.text.trim();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 240),
      child: ListView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: _searchResults.length,
        itemBuilder: (BuildContext ctx, int i) {
          final PDFSearchResult match = _searchResults[i];
          final bool isSelected = i == _currentMatchIndex;
          return InkWell(
            onTap: () {
              setState(() {
                _showResultsList = false;
                _currentMatchIndex = i;
              });
              _navigateToMatch(i);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: isSelected ? Colors.blue.withValues(alpha: 0.08) : null,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? Colors.blue : Colors.grey[300],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'p.${match.page}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? Colors.white : Colors.grey[700],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: match.context.isNotEmpty
                        ? RichText(
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              style: TextStyle(
                                color: Colors.grey[800],
                                fontSize: 12,
                                height: 1.4,
                              ),
                              children: _highlightInContext(
                                match.context,
                                query,
                              ),
                            ),
                          )
                        : Text(
                            'Page ${match.page}',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 12,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHistoryList() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'Recent searches',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: _searchHistory.length,
              itemBuilder: (BuildContext ctx, int i) {
                return ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.history,
                    size: 18,
                    color: Colors.grey[500],
                  ),
                  title: Text(
                    _searchHistory[i],
                    style: const TextStyle(fontSize: 13),
                  ),
                  trailing: IconButton(
                    icon: Icon(
                      Icons.north_west,
                      size: 14,
                      color: Colors.grey[400],
                    ),
                    tooltip: 'Fill',
                    onPressed: () {
                      _searchController.text = _searchHistory[i];
                      _searchController.selection = TextSelection.collapsed(
                        offset: _searchHistory[i].length,
                      );
                      _onSearchChanged(_searchHistory[i]);
                    },
                  ),
                  onTap: () {
                    _searchController.text = _searchHistory[i];
                    _searchController.selection = TextSelection.collapsed(
                      offset: _searchHistory[i].length,
                    );
                    _performSearch(_searchHistory[i]);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotSupportedRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Row(
        children: <Widget>[
          const Icon(Icons.info_outline, color: Colors.orange, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Text search is available on iOS only. '
              'Android support requires a native PDF text layer.',
              style: TextStyle(color: Colors.grey[700], fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _optionChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: active ? Colors.blue : Colors.grey[200],
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: active ? Colors.blue : Colors.grey[400]!),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : Colors.grey[700],
          ),
        ),
      ),
    );
  }

  List<TextSpan> _highlightInContext(String text, String query) {
    if (query.isEmpty) return <TextSpan>[TextSpan(text: text)];
    final RegExp re = RegExp(
      RegExp.escape(query),
      caseSensitive: _searchCaseSensitive,
    );
    final List<TextSpan> spans = <TextSpan>[];
    int last = 0;
    for (final RegExpMatch m in re.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(m.start, m.end),
          style: const TextStyle(
            backgroundColor: Color(0xFFFFE57F),
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last)));
    }
    return spans.isEmpty ? <TextSpan>[TextSpan(text: text)] : spans;
  }

  // ── build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
      backgroundColor: widget.backgroundColor,
      body: Stack(
        children: <Widget>[
          PageView.builder(
            physics:
                _swipeEnabled && widget.enableSwipeNavigation && !_isLoading
                ? null
                : const NeverScrollableScrollPhysics(),
            onPageChanged: (int page) {
              setState(() => _pageNumber = page + 1);
              _loadPage();
              widget.onPageChanged?.call(page);
            },
            scrollDirection: widget.scrollDirection ?? Axis.horizontal,
            controller: _pageController,
            itemCount: _pages?.length ?? 0,
            itemBuilder: (BuildContext ctx, int index) => _pages![index] == null
                ? Center(
                    child:
                        widget.progressIndicator ??
                        const CircularProgressIndicator(),
                  )
                : _pages![index]!,
          ),
          if (widget.showIndicator && !_isLoading && !_searchActive)
            _drawIndicator(),
          if (widget.showSearch && !_isLoading && !_searchActive)
            _buildSearchButton(),
          if (_searchActive) _buildSearchOverlay(),
        ],
      ),
      floatingActionButton: widget.showPicker && widget.document.count > 1
          ? FloatingActionButton(
              elevation: 4.0,
              tooltip: widget.tooltip.jump,
              backgroundColor: widget.pickerButtonColor ?? Colors.blue,
              onPressed: _pickPage,
              child: Icon(
                Icons.view_carousel,
                color: widget.pickerIconColor ?? Colors.white,
              ),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: widget.showNavigation && widget.document.count > 1
          ? widget.navigationBuilder != null
                ? widget.navigationBuilder!(
                    context,
                    _pageNumber,
                    widget.document.count,
                    _jumpToPage,
                    _animateToPage,
                  )
                : BottomAppBar(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: IconButton(
                            icon: const Icon(Icons.first_page),
                            tooltip: widget.tooltip.first,
                            onPressed: _pageNumber == 1 || _isLoading
                                ? null
                                : () {
                                    _pageNumber = 1;
                                    _jumpToPage();
                                  },
                          ),
                        ),
                        Expanded(
                          child: IconButton(
                            icon: const Icon(Icons.chevron_left),
                            tooltip: widget.tooltip.previous,
                            onPressed: _pageNumber == 1 || _isLoading
                                ? null
                                : () {
                                    _pageNumber--;
                                    if (1 > _pageNumber) _pageNumber = 1;
                                    _animateToPage();
                                  },
                          ),
                        ),
                        if (widget.showPicker)
                          const Expanded(child: SizedBox())
                        else
                          const SizedBox(width: 1),
                        Expanded(
                          child: IconButton(
                            icon: const Icon(Icons.chevron_right),
                            tooltip: widget.tooltip.next,
                            onPressed:
                                _pageNumber == widget.document.count ||
                                    _isLoading
                                ? null
                                : () {
                                    _pageNumber++;
                                    if (widget.document.count < _pageNumber) {
                                      _pageNumber = widget.document.count;
                                    }
                                    _animateToPage();
                                  },
                          ),
                        ),
                        Expanded(
                          child: IconButton(
                            icon: const Icon(Icons.last_page),
                            tooltip: widget.tooltip.last,
                            onPressed:
                                _pageNumber == widget.document.count ||
                                    _isLoading
                                ? null
                                : () {
                                    _pageNumber = widget.document.count;
                                    _jumpToPage();
                                  },
                          ),
                        ),
                      ],
                    ),
                  )
          : const SizedBox(height: 0),
    );
  }
}
