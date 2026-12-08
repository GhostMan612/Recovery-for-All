// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/resources/external_launch_helper.dart';
import '../core/resources/resource_request.dart';
import '../core/resources/resource_router.dart';
import '../data/recovery_literature.dart';
import '../services/recovery_pet_service.dart';
import '../services/resource_link_health.dart';
import '../widgets/app_primitives.dart';
import '../widgets/themed_background.dart';
import 'custom_workbook_screen.dart';

/// Free recovery literature, organized by pathway. Content lives in
/// [RecoveryLiterature] (data registry). Pathway-tagged categories appear
/// only when relevant — "Show everything" reveals the full library.
class LiteratureLibraryScreen extends StatefulWidget {
  const LiteratureLibraryScreen({super.key});

  @override
  State<LiteratureLibraryScreen> createState() =>
      _LiteratureLibraryScreenState();
}

class _LiteratureLibraryScreenState extends State<LiteratureLibraryScreen> {
  static const String _keyShowAll = 'literature_show_all_v1';

  bool _showAll = false;
  Set<String> _paths = {};
  bool _loaded = false;
  final Map<String, LinkHealth> _health = {};
  int? _lastVerifiedAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = SharedPreferencesAsync();
    var paths = const <String>{};
    try {
      final profile =
          await RecoveryPetService.database?.getProfile('active_user_profile');
      if (profile != null && profile.activePaths.isNotEmpty) {
        paths = (jsonDecode(profile.activePaths) as List)
            .map((e) => e.toString())
            .toSet();
      }
    } catch (_) {}
    if (!mounted) return;
    // Awaited BEFORE setState: the closure is synchronous, so the read
    // cannot live inside it (Async getters are Futures, unlike the old
    // sync API). Same value, same timing.
    final showAll = await prefs.getBool(_keyShowAll) ?? false;
    if (!mounted) return;
    setState(() {
      _showAll = showAll;
      _paths = paths;
      _loaded = true;
    });
    // Opening a resource list never silently contacts third-party websites.
    // Read the last manually verified status from local preferences only.
    unawaited(_refreshHealth());
  }

  Future<void> _refreshHealth() async {
    final service = ResourceLinkHealth.instance;
    final health = <String, LinkHealth>{};
    for (final (_, links) in RecoveryLiterature.sections) {
      for (final link in links) {
        health[link.url] = await service.statusFor(link.url);
      }
    }    if (!mounted) return;
    setState(() => _health.addAll(health));
    final newest = await service.lastVerifiedAt();
    if (mounted && newest != _lastVerifiedAt) {
      setState(() => _lastVerifiedAt = newest);
    }
  }

  Future<void> _toggleShowAll(bool value) async {
    setState(() => _showAll = value);
    final prefs = SharedPreferencesAsync();
    await prefs.setBool(_keyShowAll, value);
  }

  List<(LitCategory, List<LitLink>)> get _visibleSections =>
      RecoveryLiterature.sections
          .where((s) =>
              _showAll ||
              s.$1.pathways.isEmpty ||
              s.$1.pathways.intersection(_paths).isNotEmpty)
          .toList();

  Future<void> _open(LitLink link) {
    return ResourceRouter.open(
      context,
      ResourceRequest(
        uri: Uri.parse(link.url),
        title: link.title,
        sourceId: 'literature-library',
      ),
    );
  }

  String? _quickActionPhone(LitLink link) {
    if (link.title.contains('988')) return '988';
    if (link.title.contains('SAMHSA')) return '18006624357';
    return null;
  }

  String? _quickActionSms(LitLink link) {
    if (link.title.contains('Crisis Text Line')) return '741741';
    if (link.title.contains('Veterans Crisis Line')) return '838255';
    return null;
  }

  String _formatDay(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.month}/${d.day}';
  }

  @override
  Widget build(BuildContext context) {
    final sections = _visibleSections;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Literature Library'),
        actions: [
          IconButton(
            tooltip: 'My Workbooks (on-device PDFs)',
            icon: Icon(Icons.menu_book_outlined, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomWorkbookScreen())),
          ),
          IconButton(
            tooltip: _showAll ? 'Showing everything' : 'Tailored to your paths',
            icon: Icon(
              _showAll ? Icons.visibility : Icons.tune,
              color: _showAll
                  ? Theme.of(context).colorScheme.primary
                  // onSurfaceVariant, not Colors.white38 — the AppBar
                  // background is `primary`, a light tone in light mode, so a
                  // 38%-white glyph vanished there.
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onPressed: () => _toggleShowAll(!_showAll),
          ),
        ],
      ),
      body: !_loaded
          ? const AppScreenLoader(
              message: 'Loading recovery library…',
              skeletonCount: 3,
            )
          : ThemedBackground(
              atmosphere: BackgroundAtmosphere.subtle,
              enableKenBurns: false,
              scrimOpacity: 0.88,
              safeArea: false,
              child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final (category, links) in sections) ...[
                  Row(children: [
                    Icon(category.icon, color: Theme.of(context).colorScheme.primary, size: 18),
                    const SizedBox(width: 8),
                    Text(category.name,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 10),
                  for (final link in links)
                    Builder(builder: (context) {
                      final dead = _health[link.url]?.ok == false;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: Theme.of(context).colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(14),
                          child: Semantics(
                            button: true,
                            label: dead
                                ? '${link.title}. ${link.subtitle}. This link may be down.'
                                : null,
                            // UI/UX 6, adapted: `excludeSemantics` on this
                            // node would ALSO drop the trailing call/text
                            // buttons from the tree, and AGENTS.md forbids
                            // excluding a subtree with nested interactive
                            // controls. The duplicative title/subtitle are
                            // excluded individually, only when the label
                            // speaks (dead links). Healthy links keep the
                            // ListTile's own single announcement.
                            child: ListTile(
                            // The link-health feature was a colour change plus
                            // a link_off glyph, so it was completely invisible
                            // to a screen reader.
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            title: ExcludeSemantics(
                                excluding: dead,
                                child: Text(link.title,
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.onSurface,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600))),
                            subtitle: ExcludeSemantics(
                                excluding: dead,
                                child: Text(
                                    dead
                                        ? '${link.subtitle} (last check failed)'
                                        : link.subtitle,
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        fontSize: 12))),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_quickActionPhone(link) case final phone?)
                                  IconButton(
                                    tooltip: 'Call $phone',
                                    icon: Icon(Icons.phone_in_talk_outlined,
                                        color: Theme.of(context).colorScheme.error),
                                    onPressed: () => ExternalLaunchHelper.dialNumber(
                                      context,
                                      phone,
                                      label: link.title,
                                    ),
                                  ),
                                if (_quickActionSms(link) case final sms?)
                                  IconButton(
                                    tooltip: 'Text $sms',
                                    icon: Icon(Icons.sms_outlined,
                                        color: Theme.of(context).colorScheme.primary),
                                    onPressed: () => ExternalLaunchHelper.sendSms(
                                      context,
                                      sms,
                                      body: sms == '741741' ? 'HOME' : null,
                                      label: link.title,
                                    ),
                                  ),
                                ExcludeSemantics(
                                  child: dead
                                      ? Icon(Icons.link_off,
                                          size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38))
                                      : Icon(
                                          Uri.tryParse(link.url)?.path.toLowerCase().endsWith('.pdf') == true
                                              ? Icons.picture_as_pdf_outlined
                                              : Icons.language_outlined,
                                          size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
                                ),
                              ],
                            ),
                            onTap: () => _open(link),
                          ),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 14),
                ],
                if (_lastVerifiedAt != null)
                  Center(
                    child: Text(
                      'Links verified ${_formatDay(_lastVerifiedAt!)}',
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.24), fontSize: 11),
                    ),
                  ),
              ],
            ),
            ),
    );
  }
}
