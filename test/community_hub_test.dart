import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:nirbhay/models/community_post_model.dart';
import 'package:nirbhay/models/safety_hotspot_model.dart';
import 'package:nirbhay/screens/community_screen.dart';

void main() {
  group('CommunityCategory Model Tests', () {
    test('All enum values provide correct apiKey, label, icon, and color', () {
      for (final cat in CommunityCategory.values) {
        expect(cat.apiKey, isNotEmpty);
        expect(cat.label, isNotEmpty);
        expect(cat.icon, isNotNull);
        expect(cat.color, isNotNull);
      }

      expect(
        CommunityCategory.suspiciousActivity.apiKey,
        'SUSPICIOUS_ACTIVITY',
      );
      expect(CommunityCategory.harassment.apiKey, 'HARASSMENT');
      expect(CommunityCategory.unsafeArea.apiKey, 'UNSAFE_AREA');
      expect(CommunityCategory.theft.apiKey, 'THEFT');
      expect(CommunityCategory.roadSafety.apiKey, 'ROAD_SAFETY');
      expect(CommunityCategory.lostPerson.apiKey, 'LOST_PERSON');
      expect(CommunityCategory.helpfulInfo.apiKey, 'HELPFUL_INFO');
      expect(CommunityCategory.other.apiKey, 'OTHER');
    });

    test(
      'CommunityCategoryExtension.fromString parses valid strings and falls back gracefully',
      () {
        expect(
          CommunityCategoryExtension.fromString('SUSPICIOUS_ACTIVITY'),
          CommunityCategory.suspiciousActivity,
        );
        expect(
          CommunityCategoryExtension.fromString('harassment'),
          CommunityCategory.harassment,
        );
        expect(
          CommunityCategoryExtension.fromString('UNSAFE_AREA'),
          CommunityCategory.unsafeArea,
        );
        expect(
          CommunityCategoryExtension.fromString('THEFT'),
          CommunityCategory.theft,
        );
        expect(
          CommunityCategoryExtension.fromString('ROAD_SAFETY'),
          CommunityCategory.roadSafety,
        );
        expect(
          CommunityCategoryExtension.fromString('LOST_PERSON'),
          CommunityCategory.lostPerson,
        );
        expect(
          CommunityCategoryExtension.fromString('HELPFUL_INFO'),
          CommunityCategory.helpfulInfo,
        );
        expect(
          CommunityCategoryExtension.fromString('OTHER'),
          CommunityCategory.other,
        );
        expect(
          CommunityCategoryExtension.fromString('UNKNOWN_STRING'),
          CommunityCategory.other,
        );
        expect(
          CommunityCategoryExtension.fromString(null),
          CommunityCategory.other,
        );
      },
    );
  });

  group('CommunityComment Model Tests', () {
    test('fromJSON and toJSON correctly serializes comment fields', () {
      final json = {
        'id': 'comm-123',
        'content': 'Police reached the crossing and secured the area.',
        'authorName': 'Rahul V.',
        'authorId': 'user-456',
        'createdAt': '2026-10-21T18:30:00.000Z',
        'isOwner': true,
      };

      final comment = CommunityComment.fromJson(json);
      expect(comment.id, 'comm-123');
      expect(
        comment.content,
        'Police reached the crossing and secured the area.',
      );
      expect(comment.authorName, 'Rahul V.');
      expect(comment.authorId, 'user-456');
      expect(comment.isOwner, true);

      final encoded = comment.toJson();
      expect(encoded['id'], 'comm-123');
      expect(
        encoded['content'],
        'Police reached the crossing and secured the area.',
      );
      expect(encoded['isOwner'], true);
    });

    test('fromJSON handles null / fallback fields without crashing', () {
      final comment = CommunityComment.fromJson({});
      expect(comment.id, '');
      expect(comment.content, '');
      expect(comment.authorName, 'Nirbhay Member');
      expect(comment.isOwner, false);
      expect(comment.createdAt, isNotNull);
    });
  });

  group('CommunityPost Model Tests', () {
    test('fromJSON correctly maps post fields and nested comments', () {
      final json = {
        'id': 'post-789',
        'category': 'UNSAFE_AREA',
        'title': 'Broken street lamps in Sector 14',
        'description': 'Main market alleyway is completely dark after 7 PM.',
        'locationName': 'Sector 14 Market Crossing',
        'latitude': 28.614,
        'longitude': 77.209,
        'upvotesCount': 15,
        'commentsCount': 2,
        'authorName': 'Priya S.',
        'authorId': 'author-101',
        'createdAt': '2026-10-21T17:00:00.000Z',
        'distanceKm': 1.25,
        'hasUpvoted': true,
        'isOwner': false,
        'comments': [
          {
            'id': 'c-1',
            'content': 'Confirmed, took detour today.',
            'authorName': 'Ananya K.',
            'authorId': 'u-2',
            'createdAt': '2026-10-21T17:30:00.000Z',
            'isOwner': false,
          },
        ],
      };

      final post = CommunityPost.fromJson(json);
      expect(post.id, 'post-789');
      expect(post.category, CommunityCategory.unsafeArea);
      expect(post.title, 'Broken street lamps in Sector 14');
      expect(
        post.description,
        'Main market alleyway is completely dark after 7 PM.',
      );
      expect(post.locationName, 'Sector 14 Market Crossing');
      expect(post.latitude, 28.614);
      expect(post.longitude, 77.209);
      expect(post.upvotesCount, 15);
      expect(post.commentsCount, 2);
      expect(post.authorName, 'Priya S.');
      expect(post.distanceKm, 1.25);
      expect(post.hasUpvoted, true);
      expect(post.isOwner, false);
      expect(post.comments.length, 1);
      expect(post.comments.first.content, 'Confirmed, took detour today.');
    });

    test(
      'copyWith properly updates mutable fields like upvote and commentsCount',
      () {
        final post = CommunityPost(
          id: 'post-1',
          category: CommunityCategory.roadSafety,
          title: 'Waterlogging near underpass',
          description: 'Vehicles cannot pass safely.',
          upvotesCount: 5,
          commentsCount: 1,
          authorName: 'Sneha M.',
          authorId: 'u-1',
          createdAt: DateTime.now(),
          hasUpvoted: false,
        );

        final updated = post.copyWith(
          upvotesCount: 6,
          hasUpvoted: true,
          commentsCount: 2,
        );

        expect(updated.id, 'post-1');
        expect(updated.title, 'Waterlogging near underpass');
        expect(updated.upvotesCount, 6);
        expect(updated.hasUpvoted, true);
        expect(updated.commentsCount, 2);
      },
    );

    test(
      'Phase 1 location accuracy: preserves >= 7 decimal precision without swapping',
      () {
        const knownLat = 23.0225123;
        const knownLng = 72.5714567;
        final json = {
          'id': 'post-precision-1',
          'category': 'ROAD_SAFETY',
          'title': 'High Precision Coordinate Test',
          'description': 'Testing 7 decimal precision retention.',
          'latitude': knownLat,
          'longitude': knownLng,
          'upvotesCount': 0,
          'commentsCount': 0,
          'authorName': 'Nirbhay Member',
          'authorId': 'u-test',
          'createdAt': '2026-10-30T10:00:00.000Z',
        };

        final post = CommunityPost.fromJson(json);
        expect(post.latitude, isNotNull);
        expect(post.longitude, isNotNull);

        // Verify no coordinate swapping
        expect(post.latitude, isNot(equals(knownLng)));
        expect(post.longitude, isNot(equals(knownLat)));

        // Verify delta <= 0.000001 degrees
        final latDelta = (post.latitude! - knownLat).abs();
        final lngDelta = (post.longitude! - knownLng).abs();
        expect(latDelta, lessThanOrEqualTo(0.000001));
        expect(lngDelta, lessThanOrEqualTo(0.000001));
      },
    );
  });

  group('Phase 2 Heatmap Density & Confirmations Tests', () {
    test('Named constants match strict specifications', () {
      expect(HeatmapDensityCalculator.confirmationWeight, 0.25);
      expect(HeatmapDensityCalculator.maxReportScore, 2.0);
      expect(HeatmapDensityCalculator.heatmapRadiusMeters, 250.0);
      expect(HeatmapDensityCalculator.thresholdGreenMax, 2.0);
      expect(HeatmapDensityCalculator.thresholdYellowMax, 4.0);
      expect(HeatmapDensityCalculator.thresholdOrangeMax, 7.0);
    });

    test('Report score calculation: 0, 1, 4, 100 confirmations', () {
      expect(HeatmapDensityCalculator.computeReportScore(0), 1.0);
      expect(HeatmapDensityCalculator.computeReportScore(1), 1.25);
      expect(HeatmapDensityCalculator.computeReportScore(4), 2.0);
      expect(HeatmapDensityCalculator.computeReportScore(100), 2.0);
    });

    test(
      'Density level classification for 0, 1, 2, 3, 4, 6, 7 reports (no confirmations)',
      () {
        // 0 reports: 0.0 -> Green (<2)
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(0.0),
          HotspotRiskLevel.green,
        );
        // 1 report: 1.0 -> Green (<2)
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(1.0),
          HotspotRiskLevel.green,
        );
        // 2 reports: 2.0 -> Yellow (2 to <4)
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(2.0),
          HotspotRiskLevel.yellow,
        );
        // 3 reports: 3.0 -> Yellow (2 to <4)
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(3.0),
          HotspotRiskLevel.yellow,
        );
        // 4 reports: 4.0 -> Orange (4 to <7)
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(4.0),
          HotspotRiskLevel.orange,
        );
        // 6 reports: 6.0 -> Orange (4 to <7)
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(6.0),
          HotspotRiskLevel.orange,
        );
        // 7 reports: 7.0 -> Red (>=7)
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(7.0),
          HotspotRiskLevel.red,
        );
      },
    );

    test(
      'Radius R = 250m: points just inside (200m) and just outside (300m)',
      () {
        const center = LatLng(28.6139, 77.2090);
        const insidePoint = LatLng(28.6157, 77.2090); // ~200m north
        const outsidePoint = LatLng(28.6112, 77.2090); // ~300m south

        final reports = [
          (point: center, confirmations: 0),
          (point: insidePoint, confirmations: 0),
          (point: outsidePoint, confirmations: 0),
        ];

        final densityCenter = HeatmapDensityCalculator.computePointDensity(
          targetPoint: center,
          reports: reports,
          radiusMeters: 250.0,
        );
        // center includes itself (1.0) and insidePoint (1.0) = 2.0
        expect(densityCenter, 2.0);

        final densityOutside = HeatmapDensityCalculator.computePointDensity(
          targetPoint: outsidePoint,
          reports: reports,
          radiusMeters: 250.0,
        );
        // outsidePoint includes only itself (1.0)
        expect(densityOutside, 1.0);
      },
    );

    test(
      'Identical points accumulate density score without coordinate distortion',
      () {
        const point = LatLng(28.6139, 77.2090);
        final reports = [
          (point: point, confirmations: 0), // 1.0
          (point: point, confirmations: 4), // 2.0
        ];

        final density = HeatmapDensityCalculator.computePointDensity(
          targetPoint: point,
          reports: reports,
          radiusMeters: 250.0,
        );
        expect(density, 3.0);
        expect(
          HeatmapDensityCalculator.getRiskLevelForDensity(density),
          HotspotRiskLevel.yellow,
        );
      },
    );

    test('Widely spread points stay independent with low density (Green)', () {
      const p1 = LatLng(28.6139, 77.2090);
      const p2 = LatLng(28.7041, 77.1025); // ~15km away
      final reports = [
        (point: p1, confirmations: 0),
        (point: p2, confirmations: 0),
      ];

      final d1 = HeatmapDensityCalculator.computePointDensity(
        targetPoint: p1,
        reports: reports,
        radiusMeters: 250.0,
      );
      final d2 = HeatmapDensityCalculator.computePointDensity(
        targetPoint: p2,
        reports: reports,
        radiusMeters: 250.0,
      );
      expect(d1, 1.0);
      expect(d2, 1.0);
      expect(
        HeatmapDensityCalculator.getRiskLevelForDensity(d1),
        HotspotRiskLevel.green,
      );
      expect(
        HeatmapDensityCalculator.getRiskLevelForDensity(d2),
        HotspotRiskLevel.green,
      );
    });
  });

  group('CommunityScreen Widget Tests', () {
    testWidgets(
      'Renders Community Hub UI with header, CTA banner, and filter controls',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: CommunityScreen())),
        );

        // Verify Header
        expect(find.text('Community Hub'), findsOneWidget);
        expect(
          find.text('Neighborhood safety alerts & verified updates'),
          findsOneWidget,
        );

        // Verify "Report a Safety Concern" banner
        expect(find.text('Report a Safety Concern'), findsOneWidget);
        expect(
          find.text(
            'Alert people nearby about harassment, hazards, or unsafe spots.',
          ),
          findsOneWidget,
        );

        // Verify Tab Switcher
        expect(find.text('Community Alerts'), findsOneWidget);
        expect(find.text('My Reports'), findsOneWidget);

        // Verify Sort Chips
        expect(find.text('Latest'), findsOneWidget);
        expect(find.text('Nearby'), findsOneWidget);
        expect(find.text('Most Upvoted'), findsOneWidget);

        // Verify Floating Action Button
        expect(find.text('Post Report'), findsOneWidget);
      },
    );

    testWidgets('Tapping My Reports switches active view', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: CommunityScreen())),
      );

      // Initially on Community Alerts
      expect(find.text('Latest'), findsOneWidget);

      // Tap "My Reports"
      await tester.tap(find.text('My Reports'));
      await tester.pump();

      // On My Reports, the sort and category sub-filters are hidden
      expect(find.text('Latest'), findsNothing);
      expect(find.text('Most Upvoted'), findsNothing);
    });
  });
}
