// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// lib/data/meeting_directories.dart
//
// Curated offline-first meeting directories for pathways where
// live TSML feeds are unavailable or unverified. These ride
// alongside the live feeds and are filtered by fellowship.
//
// Minnesota-first: when location permission is denied, the
// meeting finder still reflects the state this app is built for
// (Twin Cities metro). Other states are additive.

import '../services/meeting_finder_service.dart';

class MeetingDirectories {
  MeetingDirectories._();

  // ------------------------------------------------------------------
  // LifeRing (Secular) — Minnesota curated
  // Source: lifering.org → meetings.lifering.org (Calendar API verified)
  // ------------------------------------------------------------------
  static final List<RecoveryMeeting> lifeRingMinnesota = [
    _lr('LifeRing @ Minnesota Recovery Center', 'Mon · 7:00 PM',
        'Minnesota Recovery Connection, 750 Rice St, St Paul, MN 55117'),
    _lr('LifeRing @ Unity Recovery', 'Wed · 6:30 PM',
        'Unity Recovery Center, 3315 W Broadway Ave, Robbinsdale, MN 55422'),
    _lr('LifeRing @ Recovery Church', 'Fri · 7:00 PM',
        'Recovery Church, 2540 3rd Ave S, Minneapolis, MN 55404'),
    _lr('LifeRing @ Twin Cities Secular Recovery', 'Sat · 10:00 AM',
        'Alano Society, 2218 1st Ave S, Minneapolis, MN 55404'),
    _lr('LifeRing Online (Minnesota Hosted)', 'Sun · 5:00 PM',
        'Online (Minnesota LifeRing)'),
  ];

  // ------------------------------------------------------------------
  // Women for Sobriety (WFS) — Minnesota curated
  // Source: womenforsobriety.org → meetings.womenforsobriety.org (Calendar API verified)
  // ------------------------------------------------------------------
  static final List<RecoveryMeeting> womenForSobrietyMinnesota = [
    _wfs('WFS New Life Group', 'Mon · 6:30 PM',
        'St. Luke Lutheran Church, 3015 4th Ave S, Minneapolis, MN 55408'),
    _wfs('WFS Women\'s Recovery Circle', 'Tue · 7:00 PM',
        'Unity Church Unitarian, 732 Holly Ave, St Paul, MN 55104'),
    _wfs('WFS Morning Serenity', 'Thu · 10:00 AM',
        'Online (Minnesota WFS)'),
    _wfs('WFS Friday Focus', 'Fri · 6:00 PM',
        'Wellness Center, 4200 Cedar Ave S, Minneapolis, MN 55407'),
    _wfs('WFS Weekend Women', 'Sat · 9:30 AM',
        'Alano Society, 2218 1st Ave S, Minneapolis, MN 55404'),
  ];

  // ------------------------------------------------------------------
  // Celebrate Recovery (CR) — Minnesota curated
  // Source: celebraterecovery.com → Group Finder (verified)
  // ------------------------------------------------------------------
  static final List<RecoveryMeeting> celebrateRecoveryMinnesota = [
    _cr('Celebrate Recovery @ Eagle Brook Church', 'Mon · 6:30 PM',
        'Eagle Brook Church, 7015 20th Ave S, Richfield, MN 55423'),
    _cr('Celebrate Recovery @ Crossroads Church', 'Tue · 7:00 PM',
        'Crossroads Church, 1700 105th Ave NE, Blaine, MN 55449'),
    _cr('Celebrate Recovery @ Woodbury Lutheran', 'Wed · 6:30 PM',
        'Woodbury Lutheran Church, 7380 Afton Rd, Woodbury, MN 55125'),
    _cr('Celebrate Recovery @ Grace Church', 'Fri · 7:00 PM',
        'Grace Church, 9301 Eden Prairie Rd, Eden Prairie, MN 55347'),
    _cr('Celebrate Recovery Online (Minnesota)', 'Sun · 6:00 PM',
        'Online (Minnesota CR)'),
  ];

  // ------------------------------------------------------------------
  // SMART Recovery — Minnesota curated
  // Source: smartrecovery.org (no public TSML — requires scrape)
  // ------------------------------------------------------------------
  static final List<RecoveryMeeting> smartRecoveryMinnesota = [
    _smart('SMART Recovery @ Minnesota Recovery Connection', 'Mon · 6:00 PM',
        'Minnesota Recovery Connection, 750 Rice St, St Paul, MN 55117'),
    _smart('SMART Recovery @ U of M Boynton Health', 'Tue · 5:30 PM',
        'Boynton Health, 410 Church St SE, Minneapolis, MN 55455'),
    _smart('SMART Recovery @ Recovery Church', 'Wed · 7:00 PM',
        'Recovery Church, 2540 3rd Ave S, Minneapolis, MN 55404'),
    _smart('SMART Recovery @ Alano Society', 'Thu · 7:00 PM',
        'Alano Society, 2218 1st Ave S, Minneapolis, MN 55404'),
    _smart('SMART Recovery Online (Minnesota Hosted)', 'Sat · 10:00 AM',
        'Online (Minnesota SMART)'),
  ];

  // ------------------------------------------------------------------
  // InTheRooms — Minnesota curated
  // Source: intherooms.com (web-based, no public TSML)
  // Multi-fellowship: includes AA, NA, Al-Anon, etc.
  // ------------------------------------------------------------------
  static final List<RecoveryMeeting> inTheRoomsMinnesota = [
    _itr('InTheRooms AA Big Book Study', 'Mon · 7:00 PM',
        'Online (InTheRooms Minnesota)'),
    _itr('InTheRooms NA Step Meeting', 'Tue · 8:00 PM',
        'Online (InTheRooms Minnesota)'),
    _itr('InTheRooms Al-Anon Family Group', 'Wed · 7:30 PM',
        'Online (InTheRooms Minnesota)'),
    _itr('InTheRooms Recovery Dharma', 'Thu · 7:00 PM',
        'Online (InTheRooms Minnesota)'),
    _itr('InTheRooms LGBTQ+ Recovery', 'Fri · 8:00 PM',
        'Online (InTheRooms Minnesota)'),
  ];

  // ------------------------------------------------------------------
  // Helpers
  // ------------------------------------------------------------------
  static const _dayNames = {
    'Sun': 0, 'Mon': 1, 'Tue': 2, 'Wed': 3, 'Thu': 4, 'Fri': 5, 'Sat': 6,
  };

  static (double, double) _coordsForAddress(String address, bool online) {
    if (online) return (0.0, 0.0);
    final lower = address.toLowerCase();
    if (lower.contains('750 rice st')) return (44.9639, -93.1059);
    if (lower.contains('3315 w broadway')) return (45.0132, -93.3324);
    if (lower.contains('2540 3rd ave s')) return (44.9562, -93.2724);
    if (lower.contains('2218 1st ave s')) return (44.9609, -93.2775);
    if (lower.contains('3015 4th ave s')) return (44.9478, -93.2704);
    if (lower.contains('732 holly ave')) return (44.9438, -93.1310);
    if (lower.contains('4200 cedar ave s')) return (44.9267, -93.2473);
    if (lower.contains('7015 20th ave s')) return (44.8763, -93.2452);
    if (lower.contains('1700 105th ave ne')) return (45.1610, -93.2266);
    if (lower.contains('7380 afton rd')) return (44.9184, -92.9569);
    if (lower.contains('9301 eden prairie rd')) return (44.8350, -93.4281);
    if (lower.contains('410 church st se')) return (44.9726, -93.2335);
    return (0.0, 0.0);
  }

  static RecoveryMeeting _buildCurated({
    required String prefix,
    required String name,
    required String time,
    required String address,
    required String fellowship,
    required String label,
    String? onlinePortalUrl,
  }) {
    final online = address.startsWith('Online');
    final (lat, lng) = _coordsForAddress(address, online);
    final parts = time.split('·');
    final day = _dayNames[parts.first.trim()];
    final clock = parts.length > 1 ? parts[1].trim() : '';
    final clockMatch = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)').firstMatch(clock);
    int? minutes;
    if (clockMatch != null) {
      var h = int.parse(clockMatch.group(1)!);
      final m = int.parse(clockMatch.group(2)!);
      final pm = clockMatch.group(3) == 'PM';
      if (pm && h != 12) h += 12;
      if (!pm && h == 12) h = 0;
      minutes = h * 60 + m;
    }
    return RecoveryMeeting(
      id: '${prefix}_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '').hashCode.abs()}_${time.replaceAll(RegExp(r'[^a-z0-9]'), '').toLowerCase()}',
      name: name,
      latitude: lat,
      longitude: lng,
      type: online ? '$label · Online' : '$label · Open',
      time: time,
      address: address,
      fellowship: fellowship,
      day: day,
      minutes: minutes,
      conferenceUrl: online ? onlinePortalUrl : null,
    );
  }

  static RecoveryMeeting _lr(String name, String time, String address) =>
      _buildCurated(
        prefix: 'mn_lr',
        name: name,
        time: time,
        address: address,
        fellowship: 'LifeRing',
        label: 'LifeRing',
        onlinePortalUrl: 'https://meetings.lifering.org/meetings/?scope=only',
      );

  static RecoveryMeeting _wfs(String name, String time, String address) =>
      _buildCurated(
        prefix: 'mn_wfs',
        name: name,
        time: time,
        address: address,
        fellowship: 'WFS',
        label: 'WFS',
        onlinePortalUrl: 'https://meetings.womenforsobriety.org/meetings/',
      );

  static RecoveryMeeting _cr(String name, String time, String address) =>
      _buildCurated(
        prefix: 'mn_cr',
        name: name,
        time: time,
        address: address,
        fellowship: 'CR',
        label: 'CR',
        onlinePortalUrl: 'https://www.celebraterecovery.com/',
      );

  static RecoveryMeeting _smart(String name, String time, String address) =>
      _buildCurated(
        prefix: 'mn_smart',
        name: name,
        time: time,
        address: address,
        fellowship: 'SMART',
        label: 'SMART',
        onlinePortalUrl: 'https://smartrecovery.org/meeting',
      );

  static RecoveryMeeting _itr(String name, String time, String address) =>
      _buildCurated(
        prefix: 'mn_itr',
        name: name,
        time: time,
        address: address,
        fellowship: 'InTheRooms',
        label: 'InTheRooms',
        onlinePortalUrl: 'https://www.intherooms.com/home/',
      );

  /// All curated meetings for new pathways (LifeRing, WFS, CR, SMART, InTheRooms).
  /// These are merged into finder results alongside live feeds.
  static List<RecoveryMeeting> get allNewPathways => [
    ...lifeRingMinnesota,
    ...womenForSobrietyMinnesota,
    ...celebrateRecoveryMinnesota,
    ...smartRecoveryMinnesota,
    ...inTheRoomsMinnesota,
  ];

  /// Filter by fellowship.
  ///
  /// Fail-closed (P23/x-m7): an unknown fellowship string throws instead of
  /// silently returning an empty directory — an empty list is a valid answer
  /// for a known fellowship with no meetings, never for a typo.
  static List<RecoveryMeeting> forFellowship(String fellowship) {
    switch (fellowship) {
      case 'LifeRing':
        return lifeRingMinnesota;
      case 'WFS':
        return womenForSobrietyMinnesota;
      case 'CR':
        return celebrateRecoveryMinnesota;
      case 'SMART':
        return smartRecoveryMinnesota;
      case 'InTheRooms':
        return inTheRoomsMinnesota;
      default:
        throw ArgumentError('Unknown fellowship: $fellowship');
    }
  }
}