/// Accepts `example.com` as well as full addresses. Only web links are
/// allowed, so a note can never start another app or a phone call.
Uri? parseWebLink(String input) {
  final text = input.trim();
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null || !const {'http', 'https'}.contains(uri.scheme)) return null;
  return uri.host.contains('.') ? uri : null;
}

/// What the address bar opens: an address as typed, anything else as a search.
Uri addressOrSearch(String input) =>
    parseWebLink(input) ??
    Uri.https('www.google.com', '/search', {'q': input.trim()});
