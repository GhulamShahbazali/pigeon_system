import 'dart:async';
import 'package:flutter/material.dart';
import '../localization/app_strings.dart';
import '../result/result.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_search_field.dart';

/// Search screen: a search box over results loaded from the server.
///
/// [load] gets the trimmed query without a leading "@"; an empty query should
/// return what to show before the user types.
class SearchPage<T> extends StatefulWidget {
  final String title;
  final String hint;
  final Future<Result<T>> Function(String query) load;
  final Widget Function(BuildContext context, String query, T data) builder;

  /// Optional filter row under the box. Changing [filterKey] reloads.
  final Widget? filters;
  final Object? filterKey;

  const SearchPage({
    super.key,
    required this.title,
    required this.hint,
    required this.load,
    required this.builder,
    this.filters,
    this.filterKey,
  });

  @override
  State<SearchPage<T>> createState() => _SearchPageState<T>();
}

class _SearchPageState<T> extends State<SearchPage<T>> {
  final _controller = TextEditingController();
  Timer? _debounce;

  /// Only the newest request may update the screen.
  int _request = 0;
  bool _loading = true;
  String? _error;

  /// Last results, with the query they belong to.
  ({String query, T data})? _shown;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SearchPage<T> old) {
    super.didUpdateWidget(old);
    if (old.filterKey != widget.filterKey) {
      _shown = null;
      _load();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _load() async {
    _debounce?.cancel();
    final request = ++_request;
    final query = _controller.text.trim().replaceFirst(RegExp('^@'), '');
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await widget.load(query);
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      res.when(
        success: (data) => _shown = (query: query, data: data),
        failure: (message, _) {
          _shown = null;
          _error = message;
        },
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final shown = _shown;
    return Scaffold(
      backgroundColor: AppColors.card,
      appBar: AppBar(
        backgroundColor: AppColors.card,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: AppColors.ink),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(widget.title, style: AppTextStyles.h3),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: AppSearchField(controller: _controller, hint: widget.hint, onChanged: _onChanged, autofocus: true),
            ),
            if (widget.filters != null) Align(alignment: AlignmentDirectional.centerStart, child: widget.filters),
            SizedBox(
              height: 2,
              child: _loading && shown != null
                  ? const LinearProgressIndicator(color: AppColors.brand, backgroundColor: Colors.transparent)
                  : null,
            ),
            Expanded(
              child: shown != null
                  ? widget.builder(context, shown.query, shown.data)
                  : _error == null
                      ? const Center(child: CircularProgressIndicator(color: AppColors.brand))
                      : Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(s.couldNotLoad, style: AppTextStyles.bodyBold),
                              const SizedBox(height: 4),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32),
                                child: Text(_error!, style: AppTextStyles.caption, textAlign: TextAlign.center),
                              ),
                              TextButton(onPressed: _load, child: Text(s.retry)),
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Nothing found" message for a [SearchPage].
class SearchEmpty extends StatelessWidget {
  final String message;
  const SearchEmpty(this.message, {super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const Icon(Icons.search_off_rounded, size: 48, color: AppColors.mut),
              const SizedBox(height: 12),
              Text(message, style: AppTextStyles.bodyBold.copyWith(color: AppColors.ink2), textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
