// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/motion/app_motion.dart';
import '../widgets/celestial_artwork.dart';
import '../widgets/themed_background.dart';


/// Daily motivation feed: one reflection per page, swipeable, with local
/// favorites. Slogans are community property; stoic lines are public domain.
class DailyMotivationScreen extends StatefulWidget {
  const DailyMotivationScreen({super.key});

  @override
  State<DailyMotivationScreen> createState() => _DailyMotivationScreenState();
}

class _Quote {
  final String text;
  final String source;
  const _Quote(this.text, this.source);
}

class _DailyMotivationScreenState extends State<DailyMotivationScreen> {
  static const String _prefsKey = 'motivation_favorites_v1';

  static const List<_Quote> _quotes = [
    _Quote('One day at a time.', 'Recovery saying'),
    _Quote('Progress, not perfection.', 'Recovery saying'),
    _Quote('Keep coming back. It works if you work it.', 'Recovery saying'),
    _Quote('You are not your worst day.', 'Recovery saying'),
    _Quote('First the person, then the path.', 'Recovery saying'),
    _Quote('Easy does it — but do it.', 'Recovery saying'),
    _Quote('The craving is a wave. You are the surfer.', 'Grounding wisdom'),
    _Quote('Play the tape forward.', 'Recovery saying'),
    _Quote('Rock bottom is a foundation, not an address.', 'Recovery saying'),
    _Quote('Ask for help before you need it.', 'Recovery saying'),
    _Quote('A journey of a thousand miles begins with a single step.', 'Laozi'),
    _Quote('We suffer more often in imagination than in reality.', 'Seneca'),
    _Quote('No man steps in the same river twice.', 'Heraclitus'),
    _Quote('You have power over your mind, not outside events.', 'Marcus Aurelius'),
    _Quote('The best revenge is not to be like your enemy.', 'Marcus Aurelius'),
    _Quote('Waste no more time arguing what a good life should be. Be one.', 'Marcus Aurelius'),
    _Quote('Difficulties strengthen the mind, as labor does the body.', 'Seneca'),
    _Quote('He who is brave is free.', 'Seneca'),
    _Quote('Begin at once to live, and count each separate day as a separate life.', 'Seneca'),
    _Quote('It is not death that a man should fear, but never beginning to live.', 'Marcus Aurelius'),
    _Quote('Fall seven times, stand up eight.', 'Japanese proverb'),
    _Quote('The wound is the place where the light enters you.', 'Rumi'),
    _Quote('What you seek is seeking you.', 'Rumi'),
    _Quote('Every moment is a fresh beginning.', 'T.S. Eliot'),
    _Quote('Courage is not the absence of fear, but moving with it.', 'Nelson Mandela (attr.)'),
    _Quote('Whether you think you can or you cannot, you are right.', 'Henry Ford'),
    _Quote('Do the thing and you will have the power.', 'Emerson'),
    _Quote('Little by little, one travels far.', 'Tolkien (attr.)'),
    _Quote('The only way out is through.', 'Robert Frost (paraphrase)'),
    _Quote('Today, you showed up. That was the whole assignment.', 'For you'),
  ];

  late PageController _pageController;
  int _page = 0;
  Set<int> _favorites = {};
  bool _showFavoritesOnly = false;

  @override
  void initState() {
    super.initState();
    // Deterministic daily start point — everyone's "quote of the day" rotates.
    final daySeed = DateTime.now().difference(DateTime(2026)).inDays;
    _page = daySeed % _quotes.length;
    _pageController = PageController(initialPage: _page);
    _loadFavorites();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (!mounted) return;
    setState(() {
      _favorites = raw == null
          ? <int>{}
          : (jsonDecode(raw) as List).map((e) => e as int).toSet();
    });
  }

  Future<void> _toggleFavorite(int index) async {
    setState(() {
      if (!_favorites.add(index)) _favorites.remove(index);
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(_favorites.toList()));
  }

  List<_Quote> get _visibleQuotes => _showFavoritesOnly
      ? [for (final i in _favorites) _quotes[i]]
      : _quotes;

  @override
  Widget build(BuildContext context) {
    final quotes = _visibleQuotes;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        title: Text(_showFavoritesOnly ? 'Favorites' : 'Daily Motivation',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        actions: [
          IconButton(
            tooltip: _showFavoritesOnly ? 'Show all' : 'Show favorites',
            icon: Icon(
              _showFavoritesOnly ? Icons.format_list_numbered : Icons.star,
              color: Theme.of(context).colorScheme.primary,
            ),
            onPressed: () => setState(() => _showFavoritesOnly = !_showFavoritesOnly),
          ),
        ],
      ),
      body: ThemedBackground(
        atmosphere: BackgroundAtmosphere.celestial,
        enableKenBurns: true,
        scrimOpacity: 0.56,
        safeArea: false,
        child: quotes.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CelestialCompassEmblem(
                      size: 68,
                      showMedallion: false,
                      animate: false,
                    ),
                    const SizedBox(height: 16),
                    Text('No favorites yet.',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text(
                      'Tap the star on any quote to keep it close.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: quotes.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) {
                      final quote = quotes[i];
                      // Map back to the canonical index for favorite storage.
                      final canonical = _quotes.indexOf(quote);
                      final fav = _favorites.contains(canonical);
                      final scheme = Theme.of(context).colorScheme;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 30),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer.withValues(alpha: 0.86),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(alpha: 0.72),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CelestialCompassEmblem(
                                  size: 40,
                                  showMedallion: false,
                                  animate: false,
                                ),
                                const SizedBox(height: 18),
                                // P25 (x-m13): the quote is selectable on
                                // desktop/web (this screen previously had no
                                // copy/share action at all).
                                SelectionArea(
                                  child: Text(
                                    quote.text,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 24,
                                      height: 1.4,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  '— ${quote.source}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: scheme.primary, fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 28),
                                IconButton(
                                  tooltip: fav ? 'Remove favorite' : 'Add favorite',
                                  icon: Icon(
                                    fav ? Icons.star : Icons.star_border,
                                    color: scheme.primary,
                                    size: 32,
                                  ),
                                  onPressed: () => _toggleFavorite(canonical),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: _page > 0
                            ? () => _pageController.previousPage(
                                duration: AppMotion.duration(context, AppMotion.normal),
                                curve: Curves.easeOut)
                            : null,
                        icon: Icon(Icons.chevron_left, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
                        label:
                            Text('Prev', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7))),
                      ),
                      Text('${_page + 1} / ${quotes.length}',
                          style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
                      TextButton.icon(
                        onPressed: _page < quotes.length - 1
                            ? () => _pageController.nextPage(
                                duration: AppMotion.duration(context, AppMotion.normal),
                                curve: Curves.easeOut)
                            : null,
                        label:
                            Text('Next', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7))),
                        icon: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      ),
    );
  }
}
