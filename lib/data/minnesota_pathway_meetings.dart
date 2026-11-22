// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/data/minnesota_pathway_meetings.dart
//
// Curated Minnesota meetings for pathways without public JSON feeds
// (Recovery Dharma today; Wellbriety/others as they're verified).
//
// Sources: Recovery Dharma Minnesota (recoverydharmamn.org) schedule as
// listed in the public SobaSearch directory, August 2026. Addresses are
// real venues; coordinates are pending geocoding (map phase).

import '../services/meeting_finder_service.dart';

class MinnesotaPathwayMeetings {
  MinnesotaPathwayMeetings._();

  static final List<RecoveryMeeting> recoveryDharma = [
    _rd('RD @ Minnesota Zen Meditation Ctr', 'Sun · 6:00 PM',
        'Minnesota Zen Meditation Ctr, 3343 E Bde Maka Ska Pkwy, Minneapolis, MN 55408'),
    _rd('Taking the Practice Off the Pillow', 'Mon · 7:00 PM', 'Online (Minneapolis sangha)'),
    _rd('RD Meeting @ Unity Church Unitarian', 'Mon · 7:00 PM',
        'Unity Church Unitarian, 732 Holly Ave, St Paul, MN 55104'),
    _rd('Taking the Practice Off the Pillow', 'Mon · 8:30 PM', 'Online (Minneapolis sangha)'),
    _rd('RD Meeting @ Unity Church Unitarian', 'Tue · 1:00 PM',
        'Unity Church Unitarian, 732 Holly Ave, St Paul, MN 55104'),
    _rd('RD Northfield', 'Tue · 6:30 PM',
        'Northfield Buddhist Meditation Center, 313 1/2 Division St S #201, Northfield, MN 55057'),
    _rd('RD Flowering Lotus Meditation', 'Tue · 6:30 PM', 'Online (Minneapolis sangha)'),
    _rd('Taking the Practice Off the Pillow', 'Tue · 9:00 PM', 'Online (Minneapolis sangha)'),
    _rd('RD Wisdom on Wednesday', 'Wed · 5:45 PM',
        'St. Paul Yoga Center, 1162 Selby Ave, St Paul, MN 55104'),
    _rd('Recovery Dharma on St. Germain', 'Wed · 6:00 PM',
        'Lahr Block basement movement room, 601 W St Germain St, St Cloud, MN 56301'),
    _rd('RD in Fridley', 'Wed · 6:00 PM',
        "Mercy Hospital Unity Campus, 520 Osborne Rd NE #103, Fridley, MN 55432"),
    _rd('Taking the Practice Off the Pillow', 'Wed · 8:00 PM', 'Online (Minneapolis sangha)'),
    _rd('Rainbow RD @ All God\'s Children MCC', 'Wed · 8:00 PM',
        'All God\'s Children Metropolitan Community Church, 3100 Park Ave, Minneapolis, MN 55407'),
    _rd('RD Meeting @ Unity Church Unitarian', 'Thu · 1:00 PM',
        'Unity Church Unitarian, 732 Holly Ave, St Paul, MN 55104'),
    _rd('RD Northfield', 'Thu · 6:30 PM',
        'Northfield Buddhist Meditation Center, 313 1/2 Division St S #201, Northfield, MN 55057'),
    _rd('RD @ Shambhala Meditation Center', 'Thu · 7:30 PM',
        'Shambhala Meditation Center of Minneapolis, 2931 Grand St NE, Minneapolis, MN 55418'),
    _rd('Taking the Practice Off the Pillow', 'Thu · 9:00 PM', 'Online (Minneapolis sangha)'),
    _rd('RD Core Recovery Concepts', 'Fri · 7:00 PM',
        'St. Paul Yoga Center, 1162 Selby Ave, St Paul, MN 55104'),
    _rd('RD Minneapolis — Alano', 'Sat · 11:00 AM',
        'Minneapolis Alano Society, 2218 1st Ave S, Minneapolis, MN 55404'),
    _rd('RD @ Grace United Methodist Church', 'Sat · 11:00 AM',
        'Grace United Methodist Church, 1120 17th St S, Moorhead, MN 56560'),
    _rd('RD @ Yoga Sanctuary', 'Sat · 12:30 PM',
        'Yoga Sanctuary, 100 W 46th St, Minneapolis, MN 55419'),
  ];

  static const _dayNames = {
    'Sun': 0, 'Mon': 1, 'Tue': 2, 'Wed': 3, 'Thu': 4, 'Fri': 5, 'Sat': 6,
  };

  static (double, double) _coordsForAddress(String address, bool online) {
    if (online) return (0.0, 0.0);
    final lower = address.toLowerCase();
    if (lower.contains('3343 e bde maka ska')) return (44.9416, -93.3065);
    if (lower.contains('732 holly ave')) return (44.9438, -93.1310);
    if (lower.contains('313 1/2 division st s')) return (44.4554, -93.1616);
    if (lower.contains('1162 selby ave')) return (44.9467, -93.1489);
    if (lower.contains('601 w st germain')) return (45.5597, -94.1597);
    if (lower.contains('520 osborne rd')) return (45.1072, -93.2557);
    if (lower.contains('3100 park ave')) return (44.9465, -93.2654);
    if (lower.contains('2931 grand st ne')) return (45.0209, -93.2683);
    if (lower.contains('2218 1st ave s')) return (44.9609, -93.2775);
    if (lower.contains('1120 17th st s')) return (46.8548, -96.7536);
    if (lower.contains('100 w 46th st')) return (44.9195, -93.2797);
    return (0.0, 0.0);
  }

  static RecoveryMeeting _rd(String name, String time, String address) {
    final online = address.startsWith('Online');
    final (lat, lng) = _coordsForAddress(address, online);
    // time format: "Mon · 7:00 PM" (or "Daily · …" variants stay undated)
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
      id: 'mn_rd_${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '').hashCode.abs()}'
          '_${time.replaceAll(RegExp(r'[^a-z0-9]'), '').toLowerCase()}',
      name: name,
      latitude: lat,
      longitude: lng,
      type: online ? 'Recovery Dharma · Online' : 'Recovery Dharma · Open',
      time: time,
      address: address,
      fellowship: 'Dharma',
      day: day,
      minutes: minutes,
      conferenceUrl: online ? 'https://recoverydharmamn.org/' : null,
    );
  }

  /// Everything curated, ready to merge into finder results.
  static List<RecoveryMeeting> get all => [...recoveryDharma];
}
