import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../domain/web_address.dart';

/// A small browser. Text selected on a page can be added to the note.
class BrowserPanel extends StatefulWidget {
  const BrowserPanel({
    required this.onClose,
    required this.onAddText,
    required this.onAddLink,
    super.key,
  });

  final VoidCallback onClose;
  final ValueChanged<String> onAddText;
  final void Function(String title, Uri address) onAddLink;

  @override
  State<BrowserPanel> createState() => _BrowserPanelState();
}

class _BrowserPanelState extends State<BrowserPanel> {
  static const _channel = 'LikhavatSelection';
  static const _maxSelection = 5000;

  /// Reports the selected text. The page may lose its selection as soon as a
  /// button outside it is touched, so the last one is remembered here.
  static const _watchSelection =
      '''
(() => {
  if (window.__likhavat) return;
  window.__likhavat = true;
  let timer;
  document.addEventListener('selectionchange', () => {
    clearTimeout(timer);
    timer = setTimeout(() => {
      const text = String(getSelection()).trim();
      if (text) $_channel.postMessage(text.slice(0, $_maxSelection));
    }, 150);
  });
})();
''';

  final _address = TextEditingController();
  late final WebViewController _web;

  /// Nothing is loaded until the user searches.
  bool _started = false;
  bool _loading = false;
  String? _error;
  String _selected = '';

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        _channel,
        onMessageReceived: (message) {
          final text = message.message.trim();
          if (!mounted || text.isEmpty) return;
          setState(
            () => _selected = text.length > _maxSelection
                ? text.substring(0, _maxSelection)
                : text,
          );
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          // Pages may not open other apps.
          onNavigationRequest: (request) =>
              const {
                'http',
                'https',
                'about',
              }.contains(Uri.tryParse(request.url)?.scheme)
              ? NavigationDecision.navigate
              : NavigationDecision.prevent,
          onPageStarted: (url) => _update(() {
            _loading = true;
            _error = null;
            _selected = '';
            _address.text = url;
          }),
          onPageFinished: (_) {
            _update(() => _loading = false);
            _web.runJavaScript(_watchSelection).ignore();
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? false) {
              _update(() {
                _loading = false;
                _error = 'This page could not be opened. Check the internet.';
              });
            }
          },
        ),
      );
  }

  void _update(VoidCallback change) {
    if (mounted) setState(change);
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  void _open(String input) {
    if (input.trim().isEmpty) return;
    setState(() => _started = true);
    _web.loadRequest(addressOrSearch(input));
  }

  Future<void> _addLink() async {
    final address = parseWebLink(await _web.currentUrl() ?? '');
    final title = await _web.getTitle();
    if (address == null || !mounted) return;
    widget.onAddLink(
      title == null || title.trim().isEmpty ? address.host : title.trim(),
      address,
    );
  }

  void _addText() {
    widget.onAddText(_selected);
    setState(() => _selected = '');
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) await _web.goBack();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        left: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Previous website',
                    onPressed: _started ? _back : null,
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _address,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _open,
                      onTap: () => _address.selection = TextSelection(
                        baseOffset: 0,
                        extentOffset: _address.text.length,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search the web',
                        isDense: true,
                        filled: true,
                        fillColor: scheme.surfaceContainer,
                        border: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(12)),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Add this page as a link',
                    onPressed: _started ? _addLink : null,
                    icon: const Icon(Icons.add_link),
                  ),
                  IconButton(
                    tooltip: 'Close browser',
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            if (_loading)
              const LinearProgressIndicator(minHeight: 2)
            else
              const Divider(height: 2),
            Expanded(
              child: switch (_error) {
                final String error => _message(Icons.wifi_off, error),
                _ when !_started => _message(
                  Icons.travel_explore,
                  'Search, select text on a page, then add it to your note.',
                ),
                _ => WebViewWidget(controller: _web),
              },
            ),
            if (_selected.isNotEmpty) _selectionBar(scheme),
          ],
        ),
      ),
    );
  }

  Widget _message(IconData icon, String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
          Text(text, textAlign: TextAlign.center),
        ],
      ),
    ),
  );

  Widget _selectionBar(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.all(10),
    child: Row(
      spacing: 10,
      children: [
        Expanded(
          child: Text(_selected, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        FilledButton.icon(
          onPressed: _addText,
          icon: const Icon(Icons.add),
          label: const Text('Add to note'),
        ),
      ],
    ),
  );
}
