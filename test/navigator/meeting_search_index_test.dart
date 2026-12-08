// test/navigator/meeting_search_index_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/navigator/application/meeting_search_service.dart';
import 'package:recovery_for_all/services/meeting_finder_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Synthetic set: the five meetings from meeting_search_test.dart, plus
  // trap cases for the equivalence check — a meeting NAMED "Tuesday Group"
  // that meets on Wednesday (a free-text term must never be narrowed through
  // the weekday index), an undated meeting, and a far-away Duluth meeting.
  final testMeetings = [
    RecoveryMeeting(
      id: 'hope_horizon',
      name: 'Hope on the Horizon',
      latitude: 44.9544,
      longitude: -93.1192,
      type: 'Open Discussion',
      time: '8:30 PM',
      address: '165 Western Avenue N, Saint Paul, MN 55102',
      fellowship: 'AA',
      day: 2, // Tuesday
      minutes: 1230,
    ),
    RecoveryMeeting(
      id: 'hope_group',
      name: 'Hope',
      latitude: 44.9778,
      longitude: -93.2650,
      type: 'Closed Speaker',
      time: '7:00 PM',
      address: '1000 Nicollet Mall, Minneapolis, MN 55403',
      fellowship: 'AA',
      day: 1, // Monday
      minutes: 1140,
    ),
    RecoveryMeeting(
      id: 'serenity_tuesday',
      name: 'Serenity Tuesday',
      latitude: 44.9606,
      longitude: -93.2778,
      type: 'Step Study',
      time: '6:30 PM',
      address: '2218 1st Ave S, Minneapolis, MN 55404',
      fellowship: 'NA',
      day: 2, // Tuesday
      minutes: 1110,
    ),
    RecoveryMeeting(
      id: 'smart_mpls',
      name: 'Self-Management Recovery',
      latitude: 44.9800,
      longitude: -93.2700,
      type: 'Discussion',
      time: '6:00 PM',
      address: '500 Marquette Ave, Minneapolis, MN 55402',
      fellowship: 'SMART',
      day: 3, // Wednesday
      minutes: 1080,
    ),
    RecoveryMeeting(
      id: 'online_zoom',
      name: 'Daily Virtual Fellowship',
      latitude: 0.0,
      longitude: 0.0,
      type: 'Online Discussion',
      time: '12:00 PM',
      address: 'Online via Zoom',
      fellowship: 'AA',
      day: 2, // Tuesday
      minutes: 720,
      conferenceUrl: 'https://zoom.us/j/123456789',
    ),
    RecoveryMeeting(
      id: 'tuesday_group_wed',
      name: 'Tuesday Group',
      latitude: 44.9400,
      longitude: -93.1000,
      type: 'Open Discussion',
      time: '7:30 PM',
      address: '400 Robert St N, Saint Paul, MN 55101',
      fellowship: 'AA',
      day: 3, // Wednesday — the NAME says Tuesday, the day does not
      minutes: 1170,
    ),
    RecoveryMeeting(
      id: 'undated_duluth',
      name: 'Duluth Drop-In',
      latitude: 46.7867,
      longitude: -92.1005,
      type: 'Open Discussion',
      time: '',
      address: '300 W Superior St, Duluth, MN 55802',
      fellowship: 'NA',
      day: null,
      minutes: null,
    ),
  ];

  List<String> idsOf(List<MeetingSearchResult> results) =>
      results.map((r) => r.meeting.id).toList();

  group('MeetingSearchIndex equivalence with the linear scan (a)', () {
    const queries = [
      'Hope',
      'Tuesday',
      'Tuesday AA',
      'Minneapolis',
      'SMART Minneapolis',
      'Saint Paul',
      '8:30 PM',
      'Serenity',
      'Discussion',
      'NonexistentMeeting12345',
      '',
      '   ',
    ];

    for (final query in queries) {
      test('indexed == linear for query "$query"', () {
        final indexed = MeetingSearchService.search(query: query, meetings: testMeetings);
        final linear = MeetingSearchService.linearSearch(query: query, meetings: testMeetings);
        expect(idsOf(indexed), idsOf(linear));
        expect(
          indexed.map((r) => r.score).toList(),
          linear.map((r) => r.score).toList(),
        );
        expect(
          indexed.map((r) => r.distanceKm).toList(),
          linear.map((r) => r.distanceKm).toList(),
        );
      });

      test('indexed == linear for query "$query" with a user location', () {
        const userLat = 44.9778;
        const userLon = -93.2650;
        final indexed = MeetingSearchService.search(
          query: query,
          meetings: testMeetings,
          userLat: userLat,
          userLon: userLon,
        );
        final linear = MeetingSearchService.linearSearch(
          query: query,
          meetings: testMeetings,
          userLat: userLat,
          userLon: userLon,
        );
        expect(idsOf(indexed), idsOf(linear));
        expect(
          indexed.map((r) => r.score).toList(),
          linear.map((r) => r.score).toList(),
        );
      });
    }

    test('the "Tuesday Group" trap: name match survives the weekday index', () {
      // tuesday_group_wed meets Wednesday but its NAME contains "tuesday",
      // so the free-text query must still find it — the indexed path must
      // not narrow free-text terms through the weekday index.
      final results = MeetingSearchService.search(query: 'Tuesday', meetings: testMeetings);
      expect(idsOf(results), contains('tuesday_group_wed'));
      expect(
        idsOf(results),
        idsOf(MeetingSearchService.linearSearch(query: 'Tuesday', meetings: testMeetings)),
      );
    });
  });

  group('MeetingSearchIndex narrowing (b)', () {
    late MeetingSearchIndex index;

    setUp(() {
      index = MeetingSearchIndex.build(testMeetings);
    });

    test('region filter narrows to the city', () {
      final ids = index.candidates(region: 'Minneapolis').map((m) => m.id).toSet();
      expect(ids, {'hope_group', 'serenity_tuesday', 'smart_mpls'});
      expect(
        index.candidates(region: 'minneapolis').map((m) => m.id).toSet(),
        ids,
        reason: 'region matching is case-insensitive',
      );
      expect(index.candidates(region: 'Duluth').map((m) => m.id).toList(), ['undated_duluth']);
      expect(index.candidates(region: 'Rochester'), isEmpty);
    });

    test('weekday filter narrows to the day', () {
      final ids = index.candidates(weekday: 2).map((m) => m.id).toSet();
      expect(ids, {'hope_horizon', 'serenity_tuesday', 'online_zoom'});
      // The Wednesday "Tuesday Group" is NOT in the Tuesday bucket.
      expect(ids, isNot(contains('tuesday_group_wed')));
      expect(index.candidates(weekday: 6), isEmpty);
    });

    test('type filter narrows by fellowship code and by meeting type', () {
      final aa = index.candidates(type: 'AA').map((m) => m.id).toSet();
      expect(aa, {'hope_horizon', 'hope_group', 'online_zoom', 'tuesday_group_wed'});
      final discussion = index.candidates(type: 'Open Discussion').map((m) => m.id).toSet();
      expect(discussion, {'hope_horizon', 'tuesday_group_wed', 'undated_duluth'});
      expect(index.candidates(type: 'ZZZ'), isEmpty);
    });

    test('time-bucket filter follows the TSML-UI windows', () {
      // evening 16:00–20:59: 18:00, 18:30, 19:00, 19:30, 20:30 meetings.
      final evening = index.candidates(timeBucket: 'evening').map((m) => m.id).toSet();
      expect(evening, {
        'hope_horizon', // 20:30
        'hope_group', // 19:00
        'serenity_tuesday', // 18:30
        'smart_mpls', // 18:00
        'tuesday_group_wed', // 19:30
      });
      // 12:00 is midday only (morning ends 11:59, midday starts 11:00).
      final midday = index.candidates(timeBucket: 'midday').map((m) => m.id).toSet();
      expect(midday, {'online_zoom'});
      // Undated meetings land in the appointment bucket.
      expect(
        index.candidates(timeBucket: 'appointment').map((m) => m.id).toList(),
        ['undated_duluth'],
      );
      // 20:30 is both evening (16:00–20:59) and night (20:00–04:59):
      // the TSML-UI windows overlap at the edges.
      expect(
        index.candidates(timeBucket: 'night').map((m) => m.id).toList(),
        ['hope_horizon'],
      );
    });

    test('timeBucketsFor windows overlap like TSML-UI', () {
      // 11:30 is both morning (04:00–11:59) and midday (11:00–16:59).
      expect(MeetingSearchIndex.timeBucketsFor(690), ['morning', 'midday']);
      expect(MeetingSearchIndex.timeBucketsFor(720), ['midday']);
      expect(MeetingSearchIndex.timeBucketsFor(0), ['night']);
      expect(MeetingSearchIndex.timeBucketsFor(null), ['appointment']);
    });

    test('bounds filter narrows to the box, excluding location-less meetings', () {
      // Twin Cities box: Saint Paul + Minneapolis, not Duluth.
      final ids = index
          .candidates(north: 45.0, south: 44.9, east: -93.05, west: -93.30)
          .map((m) => m.id)
          .toSet();
      expect(
        ids,
        {'hope_horizon', 'hope_group', 'serenity_tuesday', 'smart_mpls', 'tuesday_group_wed'},
      );
      expect(ids, isNot(contains('undated_duluth')));
      expect(ids, isNot(contains('online_zoom')));
      // Duluth-only box.
      expect(
        index
            .candidates(north: 46.8, south: 46.7, east: -92.0, west: -92.2)
            .map((m) => m.id)
            .toList(),
        ['undated_duluth'],
      );
      // Empty ocean box.
      expect(index.candidates(north: 10.0, south: 9.0, east: 10.0, west: 9.0), isEmpty);
    });

    test('max-distance filter narrows by exact Haversine distance', () {
      // 5 km around downtown Minneapolis: hope_group, serenity_tuesday,
      // smart_mpls — not the Saint Paul meetings (~10 km away).
      final ids = index
          .candidates(maxDistanceKm: 5, userLat: 44.9778, userLon: -93.2650)
          .map((m) => m.id)
          .toSet();
      expect(ids, {'hope_group', 'serenity_tuesday', 'smart_mpls'});
      // 25 km reaches Saint Paul too, but not Duluth (~240 km).
      final wider = index
          .candidates(maxDistanceKm: 25, userLat: 44.9778, userLon: -93.2650)
          .map((m) => m.id)
          .toSet();
      expect(wider, containsAll({'hope_horizon', 'tuesday_group_wed'}));
      expect(wider, isNot(contains('undated_duluth')));
    });

    test('combined filters intersect smallest-first', () {
      final ids = index
          .candidates(region: 'Minneapolis', weekday: 2, type: 'NA')
          .map((m) => m.id)
          .toList();
      expect(ids, ['serenity_tuesday']);
      // Filters that cannot all match yield nothing.
      expect(index.candidates(region: 'Duluth', weekday: 2), isEmpty);
      expect(index.candidates(region: 'Minneapolis', timeBucket: 'appointment'), isEmpty);
    });

    test('no filters returns the whole snapshot in original order', () {
      expect(
        index.candidates().map((m) => m.id).toList(),
        testMeetings.map((m) => m.id).toList(),
      );
    });

    test('indexed search with filters scores only the narrowed set', () {
      final results = MeetingSearchService.search(
        query: 'Hope',
        meetings: testMeetings,
        region: 'Saint Paul',
      );
      expect(idsOf(results), ['hope_horizon']);
      final tuesdayAa = MeetingSearchService.search(
        query: 'Tuesday AA',
        meetings: testMeetings,
        weekday: 2,
      );
      expect(idsOf(tuesdayAa), containsAll({'hope_horizon', 'online_zoom'}));
      expect(idsOf(tuesdayAa), isNot(contains('tuesday_group_wed')));
    });
  });

  group('MeetingSearchIndex rebuild on data change (c)', () {
    test('index built from one list is stale for another', () {
      final listA = testMeetings.sublist(0, 5);
      final listB = [...testMeetings];
      final indexA = MeetingSearchIndex.build(listA);
      expect(indexA.isCurrentFor(listA), isTrue);
      expect(indexA.isCurrentFor(listB), isFalse);
      expect(indexA.length, 5);

      final indexB = MeetingSearchIndex.build(listB);
      expect(indexB.isCurrentFor(listB), isTrue);
      expect(indexB.isCurrentFor(listA), isFalse);
      expect(indexB.length, testMeetings.length);
    });

    test('service search rebuilds when the list object changes', () {
      final listA = testMeetings.sublist(0, 5);
      final listB = [...testMeetings];

      // First load: only the five base meetings exist.
      var results = MeetingSearchService.search(query: 'Duluth', meetings: listA);
      expect(results, isEmpty);

      // Refresh hands over a NEW list object containing the Duluth meeting.
      results = MeetingSearchService.search(query: 'Duluth', meetings: listB);
      expect(idsOf(results), ['undated_duluth']);

      // A second search against the same refreshed list reuses the index
      // and still serves the new data.
      results = MeetingSearchService.search(query: 'Duluth', meetings: listB);
      expect(idsOf(results), ['undated_duluth']);

      // Going back to the old list serves the old data again, not the
      // refreshed index.
      results = MeetingSearchService.search(query: 'Duluth', meetings: listA);
      expect(results, isEmpty);
    });

    test('removed meetings disappear after a refresh', () {
      final listA = [...testMeetings];
      final listB = testMeetings.where((m) => m.id != 'hope_group').toList();

      expect(
        idsOf(MeetingSearchService.search(query: 'Hope', meetings: listA)),
        contains('hope_group'),
      );
      expect(
        idsOf(MeetingSearchService.search(query: 'Hope', meetings: listB)),
        isNot(contains('hope_group')),
      );
    });
  });
}
