import 'package:url_launcher/url_launcher.dart';

import '../services/app_toast.dart';

/// A single segment of plain text or a parsed hyperlink.
class LinkTextSegment {
  final String text;
  final Uri? uri;

  const LinkTextSegment({required this.text, this.uri});

  bool get isLink => uri != null;
}

/// Utilities for detecting, normalizing, and launching external web URLs.
class LinkUtils {
  LinkUtils._();

  /// Common TLDs accepted for bare domains (without `http(s)://` or `www.`).
  /// Explicit `http(s)://` and `www.` URLs accept any 2-24 letter TLD.
  static const Set<String> _bareDomainTlds = {
    // Generic & popular
    'com', 'org', 'net', 'edu', 'gov', 'mil', 'int', 'info', 'biz',
    'io', 'co', 'app', 'dev', 'me', 'ai', 'gg', 'tv', 'fm', 'so',
    'sh', 'vc', 'cc', 'xyz', 'site', 'online', 'store', 'shop',
    'club', 'fun', 'live', 'page', 'link', 'click', 'pro', 'tech',
    'art', 'nyc', 'party', 'events', 'event', 'tickets', 'ticket',
    'rsvp', 'social', 'chat', 'meet', 'cafe', 'bar', 'pub', 'menu',
    'food', 'games', 'game', 'music', 'video', 'photos', 'photo',
    'map', 'maps', 'cloud', 'space', 'world', 'today', 'news',
    'blog', 'wiki', 'docs', 'design', 'studio', 'house', 'place',
    'guide', 'city', 'life', 'work', 'team', 'group', 'family',
    'fyi', 'lol', 'run', 'fit', 'golf', 'ski', 'beer', 'wine',
    'pizza', 'coffee', 'kitchen', 'restaurant', 'theater', 'museum',
    'gallery', 'show', 'band', 'film', 'movie',
    // Country / shortener TLDs frequently shared in invites
    'us', 'uk', 'ca', 'au', 'nz', 'de', 'fr', 'es', 'it', 'nl',
    'jp', 'kr', 'in', 'mx', 'br', 'eu', 'ch', 'se', 'no', 'ie',
    'sg', 'hk', 'tw', 'ly', 'gl', 'be', 'ma', 'ee', 'to', 'is',
    'at', 'im', 'id',
  };

  /// English-word / ambiguous TLDs that frequently collide with casual mobile
  /// period typos (e.g. "way.to", "text.me", "go.in", "good.bar"). Bare
  /// matches using these TLDs require an explicit path or query string
  /// (e.g. `lu.ma/party`, `tfti.to/abc`).
  static const Set<String> _pathRequiredBareTlds = {
    'to', 'in', 'is', 'it', 'me', 'be', 'so', 'at', 'no', 'us', 'id', 'im',
    'bar', 'pub', 'fun', 'live', 'party', 'work', 'team', 'group', 'family',
    'food', 'game', 'games', 'music', 'video', 'photo', 'photos', 'map',
    'maps', 'cloud', 'space', 'world', 'today', 'news', 'blog', 'docs',
    'design', 'studio', 'house', 'place', 'guide', 'city', 'life', 'run',
    'fit', 'golf', 'ski', 'beer', 'wine', 'pizza', 'coffee', 'kitchen',
    'restaurant', 'theater', 'museum', 'gallery', 'show', 'band', 'film',
    'movie', 'art', 'club', 'page', 'link', 'click', 'pro', 'tech', 'chat',
    'meet', 'cafe', 'menu', 'event', 'events', 'ticket', 'tickets', 'social',
    'store', 'shop', 'site', 'online', 'lol', 'fyi', 'ma',
  };

  /// Matches either:
  /// 1) Explicit `http(s)://...` URLs
  /// 2) `www....` URLs
  /// 3) Bare domain URLs (`domain.tld` with optional port/path/query/fragment),
  ///    excluding email addresses (including multi-dot local parts) and tokens
  ///    attached to preceding word chars.
  static final RegExp _candidateUrlRegExp = RegExp(
    r'(?<![a-zA-Z0-9_@./-])('
    r'(?:https?:\/\/(?:www\.)?|www\.)[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*\.[a-zA-Z]{2,24}(?::\d{1,5})?(?:[\/?#][^\s<>]*)?'
    r'|'
    r'(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+([a-zA-Z]{2,24})(?![a-zA-Z0-9_@]|\.[a-zA-Z0-9])(?::\d{1,5})?(?:[\/?#][^\s<>]*)?'
    r')',
    caseSensitive: false,
  );

  static final RegExp _explicitSchemeRegExp = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:');

  static const String _alwaysStripTrailing = '.,;:!?\'"”’…>';

  /// Splits [text] into an ordered list of plain text and hyperlink segments.
  static List<LinkTextSegment> parseTextSegments(String text) {
    if (text.isEmpty) return const [];

    final List<LinkTextSegment> segments = [];
    int previousEnd = 0;

    for (final match in _candidateUrlRegExp.allMatches(text)) {
      final int start = match.start;
      final String rawMatch = match.group(0)!;
      final String cleaned = _stripTrailingPunctuation(rawMatch);
      if (cleaned.isEmpty) continue;

      final bool isExplicit = _hasExplicitPrefix(cleaned);
      if (!isExplicit && !_isValidBareDomainMatch(cleaned)) {
        continue;
      }

      final int cleanedEnd = start + cleaned.length;
      if (!isExplicit && _isPartOfEmailToken(text, start, cleanedEnd)) {
        continue;
      }

      final Uri? uri = normalizeUri(cleaned);
      if (uri == null) continue;

      if (start > previousEnd) {
        segments.add(LinkTextSegment(text: text.substring(previousEnd, start)));
      }
      segments.add(LinkTextSegment(text: cleaned, uri: uri));
      previousEnd = cleanedEnd;
    }

    if (previousEnd < text.length) {
      segments.add(LinkTextSegment(text: text.substring(previousEnd)));
    }

    return segments;
  }

  /// Normalizes a detected URL string into an `http`/`https` [Uri].
  static Uri? normalizeUri(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    final bool hasHttpScheme =
        lower.startsWith('http://') || lower.startsWith('https://');

    // Reject explicit non-HTTP schemes like `tel:`, `mailto:`, `javascript:`,
    // `file://`, `data:`, etc. rather than wrapping them with `https://`.
    if (!hasHttpScheme && _explicitSchemeRegExp.hasMatch(trimmed)) {
      return null;
    }

    final withScheme = hasHttpScheme ? trimmed : 'https://$trimmed';

    final uri = Uri.tryParse(withScheme);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !uri.host.contains('.')) {
      return null;
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return null;
    }
    // Reject userinfo phishing URLs like `https://trusted.com@evil.com`.
    if (uri.userInfo.isNotEmpty) {
      return null;
    }
    if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
      return null;
    }
    return uri;
  }

  /// Launches [uri] in the external default browser (new tab on Web), falling
  /// back to [LaunchMode.platformDefault]. Only allows `http` and `https` URIs.
  /// Shows an [AppToast.error] if the URI is invalid or launch fails.
  static Future<bool> launchExternalUrl(
    Uri uri, {
    Future<bool> Function(Uri uri, {LaunchMode mode})? launcher,
  }) async {
    final bool isAllowedScheme = uri.scheme == 'http' || uri.scheme == 'https';
    if (!isAllowedScheme || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      AppToast.error('Could not open link.');
      return false;
    }

    final launch = launcher ??
        (Uri target, {LaunchMode mode = LaunchMode.platformDefault}) =>
            launchUrl(target, mode: mode);
    try {
      if (await launch(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
      if (await launch(uri, mode: LaunchMode.platformDefault)) {
        return true;
      }
    } catch (_) {
      // Fall through to error toast below.
    }
    AppToast.error('Could not open link.');
    return false;
  }

  static bool _hasExplicitPrefix(String candidate) {
    final lower = candidate.toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('www.');
  }

  static bool _isValidBareDomainMatch(String candidate) {
    // Extract the host before any port, path, query, or fragment.
    final hostPart = candidate.split(RegExp(r'[/?#:]')).first;
    final parts = hostPart.split('.');
    if (parts.length < 2) return false;

    final tld = parts.last;
    final lowerTld = tld.toLowerCase();
    if (!_bareDomainTlds.contains(lowerTld)) {
      return false;
    }

    // Avoid false positives on missing spaces after periods in sentences like
    // "Join the party.Live music at 8" where TLD is capitalized while the host
    // isn't all-caps.
    final bool tldIsLower = tld == lowerTld;
    final bool hostIsAllUpper = hostPart == hostPart.toUpperCase();
    if (!tldIsLower && !hostIsAllUpper) {
      return false;
    }

    // For ambiguous English-word / 2-letter TLDs (e.g. "way.to", "text.me"),
    // require a path or query component (e.g. "lu.ma/party", "tfti.me?x=1").
    if (_pathRequiredBareTlds.contains(lowerTld)) {
      final bool hasPathOrQuery =
          candidate.contains('/') || candidate.contains('?');
      if (!hasPathOrQuery) {
        return false;
      }
    }

    return true;
  }

  static bool _isPartOfEmailToken(String text, int start, int end) {
    int tokenStart = start;
    while (tokenStart > 0 && !_isWhitespace(text.codeUnitAt(tokenStart - 1))) {
      tokenStart--;
    }
    int tokenEnd = end;
    while (tokenEnd < text.length && !_isWhitespace(text.codeUnitAt(tokenEnd))) {
      tokenEnd++;
    }
    final token = text.substring(tokenStart, tokenEnd);
    return token.contains('@');
  }

  static bool _isWhitespace(int codeUnit) =>
      codeUnit == 0x20 ||
      codeUnit == 0x09 ||
      codeUnit == 0x0A ||
      codeUnit == 0x0D;

  static String _stripTrailingPunctuation(String input) {
    String result = input;
    while (result.isNotEmpty) {
      final lastChar = result[result.length - 1];
      if (_alwaysStripTrailing.contains(lastChar)) {
        result = result.substring(0, result.length - 1);
      } else if (lastChar == ')' && _hasUnmatchedClosing(result, '(', ')')) {
        result = result.substring(0, result.length - 1);
      } else if (lastChar == ']' && _hasUnmatchedClosing(result, '[', ']')) {
        result = result.substring(0, result.length - 1);
      } else if (lastChar == '}' && _hasUnmatchedClosing(result, '{', '}')) {
        result = result.substring(0, result.length - 1);
      } else {
        break;
      }
    }
    return result;
  }

  static bool _hasUnmatchedClosing(String text, String open, String close) {
    int opens = 0;
    int closes = 0;
    for (int i = 0; i < text.length; i++) {
      if (text[i] == open) opens++;
      if (text[i] == close) closes++;
    }
    return closes > opens;
  }
}
