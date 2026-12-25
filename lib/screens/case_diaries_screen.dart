import 'package:material_ui/material_ui.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/case_profile.dart';
import '../services/court_case_service.dart';

class CaseDiariesScreen extends StatefulWidget {
  const CaseDiariesScreen({super.key, this.service});

  final CourtCaseService? service;

  @override
  State<CaseDiariesScreen> createState() => _CaseDiariesScreenState();
}

class _CaseDiariesScreenState extends State<CaseDiariesScreen> {
  static const _lastCaseCodeKey = 'last_case_code';

  late final CourtCaseService _service;
  final TextEditingController _controller = TextEditingController();
  ScreenshotController screenshotController = ScreenshotController();

  CaseProfile? _profile;
  bool _loading = false;
  bool _sharing = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CourtCaseService();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadLastAndFetch());
  }

  Future<void> _loadLastAndFetch() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_lastCaseCodeKey)?.trim();
      if (saved != null && saved.isNotEmpty && mounted) {
        _controller.text = saved;
        setState(() {});
      }
    } catch (_) {
      // Ignore storage errors (e.g. plugin not registered during hot restart)
      // and fall back to the default case code.
    }
    await _fetch();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final code = _controller.text.trim();
    if (code.isEmpty) {
      setState(() {
        _message = 'Enter a case code to view the diary.';
        _messageIsError = false;
        _profile = null;
      });
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastCaseCodeKey, code);
    } catch (_) {
      // Ignore storage errors; fetching should still work.
    }

    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _message = null;
      _messageIsError = false;
      _profile = null;
    });

    const maxAttempts = 4; // 1 initial attempt + 3 retries
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final profile = await _service.fetchCaseProfile(code);
        if (!mounted) return;
        setState(() {
          _profile = profile;
          _loading = false;
        });
        return;
      } catch (e) {
        if (attempt == maxAttempts) {
          if (!mounted) return;
          setState(() {
            _message = e.toString().replaceFirst('Exception: ', '');
            _messageIsError = true;
            _loading = false;
          });
          return;
        }
        await Future.delayed(Duration(milliseconds: 500 * attempt));
      }
    }
  }

  Future<void> _shareCase() async {
    final profile = _profile;
    if (profile == null || _sharing) return;

    final box = context.findRenderObject() as RenderBox?;
    final origin = (box != null && box.hasSize)
        ? (box.localToGlobal(Offset.zero) & box.size)
        : const Rect.fromLTWH(1, 1, 1, 1);

    setState(() => _sharing = true);
    try {
      final bytes = await screenshotController.captureFromLongWidget(
        _ShareCaseImage(profile: profile, theme: Theme.of(context)),
        delay: const Duration(milliseconds: 100),
        pixelRatio: 6.0,
        context: context,
        constraints: const BoxConstraints(maxWidth: 900),
      );

      final code = profile.caseCode.isNotEmpty ? profile.caseCode : 'case';
      final file = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'case_$code.png',
      );
      await Share.shareXFiles([file], sharePositionOrigin: origin);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not share case: $e')));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.inversePrimary,
        title: const Text(
          'Court Case',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Share as image',
            onPressed: (_profile == null || _loading || _sharing)
                ? null
                : _shareCase,
            icon: _sharing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.share_outlined),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              height: 42,
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _fetch(),
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Enter case code',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear',
                          iconSize: 18,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _controller.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: theme.colorScheme.primary,
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(child: _buildBody(context)),
    );
  }

  Widget _buildBody(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Fetching case details...'),
          ],
        ),
      );
    }

    if (_message != null) {
      final isError = _messageIsError;
      final bg = isError
          ? theme.colorScheme.errorContainer
          : theme.colorScheme.surfaceContainerHighest;
      final fg = isError
          ? theme.colorScheme.onErrorContainer
          : theme.colorScheme.onSurfaceVariant;
      final icon = isError ? Icons.info_outline : Icons.search;

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: fg, size: 28),
                  const SizedBox(height: 10),
                  Text(
                    _message!,
                    style: theme.textTheme.bodyMedium?.copyWith(color: fg),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Search a case code to view the diary.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(10),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _CaseProfileView(profile: _profile!),
            ),
          ),
        ),
      ),
    );
  }
}

class _CaseProfileView extends StatelessWidget {
  const _CaseProfileView({required this.profile});
  final CaseProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: 'Case Detail', color: theme.colorScheme.primary),
        const SizedBox(height: 8),
        _InfoGrid(
          items: [
            _InfoItem(
              'Case No',
              profile.caseTitle.isNotEmpty ? profile.caseTitle : profile.caseNo,
            ),
            _InfoItem('Case Code', profile.caseCode),
            _InfoItem('Court', profile.court),
            _InfoItem('Advocate 1', profile.advocate1),
            _InfoItem(
              'Advocate 2',
              profile.advocate2.isEmpty ? '-' : profile.advocate2,
            ),
            _InfoItem('Under Section', profile.underSection),
            _InfoItem(
              'Status',
              profile.scannedStatus.isEmpty ? '-' : profile.scannedStatus,
            ),
          ],
        ),
        if (profile.crime != null) ...[
          const SizedBox(height: 16),
          _SectionTitle(title: 'Crime Detail', color: Colors.green.shade700),
          const SizedBox(height: 8),
          _InfoGrid(
            items: [
              _InfoItem('FIR No', profile.crime!.firNo),
              _InfoItem('Last/Next Hearing', profile.crime!.lastNextHearing),
            ],
          ),
        ],
        const SizedBox(height: 16),
        _SectionTitle(title: 'Diary Entries', color: theme.colorScheme.primary),
        const SizedBox(height: 8),
        if (profile.diaries.isEmpty)
          const Text('No diary entries found.')
        else
          Column(
            children: [for (final d in profile.diaries) _DiaryTile(entry: d)],
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.color});
  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 4, height: 18, color: color),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _InfoItem {
  final String label;
  final String value;
  const _InfoItem(this.label, this.value);
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.items});
  final List<_InfoItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 140,
                    child: Text(
                      item.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      item.value.isEmpty ? '-' : item.value,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DiaryTile extends StatelessWidget {
  const _DiaryTile({required this.entry});
  final DiaryEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                child: Text(
                  entry.serial.isEmpty ? '-' : entry.serial,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  entry.date.isEmpty ? 'No date' : entry.date,
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(entry.text.isEmpty ? '(No diary text)' : entry.text),
        ],
      ),
    );
  }
}

class _ShareCaseImage extends StatelessWidget {
  const _ShareCaseImage({required this.profile, required this.theme});
  final CaseProfile profile;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: MediaQuery(
        data: const MediaQueryData(),
        child: Material(
          color: const Color(0xFFF6F8F7),
          child: SizedBox(
            width: 900,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _CaseProfileView(profile: profile),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
