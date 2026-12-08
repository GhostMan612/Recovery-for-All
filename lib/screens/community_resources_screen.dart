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
import '../data/recovery_resources.dart';
import '../services/recovery_pet_service.dart';
import '../services/resource_link_health.dart';
import 'native_resources_screen.dart';

/// Curated community support directory: Recovery Community Organizations,
/// all-pathway meetings, and daily reflection feeds from trusted sources.
///
/// Content lives in [RecoveryResources] (data registry). Sections tagged
/// with pathways show only when relevant — unless the user flips
/// "Show everything" (prefs `resources_show_all_v1`).
class CommunityResourcesScreen extends StatefulWidget {
  const CommunityResourcesScreen({super.key});

  @override
  State<CommunityResourcesScreen> createState() =>
      _CommunityResourcesScreenState();
}

class _CommunityResourcesScreenState extends State<CommunityResourcesScreen> {
  static const String _keyShowAll = 'resources_show_all_v1';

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
    // sync API). Same value, same timing — the read still lands before
    // the first paint of the loaded state.
    final showAll = await prefs.getBool(_keyShowAll) ?? false;
    if (!mounted) return;
    setState(() {
      _showAll = showAll;
      _paths = paths;
      _loaded = true;
    });
    // Keep browsing fully local; no automatic HEAD/GET probes on screen open.
    unawaited(_refreshHealth());
  }

  Future<void> _refreshHealth() async {
    final service = ResourceLinkHealth.instance;
    final health = <String, LinkHealth>{};
    for (final section in RecoveryResources.sections) {
      for (final link in section.links) {
        health[link.url] = await service.statusFor(link.url);
      }
    }
    if (!mounted) return;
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

  List<ResourceSection> get _visibleSections => RecoveryResources.sections
      .where((s) =>
          _showAll ||
          s.pathways.isEmpty ||
          s.pathways.intersection(_paths).isNotEmpty)
      .toList();

  Future<void> _open(ResourceLink link) {
    return ResourceRouter.open(
      context,
      ResourceRequest(
        uri: Uri.parse(link.url),
        title: link.title,
        sourceId: 'community-resources',
      ),
    );
  }

  IconData _resourceIcon(String url) =>
      Uri.tryParse(url)?.path.toLowerCase().endsWith('.pdf') == true
          ? Icons.picture_as_pdf_outlined
          : Icons.language_outlined;

  String _formatDay(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.month}/${d.day}';
  }

  void _openNative(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const NativeResourcesScreen()),
    );
  }

  Widget _section(ResourceSection section) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(section.icon, color: Theme.of(context).colorScheme.primary, size: 18),
          const SizedBox(width: 8),
          Text(section.name,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 10),
        for (final link in section.links)
          Builder(builder: (context) {
            final dead = _health[link.url]?.ok == false;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  leading: Icon(link.icon,
                      // A dead link dims; a live one uses primary. Both were
                      // hardcoded `Colors.white24`/`primary` — white24 on
                      // `surfaceContainer` is invisible in light mode, so a
                      // broken link looked like a blank row.
                      color: dead
                          ? Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant
                              .withValues(alpha: 0.38)
                          : Theme.of(context).colorScheme.primary),
                  title: Text(link.title,
                      style: TextStyle(
                          // onSurface, NOT Colors.white. This is the most
                          // serious instance of the pairing bug this repo has
                          // had: the tile background is `surfaceContainer`,
                          // which is near-white in light mode, so EVERY link
                          // title on the Community Resources screen rendered
                          // invisible in light mode — the screen's entire
                          // content, not one control. The subtitle was
                          // already on a role, which is why the layout looked
                          // plausible in review and nobody noticed the titles
                          // were gone.
                          color: dead
                              ? Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant
                                  .withValues(alpha: 0.55)
                              : Theme.of(context).colorScheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      dead
                          ? '${link.subtitle} (last check failed)'
                          : link.subtitle,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (link.title == 'Indigenous Peoples Task Force')
                        IconButton(
                          tooltip: 'Call 612-870-1723',
                          icon: Icon(Icons.phone_outlined,
                              color: Theme.of(context).colorScheme.primary),
                          onPressed: () => ExternalLaunchHelper.dialNumber(
                            context,
                            '6128701723',
                            label: link.title,
                          ),
                        )
                      else if (link.title == 'Native American Community Clinic')
                        IconButton(
                          tooltip: 'Call 612-872-8086',
                          icon: Icon(Icons.phone_outlined,
                              color: Theme.of(context).colorScheme.primary),
                          onPressed: () => ExternalLaunchHelper.dialNumber(
                            context,
                            '6128728086',
                            label: link.title,
                          ),
                        ),
                      dead
                          ? Icon(Icons.link_off,
                              size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.24))
                          : Icon(_resourceIcon(link.url),
                              size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
                    ],
                  ),
                  onTap: () => _open(link),
                ),
              ),
            );
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = _visibleSections;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Community Support'),
        actions: [
          IconButton(
            tooltip: _showAll ? 'Showing everything' : 'Tailored to your paths',
            icon: Icon(
              _showAll ? Icons.visibility : Icons.tune,
              color: _showAll
                  ? Theme.of(context).colorScheme.primary
                  // onSurfaceVariant at 38%, not Colors.white38: the AppBar
                  // background is `primary` in M3, which is a LIGHT tone in
                  // light mode, so a 38%-white glyph all but disappeared
                  // there.
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            onPressed: () => _toggleShowAll(!_showAll),
          ),
        ],
      ),
      body: !_loaded
          ? Center(
              child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    'Trusted recovery organizations. Approved sources open inside the '
                    'in-app viewer; external sites ask before leaving the app.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13, height: 1.45),
                  ),
                ),
                const SizedBox(height: 20),
                for (var i = 0; i < sections.length; i++) ...[
                  _section(sections[i]),
                  if (i == 0) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: Theme.of(context).colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          leading: Icon(Icons.spa_outlined,
                              color: Theme.of(context).colorScheme.primary),
                          title: Text('Native Recovery Centers (in-app)',
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurface,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              'Culturally specific programs across Minnesota',
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                          trailing: Icon(Icons.chevron_right,
                              size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
                          onTap: () => _openNative(context),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
                if (_lastVerifiedAt != null)
                  Center(
                    child: Text(
                      'Links verified ${_formatDay(_lastVerifiedAt!)}',
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.24), fontSize: 11),
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
