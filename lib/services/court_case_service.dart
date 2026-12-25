import 'dart:convert';

import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart' as dom;
import 'package:http/http.dart' as http;

import '../models/case_profile.dart';

class CourtCaseException implements Exception {
  final String message;
  const CourtCaseException(this.message);
  @override
  String toString() => message;
}

class CourtCaseSession {
  final String token;
  final String cookie;
  const CourtCaseSession({required this.token, required this.cookie});
}

class CaseResult {
  final String caseCode;
  final CaseProfile? profile;
  final String? error;
  final bool loading;

  const CaseResult({
    required this.caseCode,
    this.profile,
    this.error,
    this.loading = false,
  });

  CaseResult copyWith({
    CaseProfile? profile,
    String? error,
    bool? loading,
    bool clearError = false,
    bool clearProfile = false,
  }) {
    return CaseResult(
      caseCode: caseCode,
      profile: clearProfile ? null : (profile ?? this.profile),
      error: clearError ? null : (error ?? this.error),
      loading: loading ?? this.loading,
    );
  }
}

class CourtCaseService {
  CourtCaseService({http.Client? client, String? baseUrl, String? sessionUrl})
      : _client = client ?? http.Client(),
        _postUri = Uri.parse(baseUrl ?? _defaultPostUrl),
        _sessionUri = Uri.parse(sessionUrl ?? _defaultSessionUrl);

  static const _defaultPostUrl = 'https://cases.districtcourtssindh.gos.pk/case-profile';
  static const _defaultSessionUrl = 'https://cases.districtcourtssindh.gos.pk/';

  final http.Client _client;
  final Uri _postUri;
  final Uri _sessionUri;

  static const _headers = {
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'User-Agent': 'Mozilla/5.0 (compatible; CourtCaseApp/1.0)',
  };

  Future<CourtCaseSession> fetchSession() async {
    final res = await _client.get(_sessionUri, headers: _headers).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw CourtCaseException('Failed to load session page (HTTP ${res.statusCode}).');
    }
    final cookie = _extractCookie(res.headers);
    final token = extractToken(res.body);
    if (token == null || token.isEmpty) {
      throw CourtCaseException('Could not find a session token (_token) on the page.');
    }
    // Cookie may be empty on some setups; proceed either way.
    return CourtCaseSession(token: token, cookie: cookie);
  }

  Future<CaseProfile> fetchCaseProfile(String caseCode, {CourtCaseSession? session}) async {
    final code = caseCode.trim();
    if (code.isEmpty) {
      throw const CourtCaseException('Case code is empty.');
    }
    final sess = session ?? await fetchSession();
    final res = await _client
        .post(
          _postUri,
          headers: {
            ..._headers,
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'Origin': _postUri.origin,
            'Referer': _sessionUri.toString(),
            'X-Requested-With': 'XMLHttpRequest',
            if (sess.cookie.isNotEmpty) 'Cookie': sess.cookie,
          },
          body: {
            '_token': sess.token,
            'casecode': code,
          },
          encoding: utf8,
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode != 200) {
      throw CourtCaseException('Request failed for $code (HTTP ${res.statusCode}).');
    }
    final body = res.body;
    // Heuristic: expired/invalid session often returns login page or error.
    if (body.contains('name="_token"') && !body.contains('Case Detail')) {
      throw const CourtCaseException('Session expired or invalid. Please try again.');
    }
    return parseCaseProfileHtml(body, requestedCaseCode: code);
  }

  Future<List<CaseResult>> fetchProfiles(List<String> caseCodes) async {
    final codes = caseCodes.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (codes.isEmpty) return [];
    final session = await fetchSession();
    final results = <CaseResult>[];
    for (final code in codes) {
      try {
        final profile = await fetchCaseProfile(code, session: session);
        results.add(CaseResult(caseCode: code, profile: profile));
      } catch (e) {
        results.add(CaseResult(caseCode: code, error: _friendlyError(e)));
      }
    }
    return results;
  }

  static String _friendlyError(Object e) {
    if (e is CourtCaseException) return e.message;
    final s = e.toString();
    if (s.contains('TimeoutException')) return 'Request timed out. Please try again.';
    return 'Failed to fetch case: $s';
  }

  static String _extractCookie(Map<String, String> headers) {
    // Dart http folds set-cookie headers into a comma-joined string, which breaks on Expires dates.
    // Prefer extracting known Laravel cookie names directly.
    final raw = headers['set-cookie'];
    if (raw == null || raw.isEmpty) return '';
    final map = <String, String>{};

    for (final name in ['XSRF-TOKEN', 'laravel_session']) {
      final m = RegExp('$name=([^;,\\r\\n]+)').firstMatch(raw);
      if (m != null) map[name] = '$name=${m.group(1)!.trim()}';
    }
    // Also pick up any "*session*" cookie names.
    for (final m in RegExp(r'([A-Za-z0-9_\-]*session[A-Za-z0-9_\-]*)=([^;,]+)').allMatches(raw)) {
      final name = m.group(1)!;
      final lower = name.toLowerCase();
      if (lower == 'expires' || lower == 'max-age') continue;
      map[name] = '$name=${m.group(2)!.trim()}';
    }

    if (map.isNotEmpty) return map.values.join('; ');

    // Fallback heuristic.
    final parts = raw.split(',');
    for (final part in parts) {
      final trimmed = part.trim();
      final semi = trimmed.indexOf(';');
      final pair = (semi == -1 ? trimmed : trimmed.substring(0, semi)).trim();
      final lower = pair.toLowerCase();
      if (pair.contains('=') &&
          !lower.startsWith('expires=') &&
          !lower.startsWith('path=') &&
          !lower.startsWith('domain=') &&
          !lower.startsWith('samesite=') &&
          !lower.startsWith('max-age=') &&
          !lower.startsWith('secure=') &&
          !lower.startsWith('httponly=')) {
        final idx = pair.indexOf('=');
        if (idx > 0) map[pair.substring(0, idx).trim()] = pair;
      }
    }
    return map.values.join('; ');
  }

  static String? extractToken(String html) {
    final doc = html_parser.parse(html);
    final input = doc.querySelector('input[name="_token"]');
    final value = input?.attributes['value'];
    if (value != null && value.trim().isNotEmpty) return value.trim();
    final match = RegExp(r'name=["\x27]_token["\x27]\s+value=["\x27]([^"\x27]+)["\x27]').firstMatch(html);
    return match?.group(1)?.trim();
  }

  static CaseProfile parseCaseProfileHtml(String html, {String requestedCaseCode = ''}) {
    final doc = html_parser.parse(html);
    if (!html.contains('Case Detail') && doc.querySelector('table') == null) {
      throw const CourtCaseException('Unexpected response: case details not found.');
    }

    final caseTable = _findTableByHeader(doc, 'Case Detail');
    final crimeTable = _findTableByHeader(doc, 'Crime Detail');
    final diaryTable = _findDiaryTable(doc);

    final caseMap = caseTable != null ? _extractLabelValueMap(caseTable) : <String, String>{};
    final crimeMap = crimeTable != null ? _extractLabelValueMap(crimeTable) : <String, String>{};

    final caseNoCell = _findCellByLabel(caseTable, 'Case No');
    final caseNoText = _clean(caseNoCell?.text ?? caseMap['Case No'] ?? '');
    final smallCode = _clean(caseNoCell?.querySelector('small')?.text ?? '');
    final caseCode = smallCode.isNotEmpty ? smallCode : requestedCaseCode;
    final caseTitle = _extractCaseTitle(caseNoCell);
    final scannedStatus = _clean(caseNoCell?.querySelector('.badge')?.text ?? '');

    final crime = (crimeMap.isEmpty && crimeTable == null)
        ? null
        : CrimeDetail(
            firNo: _clean(crimeMap['Fir No'] ?? ''),
            lastNextHearing: _clean(crimeMap['Last/Next Hearing Date'] ?? crimeMap['Last/Next Hearing'] ?? ''),
          );

    final diaries = _parseDiaries(diaryTable);

    return CaseProfile(
      caseCode: caseCode,
      caseNo: caseNoText,
      caseTitle: caseTitle,
      court: _clean(caseMap['Court'] ?? ''),
      advocate1: _clean(caseMap['Advocate 1'] ?? ''),
      advocate2: _clean(caseMap['Advocate 2'] ?? ''),
      underSection: _clean(caseMap['Under Section'] ?? ''),
      scannedStatus: scannedStatus,
      crime: (crime != null && (crime.firNo.isNotEmpty || crime.lastNextHearing.isNotEmpty)) ? crime : null,
      diaries: diaries,
    );
  }

  static dom.Element? _findTableByHeader(dom.Document doc, String headerText) {
    for (final table in doc.querySelectorAll('table')) {
      final headers = table.querySelectorAll('thead th, thead td');
      for (final h in headers) {
        if (_clean(h.text).toLowerCase().contains(headerText.toLowerCase())) {
          return table;
        }
      }
    }
    return null;
  }

  static dom.Element? _findDiaryTable(dom.Document doc) {
    // Prefer the table whose headers include S.No and Diary and Date.
    for (final table in doc.querySelectorAll('table')) {
      final hs = table.querySelectorAll('thead th').map((e) => _clean(e.text).toLowerCase()).toList();
      if (hs.contains('s.no') && hs.any((h) => h.contains('diary')) && hs.any((h) => h.contains('date'))) {
        return table;
      }
    }
    // Fallback: last table
    final tables = doc.querySelectorAll('table');
    return tables.isNotEmpty ? tables.last : null;
  }

  static Map<String, String> _extractLabelValueMap(dom.Element table) {
    final map = <String, String>{};
    final rows = table.querySelectorAll('tbody tr');
    for (final row in rows) {
      final cells = row.children.where((e) => e.localName == 'th' || e.localName == 'td').toList();
      for (var i = 0; i < cells.length; i++) {
        final cell = cells[i];
        if (cell.localName == 'th') {
          final label = _clean(cell.text);
          // Find next td
          dom.Element? valueCell;
          for (var j = i + 1; j < cells.length; j++) {
            if (cells[j].localName == 'td') {
              valueCell = cells[j];
              i = j; // skip consumed
              break;
            }
          }
          if (label.isNotEmpty && valueCell != null) {
            map[label] = _clean(valueCell.text);
          }
        }
      }
    }
    return map;
  }

  static dom.Element? _findCellByLabel(dom.Element? table, String label) {
    if (table == null) return null;
    for (final row in table.querySelectorAll('tbody tr')) {
      final cells = row.children.where((e) => e.localName == 'th' || e.localName == 'td').toList();
      for (var i = 0; i < cells.length; i++) {
        if (cells[i].localName == 'th' && _clean(cells[i].text).toLowerCase() == label.toLowerCase()) {
          for (var j = i + 1; j < cells.length; j++) {
            if (cells[j].localName == 'td') return cells[j];
          }
        }
      }
    }
    return null;
  }

  static String _extractCaseTitle(dom.Element? caseNoCell) {
    if (caseNoCell == null) return '';
    // Clone-like approach: take text but remove small and badge texts.
    final raw = caseNoCell.innerHtml;
    var s = raw
        .replaceAll(RegExp(r'<small[\s\S]*?</small>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<span[\s\S]*?</span>', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    // strip remaining tags
    s = s.replaceAll(RegExp(r'<[^>]+>'), ' ');
    final lines = s
        .split('\n')
        .map(_clean)
        .where((l) => l.isNotEmpty)
        .toList();
    return lines.isNotEmpty ? lines.first : _clean(caseNoCell.text);
  }

  static List<DiaryEntry> _parseDiaries(dom.Element? diaryTable) {
    if (diaryTable == null) return [];
    final rows = diaryTable.querySelectorAll('tbody tr');
    final entries = <DiaryEntry>[];
    for (final row in rows) {
      final cells = row.querySelectorAll('td');
      if (cells.length < 3) continue;
      final serial = _clean(cells[0].text);
      final diaryText = _cleanMultiline(cells[1].text);
      final date = _clean(cells[2].querySelector('kbd')?.text ?? cells[2].text);
      // skip completely empty rows
      if (serial.isEmpty && diaryText.isEmpty && date.isEmpty) continue;
      entries.add(DiaryEntry(serial: serial, date: date, text: diaryText));
    }
    return entries;
  }

  static String _clean(String? input) {
    if (input == null) return '';
    return input
        .replaceAll('\u00a0', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _cleanMultiline(String? input) {
    if (input == null) return '';
    var s = input.replaceAll('\u00a0', ' ').replaceAll('\r', '');
    // normalize weird characters that sometimes appear in source
    s = s.replaceAll(RegExp(r'[ \t]+'), ' ');
    s = s.replaceAll(RegExp(r' *\n *'), '\n');
    s = s.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return s.trim();
  }
}
