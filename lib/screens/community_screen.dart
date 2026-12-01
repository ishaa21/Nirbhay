import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import '../models/community_post_model.dart';
import '../models/safety_hotspot_model.dart';
import '../services/api_config.dart';
import '../services/community_service.dart';
import '../services/nearby_service.dart';
import '../widgets/hotspot_details_sheet.dart';
import '../widgets/location_picker_dialog.dart';
import '../l10n/app_localizations.dart';

enum CommunityTab { alerts, heatmap, myReports }

class _SafetyReportMarkerData {
  final String id;
  final double latitude;
  final double longitude;
  final String category;
  final String title;
  final String description;
  final String locationName;
  final DateTime createdAt;
  final HotspotRiskLevel riskLevel;
  final double riskScore;
  final Color color;
  final IconData icon;
  final int confirmationsCount;
  final SafetyHotspotModel? hotspot;
  final CommunityPost? post;

  const _SafetyReportMarkerData({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.category,
    required this.title,
    required this.description,
    required this.locationName,
    required this.createdAt,
    required this.riskLevel,
    required this.riskScore,
    required this.color,
    required this.icon,
    this.confirmationsCount = 0,
    this.hotspot,
    this.post,
  });

  _SafetyReportMarkerData copyWith({
    HotspotRiskLevel? riskLevel,
    double? riskScore,
    Color? color,
    int? confirmationsCount,
  }) {
    return _SafetyReportMarkerData(
      id: id,
      latitude: latitude,
      longitude: longitude,
      category: category,
      title: title,
      description: description,
      locationName: locationName,
      createdAt: createdAt,
      riskLevel: riskLevel ?? this.riskLevel,
      riskScore: riskScore ?? this.riskScore,
      color: color ?? this.color,
      icon: icon,
      confirmationsCount: confirmationsCount ?? this.confirmationsCount,
      hotspot: hotspot,
      post: post,
    );
  }
}

/// Pure calculation utilities and named constants for Phase 2 Heatmap Density
class HeatmapDensityCalculator {
  // Phase 2: Heatmap Density Named Constants
  // Report score = 1 + 0.25 x confirmations, with maximum 2.0.
  static const double confirmationWeight = 0.25;
  static const double maxReportScore = 2.0;

  // Real Haversine density radius R = 250 m
  static const double heatmapRadiusMeters = 250.0;

  // Fixed score thresholds (never normalised by dataset maximum)
  // Score below 2: Green (Low). 2 to below 4: Yellow (Moderate). 4 to below 7: Orange (Elevated). 7 or more: Red (High).
  static const double thresholdGreenMax = 2.0;
  static const double thresholdYellowMax = 4.0;
  static const double thresholdOrangeMax = 7.0;

  static const Color colorLowGreen = Color(0xFF00E676);
  static const Color colorModerateYellow = Color(0xFFFFD600);
  static const Color colorElevatedOrange = Color(0xFFFF9100);
  static const Color colorHighRed = Color(0xFFE53935);

  /// Computes individual report score = 1 + 0.25 * confirmations (max 2.0).
  static double computeReportScore(int confirmations) {
    final conf = math.max(0, confirmations);
    return (1.0 + conf * confirmationWeight).clamp(1.0, maxReportScore);
  }

  /// Maps density score to fixed HotspotRiskLevel
  static HotspotRiskLevel getRiskLevelForDensity(double score) {
    if (score < thresholdGreenMax) return HotspotRiskLevel.green;
    if (score < thresholdYellowMax) return HotspotRiskLevel.yellow;
    if (score < thresholdOrangeMax) return HotspotRiskLevel.orange;
    return HotspotRiskLevel.red;
  }

  /// Maps risk level to its fixed color
  static Color getColorForRiskLevel(HotspotRiskLevel level) {
    switch (level) {
      case HotspotRiskLevel.green:
        return colorLowGreen;
      case HotspotRiskLevel.yellow:
        return colorModerateYellow;
      case HotspotRiskLevel.orange:
        return colorElevatedOrange;
      case HotspotRiskLevel.red:
        return colorHighRed;
    }
  }

  /// Calculates point density score = sum of scores of all reports within radius R (250m)
  static double computePointDensity({
    required LatLng targetPoint,
    required List<({LatLng point, int confirmations})> reports,
    double radiusMeters = heatmapRadiusMeters,
  }) {
    const distanceCalc = Distance();
    double densityScore = 0.0;
    for (final report in reports) {
      final dist = distanceCalc.as(LengthUnit.Meter, targetPoint, report.point);
      if (dist <= radiusMeters) {
        densityScore += computeReportScore(report.confirmations);
      }
    }
    return densityScore;
  }
}

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen>
    with SingleTickerProviderStateMixin {
  // ── Color tokens matching design spec ────────────────────────────────────────
  static const Color _primary = Color(0xFF301427);
  static const Color _surface = Color(0xFFFCF8F9);
  static const Color _cardBg = Color(0xFFFFFFFF);
  static const Color _secondaryContainer = Color(0xFFF2D9E4);
  static const Color _onSecondaryContainer = Color(0xFF705D67);
  static const Color _onSurface = Color(0xFF1B1B1C);
  static const Color _onSurfaceVariant = Color(0xFF4E4449);
  static const Color _cardBorder = Color(0x1A301427);
  static const Color _border = Color(0xFFD1C3C9);

  // ── Phase 2: Heatmap Density Named Constants & Helpers (forwarded from HeatmapDensityCalculator) ─
  static const double heatmapRadiusMeters =
      HeatmapDensityCalculator.heatmapRadiusMeters;
  static const Color colorLowGreen = HeatmapDensityCalculator.colorLowGreen;
  static const Color colorModerateYellow =
      HeatmapDensityCalculator.colorModerateYellow;
  static const Color colorElevatedOrange =
      HeatmapDensityCalculator.colorElevatedOrange;
  static const Color colorHighRed = HeatmapDensityCalculator.colorHighRed;

  static double computeReportScore(int confirmations) =>
      HeatmapDensityCalculator.computeReportScore(confirmations);

  static HotspotRiskLevel getRiskLevelForDensity(double score) =>
      HeatmapDensityCalculator.getRiskLevelForDensity(score);

  static Color getColorForRiskLevel(HotspotRiskLevel level) =>
      HeatmapDensityCalculator.getColorForRiskLevel(level);

  // ── State variables ─────────────────────────────────────────────────────────
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  List<CommunityPost> _posts = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;

  int _currentPage = 1;
  bool _hasMore = false;

  // Filter & Tab State
  String _selectedCategory = 'ALL';
  String _selectedSort = 'latest'; // 'latest', 'nearby', 'most_upvoted'
  CommunityTab _activeTab = CommunityTab.alerts;
  bool get _isMyPostsView => _activeTab == CommunityTab.myReports;

  // Heatmap State
  final MapController _heatMapController = MapController();
  List<SafetyHotspotModel> _hotspots = [];
  bool _isLoadingHotspots = false;
  String _selectedHotspotCategory = 'ALL';
  bool _skipNextAutoFit = false;
  bool _isMapFullscreen = false;

  Position? _currentPosition;
  bool _isLocating = false;

  @override
  void initState() {
    super.initState();
    _fetchFeed(resetPage: true);
    _fetchSafetyHotspots();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    _heatMapController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoadingMore && _hasMore && !_isLoading) {
        _loadMorePosts();
      }
    }
  }

  // ── Data Fetching ──────────────────────────────────────────────────────────

  Future<void> _fetchFeed({bool resetPage = false}) async {
    if (resetPage) {
      setState(() {
        _currentPage = 1;
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      Map<String, dynamic> res;

      if (_isMyPostsView) {
        res = await CommunityService().getMyPosts(
          page: _currentPage,
          limit: 15,
        );
      } else {
        res = await CommunityService().getPosts(
          page: _currentPage,
          limit: 15,
          category: _selectedCategory,
          sort: _selectedSort,
          latitude: _currentPosition?.latitude,
          longitude: _currentPosition?.longitude,
        );
      }

      if (!mounted) return;

      if (res['success'] == true) {
        final List<CommunityPost> loaded =
            res['posts'] as List<CommunityPost>? ?? [];
        setState(() {
          _posts = loaded;
          _hasMore = res['hasMore'] as bool? ?? false;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = res['message'] ?? 'Failed to load safety alerts.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Connection error. Please pull to refresh.';
      });
    }
  }

  Future<void> _loadMorePosts() async {
    setState(() => _isLoadingMore = true);
    final nextPage = _currentPage + 1;

    try {
      Map<String, dynamic> res;
      if (_isMyPostsView) {
        res = await CommunityService().getMyPosts(page: nextPage, limit: 15);
      } else {
        res = await CommunityService().getPosts(
          page: nextPage,
          limit: 15,
          category: _selectedCategory,
          sort: _selectedSort,
          latitude: _currentPosition?.latitude,
          longitude: _currentPosition?.longitude,
        );
      }

      if (!mounted) return;

      if (res['success'] == true) {
        final List<CommunityPost> loaded =
            res['posts'] as List<CommunityPost>? ?? [];
        setState(() {
          _currentPage = nextPage;
          _posts.addAll(loaded);
          _hasMore = res['hasMore'] as bool? ?? false;
          _isLoadingMore = false;
        });
      } else {
        setState(() => _isLoadingMore = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _requestNearbyLocation() async {
    setState(() => _isLocating = true);
    final res = await NearbyService().getCurrentLocation(forceFresh: true);
    if (!mounted) return;
    setState(() => _isLocating = false);

    if (res.isSuccess && res.position != null) {
      setState(() {
        _currentPosition = res.position;
        _selectedSort = 'nearby';
      });
      _fetchFeed(resetPage: true);
    } else {
      LocationHelper.showLocationErrorGuidance(
        context,
        type: res.type,
        onRetry: _requestNearbyLocation,
      );
    }
  }

  // ── Upvote Handler ─────────────────────────────────────────────────────────

  Future<void> _handleToggleUpvote(CommunityPost post) async {
    final oldUpvoted = post.hasUpvoted;
    final oldCount = post.upvotesCount;
    final newUpvoted = !oldUpvoted;
    final newCount = newUpvoted
        ? oldCount + 1
        : (oldCount > 0 ? oldCount - 1 : 0);
    final newConfCount = newUpvoted
        ? post.confirmationsCount + 1
        : (post.confirmationsCount > 0 ? post.confirmationsCount - 1 : 0);

    // Optimistic UI update
    setState(() {
      final index = _posts.indexWhere((p) => p.id == post.id);
      if (index != -1) {
        _posts[index] = post.copyWith(
          hasUpvoted: newUpvoted,
          upvotesCount: newCount,
          confirmationsCount: newConfCount,
        );
      }
    });

    final res = await CommunityService().toggleUpvote(post.id);
    if (!mounted) return;

    if (res['success'] != true) {
      // Revert optimistic update on failure
      setState(() {
        final index = _posts.indexWhere((p) => p.id == post.id);
        if (index != -1) {
          _posts[index] = post.copyWith(
            hasUpvoted: oldUpvoted,
            upvotesCount: oldCount,
            confirmationsCount: post.confirmationsCount,
          );
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'Could not update vote.')),
      );
    } else {
      // Confirm with exact server counts
      setState(() {
        final index = _posts.indexWhere((p) => p.id == post.id);
        if (index != -1) {
          final serverConf =
              res['confirmationsCount'] as int? ??
              res['upvotesCount'] as int? ??
              newCount;
          _posts[index] = _posts[index].copyWith(
            hasUpvoted: res['upvoted'] as bool? ?? newUpvoted,
            upvotesCount: res['upvotesCount'] as int? ?? newCount,
            confirmationsCount: serverConf,
          );
        }
      });
    }
  }

  // ── Safety Heatmap Logic ───────────────────────────────────────────────────

  Future<void> _fetchSafetyHotspots({bool resetZoom = false}) async {
    setState(() => _isLoadingHotspots = true);
    try {
      final res = await CommunityService().getSafetyHotspots(
        category: _selectedHotspotCategory == 'ALL'
            ? null
            : _selectedHotspotCategory,
        all: true,
        individual: true,
      );
      if (mounted &&
          res['success'] == true &&
          res['hotspots'] is List<SafetyHotspotModel>) {
        setState(() {
          _hotspots = res['hotspots'] as List<SafetyHotspotModel>;
        });
        if ((_activeTab == CommunityTab.heatmap && !_skipNextAutoFit) ||
            resetZoom) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fitMapToHotspots();
          });
        }
      }
    } catch (e) {
      debugPrint('[CommunityScreen] Error fetching safety hotspots: $e');
    } finally {
      if (mounted) setState(() => _isLoadingHotspots = false);
    }
  }

  void _openHotspotDetails(SafetyHotspotModel hotspot) {
    HotspotDetailsSheet.show(
      context,
      hotspot: hotspot,
      onFeedbackSubmitted: () => _fetchSafetyHotspots(),
    );
  }

  void _fitMapToHotspots() {
    final points = _getEffectiveHotspots()
        .map((h) => LatLng(h.latitude, h.longitude))
        .toList();

    if (points.isEmpty) {
      if (_currentPosition != null) {
        _centerOnUser();
      }
      return;
    }

    if (points.length == 1) {
      try {
        _heatMapController.move(points.first, 15.0);
      } catch (_) {}
      return;
    }

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final pt in points) {
      if (pt.latitude < minLat) minLat = pt.latitude;
      if (pt.latitude > maxLat) maxLat = pt.latitude;
      if (pt.longitude < minLng) minLng = pt.longitude;
      if (pt.longitude > maxLng) maxLng = pt.longitude;
    }

    if ((maxLat - minLat).abs() < 0.005) {
      minLat -= 0.005;
      maxLat += 0.005;
    }
    if ((maxLng - minLng).abs() < 0.005) {
      minLng -= 0.005;
      maxLng += 0.005;
    }

    try {
      final bounds = LatLngBounds(
        LatLng(minLat, minLng),
        LatLng(maxLat, maxLng),
      );
      _heatMapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 50),
          maxZoom: 16.0,
          minZoom: 3.0,
        ),
      );
    } catch (e) {
      debugPrint('[CommunityScreen] fitCamera error: $e');
    }
  }

  Future<void> _centerOnUser({bool forceRefresh = false}) async {
    setState(() => _isLocating = true);
    final res = await NearbyService().getCurrentLocation(
      forceFresh: forceRefresh,
    );
    if (!mounted) return;
    setState(() => _isLocating = false);

    if (res.isSuccess && res.position != null) {
      final pos = res.position!;
      setState(() => _currentPosition = pos);
      try {
        _heatMapController.move(LatLng(pos.latitude, pos.longitude), 15.5);
      } catch (e) {
        debugPrint('[CommunityScreen] heatMapController move error: $e');
      }
    } else {
      LocationHelper.showLocationErrorGuidance(
        context,
        type: res.type,
        onRetry: () => _centerOnUser(forceRefresh: true),
      );
    }
  }

  SafetyHotspotModel _createHotspotForReport(_SafetyReportMarkerData report) {
    return SafetyHotspotModel(
      id: report.id.startsWith('hotspot_') ? report.id : 'hotspot_${report.id}',
      latitude: report.latitude,
      longitude: report.longitude,
      radiusMeters: heatmapRadiusMeters,
      riskScore: report.riskScore,
      riskLevel: report.riskLevel,
      primaryCategory: report.category,
      categoryCounts: {report.category: 1},
      reportCount: 1,
      independentAuthorCount: 1,
      latestReportAt: report.createdAt,
      verificationStatus:
          report.hotspot?.verificationStatus ??
          HotspotVerificationStatus.communityReported,
      locationName: report.locationName,
      summary: report.title,
      confirmationsCount: report.confirmationsCount,
      disputesCount: report.hotspot?.disputesCount ?? 0,
      reports: [
        HotspotReportItem(
          id: report.id,
          category: report.category,
          title: report.title,
          description: report.description,
          locationName: report.locationName,
          latitude: report.latitude,
          longitude: report.longitude,
          createdAt: report.createdAt,
          upvotesCount: report.post?.upvotesCount ?? report.confirmationsCount,
          confirmationsCount: report.confirmationsCount,
          authorFullName: report.post?.authorName ?? 'Community Member',
        ),
      ],
    );
  }

  /// Collects every safety report as an individual unmerged entry with its exact stored
  /// geographical coordinates, guaranteeing 1:1 marker-to-report fidelity.
  List<_SafetyReportMarkerData> _getAllSafetyReports() {
    final Map<String, _SafetyReportMarkerData> reportMap = {};

    // 1. Process reports from backend safety hotspots
    for (final hotspot in _hotspots) {
      if (hotspot.reports.isNotEmpty) {
        for (final r in hotspot.reports) {
          // STRICT RULE: Require original report coordinates.
          // Never substitute hotspot centroid coordinates for individual reports.
          if (r.latitude == null || r.longitude == null) {
            debugPrint(
              '[CommunityScreen] Data error: Report ${r.id} missing original coordinates. Skipping.',
            );
            continue;
          }
          final lat = r.latitude!;
          final lng = r.longitude!;
          final cat = r.category;
          final catExt = CommunityCategoryExtension.fromString(cat);
          reportMap[r.id] = _SafetyReportMarkerData(
            id: r.id,
            latitude: lat,
            longitude: lng,
            category: cat,
            title: r.title,
            description: r.description,
            locationName: r.locationName ?? hotspot.locationName,
            createdAt: r.createdAt,
            riskLevel: hotspot.riskLevel,
            riskScore: hotspot.riskScore,
            color: hotspot.color,
            icon: catExt.icon,
            confirmationsCount: r.confirmationsCount,
            hotspot: hotspot,
          );
        }
      } else {
        // Hotspot centroid without individual report decomposition:
        // Do NOT create fake report pins from centroid coordinates.
        debugPrint(
          '[CommunityScreen] Hotspot ${hotspot.id} contains no individual report objects. Centroid coordinates will not be displayed as an individual incident marker.',
        );
      }
    }

    // 2. Process all geotagged feed posts
    for (final post in _posts) {
      if (post.latitude == null || post.longitude == null) continue;
      final postId = post.id;
      final confCount = post.confirmationsCount;
      if (reportMap.containsKey(postId)) {
        final existing = reportMap[postId]!;
        // Maintain exact stored coordinates from post and attach post object
        reportMap[postId] = _SafetyReportMarkerData(
          id: existing.id,
          latitude: post.latitude!,
          longitude: post.longitude!,
          category: post.category.apiKey,
          title: post.title.isNotEmpty ? post.title : existing.title,
          description: post.description.isNotEmpty
              ? post.description
              : existing.description,
          locationName: post.locationName ?? existing.locationName,
          createdAt: post.createdAt,
          riskLevel: existing.riskLevel,
          riskScore: existing.riskScore,
          color: existing.color,
          icon: post.category.icon,
          confirmationsCount: confCount,
          hotspot: existing.hotspot,
          post: post,
        );
      } else {
        reportMap[postId] = _SafetyReportMarkerData(
          id: postId,
          latitude: post.latitude!,
          longitude: post.longitude!,
          category: post.category.apiKey,
          title: post.title,
          description: post.description,
          locationName: post.locationName ?? 'Report Location',
          createdAt: post.createdAt,
          riskLevel: HotspotRiskLevel.green,
          riskScore: computeReportScore(confCount),
          color: colorLowGreen,
          icon: post.category.icon,
          confirmationsCount: confCount,
          post: post,
        );
      }
    }

    var list = reportMap.values.toList();
    if (_selectedHotspotCategory != 'ALL') {
      list = list
          .where(
            (r) =>
                r.category.toUpperCase() ==
                _selectedHotspotCategory.toUpperCase(),
          )
          .toList();
    }

    // Phase 2: Compute real density score for each report point = sum of scores within R = 250m
    const distanceCalc = Distance();
    final List<_SafetyReportMarkerData> scoredList = [];

    for (int i = 0; i < list.length; i++) {
      final target = list[i];
      final targetPoint = LatLng(target.latitude, target.longitude);
      double densityScore = 0.0;

      for (int j = 0; j < list.length; j++) {
        final other = list[j];
        final otherPoint = LatLng(other.latitude, other.longitude);
        final dist = distanceCalc.as(LengthUnit.Meter, targetPoint, otherPoint);
        if (dist <= heatmapRadiusMeters) {
          densityScore += computeReportScore(other.confirmationsCount);
        }
      }

      final level = getRiskLevelForDensity(densityScore);
      final color = getColorForRiskLevel(level);

      scoredList.add(
        target.copyWith(
          riskScore: densityScore,
          riskLevel: level,
          color: color,
        ),
      );
    }

    return scoredList;
  }

  /// Provides individual SafetyHotspotModel points using their exact coordinates
  /// for the background continuous heatmap density layer.
  List<SafetyHotspotModel> _getEffectiveHotspots() {
    final reports = _getAllSafetyReports();
    return reports.map((r) => _createHotspotForReport(r)).toList();
  }

  void _openIndividualReportDetails(_SafetyReportMarkerData report) {
    final hotspot = _createHotspotForReport(report);
    _openHotspotDetails(hotspot);
  }

  void _viewPostOnHeatmap(CommunityPost post) {
    if (post.latitude == null || post.longitude == null) return;
    _skipNextAutoFit = true;
    setState(() {
      _activeTab = CommunityTab.heatmap;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _heatMapController.move(LatLng(post.latitude!, post.longitude!), 16.0);
      } catch (_) {}
      final reports = _getAllSafetyReports();
      final matchingReport = reports.firstWhere(
        (r) => r.id == post.id,
        orElse: () => _SafetyReportMarkerData(
          id: post.id,
          latitude: post.latitude!,
          longitude: post.longitude!,
          category: post.category.apiKey,
          title: post.title,
          description: post.description,
          locationName: post.locationName ?? 'Report Location',
          createdAt: post.createdAt,
          riskLevel: HotspotRiskLevel.yellow,
          riskScore: 1.0,
          color: post.category.color,
          icon: post.category.icon,
          post: post,
        ),
      );
      _openIndividualReportDetails(matchingReport);
    });
  }

  Widget _buildHeatmapView() {
    final effectiveHotspots = _getEffectiveHotspots();
    final initialCenter = _currentPosition != null
        ? LatLng(_currentPosition!.latitude, _currentPosition!.longitude)
        : (effectiveHotspots.isNotEmpty
              ? LatLng(
                  effectiveHotspots.first.latitude,
                  effectiveHotspots.first.longitude,
                )
              : const LatLng(22.546, 72.923));

    return Stack(
      children: [
        // 1. FlutterMap with OSM raster tiles
        FlutterMap(
          mapController: _heatMapController,
          options: MapOptions(
            initialCenter: initialCenter,
            initialZoom: 12.0,
            minZoom: 3.0,
            maxZoom: 18.0,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
            onMapReady: () {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                if (_skipNextAutoFit) {
                  _skipNextAutoFit = false;
                } else {
                  _fitMapToHotspots();
                }
              });
            },
          ),
          children: [
            TileLayer(
              urlTemplate: ApiConfig.mapRasterTileUrl,
              userAgentPackageName: ApiConfig.mapUserAgentPackage,
              maxZoom: 19,
            ),
            // 1. Continuous Organic Thermal Heatmap Cloud (KDE Density Field)
            if (effectiveHotspots.isNotEmpty)
              ThermalHeatmapLayer(hotspots: effectiveHotspots),
            // Centroid markers & user location
            MarkerLayer(markers: _buildHeatmapMarkers()),
          ],
        ),

        // 2. Category Filter Pills across the top
        Positioned(
          top: 10,
          left: 12,
          right: 12,
          child: _buildHeatmapCategoryBar(),
        ),

        // 3. Floating map buttons (Re-center, Fit all hotspots, Refresh, Fullscreen)
        Positioned(
          right: 14,
          top: _isMapFullscreen ? 16 : 56,
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: 'heatmap_fullscreen',
                backgroundColor: Colors.white,
                foregroundColor: _primary,
                elevation: 3,
                tooltip: _isMapFullscreen
                    ? 'Exit Fullscreen'
                    : 'Fullscreen Map',
                onPressed: () =>
                    setState(() => _isMapFullscreen = !_isMapFullscreen),
                child: Icon(
                  _isMapFullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  size: 18,
                ),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'heatmap_recenter',
                backgroundColor: Colors.white,
                foregroundColor: _primary,
                elevation: 3,
                tooltip: 'My Location',
                onPressed: _isLocating
                    ? null
                    : () => _centerOnUser(forceRefresh: true),
                child: _isLocating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _primary,
                        ),
                      )
                    : const Icon(Icons.my_location_rounded, size: 18),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'heatmap_fit_bounds',
                backgroundColor: Colors.white,
                foregroundColor: _primary,
                elevation: 3,
                tooltip: 'Fit All Reports',
                onPressed: _fitMapToHotspots,
                child: const Icon(Icons.crop_free_rounded, size: 18),
              ),
              const SizedBox(height: 8),
              FloatingActionButton.small(
                heroTag: 'heatmap_refresh',
                backgroundColor: Colors.white,
                foregroundColor: _primary,
                elevation: 3,
                tooltip: 'Refresh Heatmap',
                onPressed: () => _fetchSafetyHotspots(),
                child: _isLoadingHotspots
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _primary,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
              ),
            ],
          ),
        ),

        // 3b. Fullscreen Exit floating pill
        if (_isMapFullscreen)
          Positioned(
            top: 16,
            left: 14,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              elevation: 4,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _isMapFullscreen = false),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(
                        Icons.fullscreen_exit_rounded,
                        size: 18,
                        color: _primary,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Exit Fullscreen',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: _primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // 3c. Empty State Overlay when no reports exist in selected view
        if (effectiveHotspots.isEmpty && !_isLoadingHotspots)
          Positioned(
            top: _isMapFullscreen ? 70 : 110,
            left: 20,
            right: 80,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _cardBorder),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: _primary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _selectedHotspotCategory == 'ALL'
                          ? 'No community safety reports in this area yet.'
                          : 'No $_selectedHotspotCategory reports found in this area.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: _onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // 4. Bottom Legend and Status Summary Pill
        Positioned(
          left: 14,
          right: 76,
          bottom: 14,
          child: _buildHeatmapLegendCard(),
        ),

        // 5. Loading overlay
        if (_isLoadingHotspots)
          Positioned(
            top: 56,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _primary,
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Updating report hotspots...',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Marker> _buildHeatmapMarkers() {
    final markers = <Marker>[];

    // User location marker
    if (_currentPosition != null) {
      markers.add(
        Marker(
          point: LatLng(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
          ),
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => _centerOnUser(forceRefresh: true),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.person_pin_circle_rounded,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Safety report markers - unclustered individual report markers
    final allReports = _getAllSafetyReports();

    // Group reports ONLY when their geographical coordinates are 100% strictly identical
    // (exact same double values). Do NOT snap or shift nearby markers.
    // If coordinates are identical, a selection bottom sheet is provided on tap.
    final Map<String, List<_SafetyReportMarkerData>> coLocatedGroupsMap = {};

    for (final report in allReports) {
      final key = '${report.latitude.toStringAsFixed(8)}_${report.longitude.toStringAsFixed(8)}';
      coLocatedGroupsMap.putIfAbsent(key, () => []).add(report);
    }

    for (final entry in coLocatedGroupsMap.entries) {
      final group = entry.value;
      if (group.length == 1) {
        final report = group.first;
        debugPrint(
          '[REPORT_COORD_PIPELINE] FLUTTER_MARKER_RENDER: ReportID=${report.id}, '
          'MarkerLat=${report.latitude.toStringAsFixed(7)}, MarkerLng=${report.longitude.toStringAsFixed(7)}',
        );
        markers.add(
          _buildHeatmapPinMarker(
            point: LatLng(report.latitude, report.longitude),
            color: report.color,
            shadowColor: report.color,
            onTap: () => _openIndividualReportDetails(report),
            child: Icon(report.icon, size: 13, color: Colors.white),
          ),
        );
      } else {
        // Co-located overlapping reports at the exact same geographical coordinate.
        // Render a distinct stacked pin marker at their exact coordinate that opens
        // the disambiguation selection bottom sheet.
        final exactPoint = LatLng(group.first.latitude, group.first.longitude);
        debugPrint(
          '[REPORT_COORD_PIPELINE] FLUTTER_COLOCATED_STACK_RENDER: Count=${group.length}, '
          'ReportIDs=${group.map((g) => g.id).toList()}, MarkerLat=${exactPoint.latitude.toStringAsFixed(7)}, '
          'MarkerLng=${exactPoint.longitude.toStringAsFixed(7)}',
        );
        markers.add(
          _buildCoLocatedHeatmapPinMarker(
            point: exactPoint,
            reports: group,
          ),
        );
      }
    }

    return markers;
  }

  Marker _buildHeatmapPinMarker({
    required LatLng point,
    required Color color,
    required Color shadowColor,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return Marker(
      point: point,
      width: 44,
      height: 44,
      alignment: Alignment.center,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.0),
              boxShadow: [
                BoxShadow(
                  color: shadowColor.withOpacity(0.55),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }

  Marker _buildCoLocatedHeatmapPinMarker({
    required LatLng point,
    required List<_SafetyReportMarkerData> reports,
  }) {
    // Highest severity color in the co-located group
    Color pinColor = reports.first.color;
    for (final r in reports) {
      if (r.riskLevel == HotspotRiskLevel.red) {
        pinColor = const Color(0xFFE53935);
        break;
      } else if (r.riskLevel == HotspotRiskLevel.orange &&
          pinColor != const Color(0xFFE53935)) {
        pinColor = const Color(0xFFFB8C00);
      }
    }

    return Marker(
      point: point,
      width: 48,
      height: 48,
      alignment: Alignment.center,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showCoLocatedReportsSheet(reports),
        child: Center(
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Subtle back-shadow layer representing stack
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: pinColor.withOpacity(0.65),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
              // Front pin
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: pinColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.0),
                  boxShadow: [
                    BoxShadow(
                      color: pinColor.withOpacity(0.55),
                      blurRadius: 7,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    reports.first.icon,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
              // Count badge
              Positioned(
                bottom: -3,
                right: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1B1C),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                  child: Text(
                    '+${reports.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCoLocatedReportsSheet(List<_SafetyReportMarkerData> reports) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.75,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 20,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD1C3C9),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2D9E4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.layers_rounded,
                        color: _primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${reports.length} Reports at this Location',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _primary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            reports.first.locationName,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF705D67),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Color(0xFF705D67),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Multiple incidents were reported at this spot. Select any report below to inspect its details:',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: Color(0xFFE5DCE0)),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  itemCount: reports.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final report = reports[index];
                    final catExt = CommunityCategoryExtension.fromString(
                      report.category,
                    );
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _openIndividualReportDetails(report);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFCF8F9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE5DCE0)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: report.color.withOpacity(0.16),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: report.color,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                catExt.icon,
                                size: 18,
                                color: report.color,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          report.title,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: _onSurface,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: report.color.withOpacity(0.16),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          report.category.replaceAll('_', ' '),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: report.color,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (report.description.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      report.description,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF4E4449),
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.access_time_rounded,
                                        size: 12,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _formatReportTime(report.createdAt),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const Spacer(),
                                      const Text(
                                        'View Details →',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: _primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  String _formatReportTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Widget _buildHeatmapCategoryBar() {
    final l10n = AppLocalizations.of(context);
    final categories = [
      {
        'key': 'ALL',
        'label': l10n.translate('allSafetyCategories'),
        'icon': Icons.radar_rounded,
      },
      {
        'key': 'HARASSMENT',
        'label': l10n.translate('catHarassment'),
        'icon': Icons.warning_rounded,
      },
      {
        'key': 'UNSAFE_AREA',
        'label': l10n.translate('catUnsafeArea'),
        'icon': Icons.visibility_off_rounded,
      },
      {
        'key': 'SUSPICIOUS_ACTIVITY',
        'label': l10n.translate('catSuspiciousActivity'),
        'icon': Icons.remove_red_eye_rounded,
      },
      {
        'key': 'THEFT',
        'label': l10n.translate('catTheft'),
        'icon': Icons.pan_tool_rounded,
      },
      {
        'key': 'ROAD_SAFETY',
        'label': l10n.translate('catRoadSafety'),
        'icon': Icons.traffic_rounded,
      },
      {
        'key': 'LOST_PERSON',
        'label': l10n.catLostPerson,
        'icon': Icons.person_search_outlined,
      },
      {
        'key': 'HELPFUL_INFO',
        'label': l10n.catHelpfulInfo,
        'icon': Icons.info_outline,
      },
      {'key': 'OTHER', 'label': l10n.catOther, 'icon': Icons.category_outlined},
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = _selectedHotspotCategory == cat['key'];
          return InkWell(
            onTap: () {
              setState(() => _selectedHotspotCategory = cat['key'] as String);
              _fetchSafetyHotspots();
            },
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFFE53935)
                    : Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected ? const Color(0xFFB71C1C) : _border,
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    cat['icon'] as IconData,
                    size: 13,
                    color: isSelected ? Colors.white : _primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    cat['label'] as String,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.w500,
                      color: isSelected ? Colors.white : _primary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeatmapLegendCard() {
    final effective = _getEffectiveHotspots();
    final int totalReports = effective.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _cardBg.withOpacity(0.96),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights_rounded, color: _primary, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Reported Incident Concentration ($totalReports report${totalReports == 1 ? '' : 's'})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'Tap pin',
                style: TextStyle(
                  fontSize: 10.5,
                  color: _onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Continuous Thermal Density Gradient Bar
          Container(
            height: 6,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: const LinearGradient(
                colors: [
                  colorLowGreen, // < 2: Green (Low)
                  colorModerateYellow, // 2 to < 4: Yellow (Moderate)
                  colorElevatedOrange, // 4 to < 7: Orange (Elevated)
                  colorHighRed, // >= 7: Red (High)
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Low (<2)',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2E7D32),
                ),
              ),
              Text(
                'Mod (2–<4)',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFF57F17),
                ),
              ),
              Text(
                'Elev (4–<7)',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFE65100),
                ),
              ),
              Text(
                'High (≥7)',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE53935),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Score: Report = 1 pt · Confirmation = +0.25 (max 2) · Radius R = 250m',
            style: TextStyle(
              fontSize: 8.5,
              color: _onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  // ── Build UI ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isFullscreenHeatmap =
        _isMapFullscreen && _activeTab == CommunityTab.heatmap;

    return Scaffold(
      backgroundColor: _surface,
      body: SafeArea(
        child: Column(
          children: [
            if (!isFullscreenHeatmap)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),
                    if (_activeTab != CommunityTab.heatmap) ...[
                      const SizedBox(height: 10),
                      _buildReportIncidentCTA(),
                    ],
                    const SizedBox(height: 10),
                    _buildViewSwitcher(),
                  ],
                ),
              ),
            Expanded(
              child: _activeTab == CommunityTab.heatmap
                  ? _buildHeatmapView()
                  : RefreshIndicator(
                      color: _primary,
                      onRefresh: () => _fetchFeed(resetPage: true),
                      child: CustomScrollView(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        slivers: [
                          if (_activeTab == CommunityTab.alerts) ...[
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  10,
                                ),
                                child: Column(
                                  children: [
                                    _buildSortFilterRow(),
                                    const SizedBox(height: 10),
                                    _buildCategoryFilterCarousel(),
                                  ],
                                ),
                              ),
                            ),
                          ],

                          // Post Feed List
                          if (_isLoading)
                            const SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: _primary,
                                ),
                              ),
                            )
                          else if (_errorMessage != null)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: _buildErrorState(),
                            )
                          else if (_posts.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: _buildEmptyState(),
                            )
                          else ...[
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate((
                                  context,
                                  index,
                                ) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: _buildPostCard(_posts[index]),
                                  );
                                }, childCount: _posts.length),
                              ),
                            ),
                            if (_isLoadingMore)
                              const SliverToBoxAdapter(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: _primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            const SliverToBoxAdapter(
                              child: SizedBox(height: 80),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: _activeTab == CommunityTab.heatmap
          ? FloatingActionButton.small(
              heroTag: 'community_heatmap_fab',
              onPressed: _showCreatePostSheet,
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              tooltip: AppLocalizations.of(context).translate('createReport'),
              child: const Icon(Icons.campaign_outlined, size: 20),
            )
          : FloatingActionButton.extended(
              heroTag: 'community_extended_fab',
              onPressed: _showCreatePostSheet,
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.campaign_outlined),
              label: Text(
                AppLocalizations.of(context).translate('createReport'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
    );
  }

  // ── Header & Navigation ────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).translate('communityHubHeading'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: _primary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                AppLocalizations.of(context).translate('communitySubtitle'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: _onSurfaceVariant),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: AppLocalizations.of(context).refresh,
          onPressed: () {
            _fetchFeed(resetPage: true);
            _fetchSafetyHotspots(resetZoom: true);
          },
          icon: const Icon(Icons.refresh_rounded, color: _primary),
        ),
      ],
    );
  }

  Widget _buildReportIncidentCTA() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF301427), Color(0xFF4A203C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _primary.withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _showCreatePostSheet,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_alert_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(
                          context,
                        ).translate('reportSafetyConcern'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        AppLocalizations.of(
                          context,
                        ).translate('reportSafetyConcernSub'),
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFE2D0DC),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildViewSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _secondaryContainer.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSwitcherItem(
              tab: CommunityTab.alerts,
              label: AppLocalizations.of(context).translate('communityAlerts'),
              icon: Icons.dynamic_feed_rounded,
              onTap: () {
                if (_activeTab != CommunityTab.alerts) {
                  setState(() => _activeTab = CommunityTab.alerts);
                  _fetchFeed(resetPage: true);
                }
              },
            ),
          ),
          Expanded(
            child: _buildSwitcherItem(
              tab: CommunityTab.heatmap,
              label: AppLocalizations.of(context).translate('safetyHeatmap'),
              icon: Icons.local_fire_department_rounded,
              accentColor: const Color(0xFFE53935),
              onTap: () {
                if (_activeTab != CommunityTab.heatmap) {
                  _skipNextAutoFit = false;
                  setState(() => _activeTab = CommunityTab.heatmap);
                  _fetchSafetyHotspots();
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _fitMapToHotspots();
                  });
                }
              },
            ),
          ),
          Expanded(
            child: _buildSwitcherItem(
              tab: CommunityTab.myReports,
              label: AppLocalizations.of(context).translate('myReports'),
              icon: Icons.person_pin_rounded,
              onTap: () {
                if (_activeTab != CommunityTab.myReports) {
                  setState(() => _activeTab = CommunityTab.myReports);
                  _fetchFeed(resetPage: true);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitcherItem({
    required CommunityTab tab,
    required String label,
    required IconData icon,
    Color? accentColor,
    required VoidCallback onTap,
  }) {
    final isSelected = _activeTab == tab;
    final activeColor = accentColor ?? _primary;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 4,
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: isSelected ? activeColor : _onSecondaryContainer,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? activeColor : _onSecondaryContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSortFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildSortChip(
            label: AppLocalizations.of(context).filterLatest,
            icon: Icons.access_time_rounded,
            isSelected: _selectedSort == 'latest',
            onTap: () {
              if (_selectedSort != 'latest') {
                setState(() => _selectedSort = 'latest');
                _fetchFeed(resetPage: true);
              }
            },
          ),
          const SizedBox(width: 8),
          _buildSortChip(
            label: _isLocating
                ? AppLocalizations.of(context).filterLocating
                : AppLocalizations.of(context).filterNearby,
            icon: Icons.near_me_outlined,
            isSelected: _selectedSort == 'nearby',
            onTap: () {
              if (_currentPosition != null) {
                if (_selectedSort != 'nearby') {
                  setState(() => _selectedSort = 'nearby');
                  _fetchFeed(resetPage: true);
                }
              } else {
                _requestNearbyLocation();
              }
            },
          ),
          const SizedBox(width: 8),
          _buildSortChip(
            label: AppLocalizations.of(context).filterMostUpvoted,
            icon: Icons.thumb_up_alt_outlined,
            isSelected: _selectedSort == 'most_upvoted',
            onTap: () {
              if (_selectedSort != 'most_upvoted') {
                setState(() => _selectedSort = 'most_upvoted');
                _fetchFeed(resetPage: true);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSortChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? _primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? _primary : _cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : _onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : _onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryFilterCarousel() {
    final l10n = AppLocalizations.of(context);
    final categories = [
      {'key': 'ALL', 'label': l10n.catAll, 'icon': Icons.apps_rounded},
      {
        'key': 'SUSPICIOUS_ACTIVITY',
        'label': l10n.catSuspiciousActivity,
        'icon': Icons.visibility_outlined,
      },
      {
        'key': 'HARASSMENT',
        'label': l10n.catHarassment,
        'icon': Icons.shield_outlined,
      },
      {
        'key': 'UNSAFE_AREA',
        'label': l10n.catUnsafeArea,
        'icon': Icons.warning_amber_rounded,
      },
      {'key': 'THEFT', 'label': l10n.catTheft, 'icon': Icons.lock_outline},
      {
        'key': 'ROAD_SAFETY',
        'label': l10n.catRoadSafety,
        'icon': Icons.traffic_outlined,
      },
      {
        'key': 'LOST_PERSON',
        'label': l10n.catLostPerson,
        'icon': Icons.person_search_outlined,
      },
      {
        'key': 'HELPFUL_INFO',
        'label': l10n.catHelpfulInfo,
        'icon': Icons.info_outline,
      },
      {'key': 'OTHER', 'label': l10n.catOther, 'icon': Icons.category_outlined},
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final isSelected = _selectedCategory == cat['key'];
          return InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              if (_selectedCategory != cat['key']) {
                setState(() => _selectedCategory = cat['key'] as String);
                _fetchFeed(resetPage: true);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? _secondaryContainer : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected ? _primary.withOpacity(0.5) : _cardBorder,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    cat['icon'] as IconData,
                    size: 15,
                    color: isSelected ? _primary : _onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    cat['label'] as String,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isSelected ? _primary : _onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Post Card ──────────────────────────────────────────────────────────────

  Widget _buildPostCard(CommunityPost post) {
    final catColor = post.category.color;

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openPostDetailsModal(post),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Meta Row
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: catColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(post.category.icon, size: 13, color: catColor),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                post.category.localizedLabel(
                                  AppLocalizations.of(context),
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: catColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    Text(
                      _formatRelativeTime(post.createdAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: _onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert,
                        size: 18,
                        color: _onSurfaceVariant,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onSelected: (val) {
                        if (val == 'report') {
                          _showReportPostDialog(post.id);
                        } else if (val == 'edit') {
                          _showEditPostSheet(post);
                        } else if (val == 'delete') {
                          _confirmDeletePost(post.id);
                        }
                      },
                      itemBuilder: (ctx) => [
                        if (post.isOwner) ...[
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: _primary,
                                ),
                                const SizedBox(width: 8),
                                Text(AppLocalizations.of(context).editReport),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: Color(0xFFBA1A1A),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  AppLocalizations.of(context).deleteReport,
                                  style: const TextStyle(
                                    color: Color(0xFFBA1A1A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          PopupMenuItem(
                            value: 'report',
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.flag_outlined,
                                  size: 18,
                                  color: Color(0xFFBA1A1A),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  AppLocalizations.of(
                                    context,
                                  ).reportInappropriateAction,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Post Title
                Text(
                  post.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),

                // Post Description
                Text(
                  post.description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: _onSurface,
                    height: 1.4,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 10),

                // Location Badge (if coarse location was attached)
                if (post.locationName != null ||
                    post.distanceKm != null ||
                    (post.latitude != null && post.longitude != null)) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 14,
                        color: _onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          post.locationName != null && post.distanceKm != null
                              ? '${post.locationName} (${post.distanceKm!.toStringAsFixed(1)} km away)'
                              : (post.locationName ??
                                    (post.distanceKm != null
                                        ? '${post.distanceKm!.toStringAsFixed(1)} km away'
                                        : 'Location coordinates attached')),
                          style: const TextStyle(
                            fontSize: 11,
                            color: _onSurfaceVariant,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (post.latitude != null && post.longitude != null) ...[
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => _viewPostOnHeatmap(post),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE53935).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(
                                  0xFFE53935,
                                ).withOpacity(0.35),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.local_fire_department_rounded,
                                  size: 12,
                                  color: Color(0xFFE53935),
                                ),
                                SizedBox(width: 3),
                                Text(
                                  'Heatmap',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFE53935),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                ],

                const Divider(height: 1, color: _cardBorder),
                const SizedBox(height: 8),

                // Footer Row: Author, Upvote, Comments
                Row(
                  children: [
                    const Icon(
                      Icons.person_pin_circle_outlined,
                      size: 14,
                      color: _onSecondaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        post.authorName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _onSecondaryContainer,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    // Upvote button
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _handleToggleUpvote(post),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              post.hasUpvoted
                                  ? Icons.thumb_up
                                  : Icons.thumb_up_alt_outlined,
                              size: 16,
                              color: post.hasUpvoted
                                  ? _primary
                                  : _onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${post.upvotesCount}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: post.hasUpvoted
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: post.hasUpvoted
                                    ? _primary
                                    : _onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Comments button
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openPostDetailsModal(post),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.mode_comment_outlined,
                              size: 16,
                              color: _onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${post.commentsCount}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: _onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Modals & Dialogs ───────────────────────────────────────────────────────

  void _openPostDetailsModal(CommunityPost post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PostDetailsSheet(
        initialPost: post,
        onViewOnHeatmap: _viewPostOnHeatmap,
        onPostUpdated: (updated) {
          setState(() {
            final idx = _posts.indexWhere((p) => p.id == updated.id);
            if (idx != -1) _posts[idx] = updated;
          });
        },
        onPostDeleted: (deletedId) {
          setState(() {
            _posts.removeWhere((p) => p.id == deletedId);
          });
          _fetchSafetyHotspots();
        },
      ),
    );
  }

  void _showCreatePostSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CreatePostSheet(
        initialPosition: _currentPosition,
        onPostCreated: (newPost) {
          setState(() {
            _posts.insert(0, newPost);
          });
          _fetchSafetyHotspots();
        },
      ),
    );
  }

  void _showEditPostSheet(CommunityPost post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _EditPostSheet(
        post: post,
        onPostUpdated: (updated) {
          setState(() {
            final idx = _posts.indexWhere((p) => p.id == updated.id);
            if (idx != -1) _posts[idx] = updated;
          });
        },
      ),
    );
  }

  void _confirmDeletePost(String postId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context).deleteSafetyReportPrompt),
        content: Text(AppLocalizations.of(context).deleteSafetyReportConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppLocalizations.of(context).cancel,
              style: const TextStyle(color: _onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFBA1A1A),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await CommunityService().deletePost(postId);
              if (!mounted) return;
              if (res['success'] == true) {
                setState(() => _posts.removeWhere((p) => p.id == postId));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppLocalizations.of(context).reportDeletedSuccess,
                    ),
                  ),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      res['message'] ??
                          AppLocalizations.of(context).failedToDeleteReport,
                    ),
                  ),
                );
              }
            },
            child: Text(
              AppLocalizations.of(context).delete,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _showReportPostDialog(String postId) {
    String selectedReason = 'INACCURATE';
    final detailsController = TextEditingController();
    final scaffold = ScaffoldMessenger.of(context);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final l10n = AppLocalizations.of(context);
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              l10n.reportInappropriateContent,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _primary,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.reportInappropriateDialogDesc,
                    style: const TextStyle(
                      fontSize: 12,
                      color: _onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  RadioListTile<String>(
                    title: Text(
                      l10n.reasonInaccurate,
                      style: const TextStyle(fontSize: 13),
                    ),
                    value: 'INACCURATE',
                    groupValue: selectedReason,
                    activeColor: _primary,
                    onChanged: (val) =>
                        setDialogState(() => selectedReason = val!),
                  ),
                  RadioListTile<String>(
                    title: Text(
                      l10n.reasonHarassment,
                      style: const TextStyle(fontSize: 13),
                    ),
                    value: 'ABUSIVE',
                    groupValue: selectedReason,
                    activeColor: _primary,
                    onChanged: (val) =>
                        setDialogState(() => selectedReason = val!),
                  ),
                  RadioListTile<String>(
                    title: Text(
                      l10n.reasonSpam,
                      style: const TextStyle(fontSize: 13),
                    ),
                    value: 'SPAM',
                    groupValue: selectedReason,
                    activeColor: _primary,
                    onChanged: (val) =>
                        setDialogState(() => selectedReason = val!),
                  ),
                  RadioListTile<String>(
                    title: Text(
                      l10n.reasonDangerous,
                      style: const TextStyle(fontSize: 13),
                    ),
                    value: 'DANGEROUS',
                    groupValue: selectedReason,
                    activeColor: _primary,
                    onChanged: (val) =>
                        setDialogState(() => selectedReason = val!),
                  ),
                  RadioListTile<String>(
                    title: Text(
                      l10n.reasonDoxxing,
                      style: const TextStyle(fontSize: 13),
                    ),
                    value: 'DOXXING',
                    groupValue: selectedReason,
                    activeColor: _primary,
                    onChanged: (val) =>
                        setDialogState(() => selectedReason = val!),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: detailsController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: l10n.additionalDetailsOptional,
                      hintStyle: const TextStyle(fontSize: 12),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  l10n.cancel,
                  style: const TextStyle(color: _onSurfaceVariant),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFBA1A1A),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final res = await CommunityService().reportPost(
                    postId,
                    reason: selectedReason,
                    details: detailsController.text.trim(),
                  );
                  scaffold.showSnackBar(
                    SnackBar(
                      content: Text(res['message'] ?? 'Report received.'),
                    ),
                  );
                },
                child: Text(
                  l10n.submitReport,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── Empty & Error States ───────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: _secondaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shield_outlined,
                size: 36,
                color: _primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _isMyPostsView
                  ? AppLocalizations.of(context).noReportsYet
                  : AppLocalizations.of(context).noAlertsInCategory,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isMyPostsView
                  ? AppLocalizations.of(context).translate('myReportsEmptyDesc')
                  : AppLocalizations.of(context).translate('feedEmptyDesc'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: _onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _showCreatePostSheet,
              style: ElevatedButton.styleFrom(backgroundColor: _primary),
              icon: const Icon(Icons.add, color: Colors.white, size: 18),
              label: Text(
                AppLocalizations.of(context).postSafetyReport,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: Color(0xFFBA1A1A),
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage ??
                  AppLocalizations.of(context).connectionErrorPullRefresh,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: _onSurface),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _fetchFeed(resetPage: true),
              style: ElevatedButton.styleFrom(backgroundColor: _primary),
              icon: const Icon(Icons.refresh, color: Colors.white, size: 18),
              label: Text(
                AppLocalizations.of(context).retry,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatRelativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Post Details & Comments Bottom Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _PostDetailsSheet extends StatefulWidget {
  final CommunityPost initialPost;
  final ValueChanged<CommunityPost>? onViewOnHeatmap;
  final ValueChanged<CommunityPost> onPostUpdated;
  final ValueChanged<String> onPostDeleted;

  const _PostDetailsSheet({
    required this.initialPost,
    this.onViewOnHeatmap,
    required this.onPostUpdated,
    required this.onPostDeleted,
  });

  @override
  State<_PostDetailsSheet> createState() => _PostDetailsSheetState();
}

class _PostDetailsSheetState extends State<_PostDetailsSheet> {
  late CommunityPost _post;
  final TextEditingController _commentController = TextEditingController();
  bool _isPostingComment = false;
  List<CommunityComment> _comments = [];
  bool _isLoadingComments = true;

  @override
  void initState() {
    super.initState();
    _post = widget.initialPost;
    _comments = List.from(widget.initialPost.comments);
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    final res = await CommunityService().getComments(_post.id);
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        _comments = res['comments'] as List<CommunityComment>? ?? [];
        _isLoadingComments = false;
      });
    } else {
      setState(() => _isLoadingComments = false);
    }
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isPostingComment = true);
    final res = await CommunityService().addComment(_post.id, text);
    if (!mounted) return;

    setState(() => _isPostingComment = false);

    if (res['success'] == true && res['comment'] != null) {
      _commentController.clear();
      final newComment = res['comment'] as CommunityComment;
      setState(() {
        _comments.add(newComment);
        _post = _post.copyWith(commentsCount: _post.commentsCount + 1);
      });
      widget.onPostUpdated(_post);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'Failed to post comment.')),
      );
    }
  }

  Future<void> _deleteComment(String commentId) async {
    final res = await CommunityService().deleteComment(_post.id, commentId);
    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        _comments.removeWhere((c) => c.id == commentId);
        _post = _post.copyWith(
          commentsCount: _post.commentsCount > 0 ? _post.commentsCount - 1 : 0,
        );
      });
      widget.onPostUpdated(_post);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['message'] ?? 'Failed to delete comment.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Scrollable Post details & comments list
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              children: [
                // Category & Time
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _post.category.color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _post.category.icon,
                              size: 14,
                              color: _post.category.color,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _post.category.localizedLabel(
                                  AppLocalizations.of(context),
                                ),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _post.category.color,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    Text(
                      _formatDateTime(_post.createdAt),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF4E4449),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Title
                Text(
                  _post.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF301427),
                  ),
                ),
                const SizedBox(height: 8),

                // Description
                Text(
                  _post.description,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: Color(0xFF1B1B1C),
                  ),
                ),
                const SizedBox(height: 14),

                // Location Banner (if coarsened location exists)
                if (_post.locationName != null || _post.latitude != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2D9E4).withOpacity(0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0x1A301427)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on,
                          size: 18,
                          color: Color(0xFF301427),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _post.locationName ??
                                'Coordinates: ${_post.latitude?.toStringAsFixed(4)}, ${_post.longitude?.toStringAsFixed(4)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF301427),
                            ),
                          ),
                        ),
                        if (_post.latitude != null &&
                            _post.longitude != null &&
                            widget.onViewOnHeatmap != null) ...[
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE53935),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(context);
                              widget.onViewOnHeatmap!(_post);
                            },
                            icon: const Icon(
                              Icons.local_fire_department_rounded,
                              size: 14,
                            ),
                            label: const Text(
                              'View on Map',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Author & Upvotes info
                Row(
                  children: [
                    const Icon(
                      Icons.person_pin_circle_outlined,
                      size: 16,
                      color: Color(0xFF705D67),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        AppLocalizations.of(
                          context,
                        ).reportedByAuthor(_post.authorName),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF705D67),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    const Icon(
                      Icons.thumb_up_alt_outlined,
                      size: 14,
                      color: Color(0xFF4E4449),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppLocalizations.of(
                        context,
                      ).upvotesCountSuffix(_post.upvotesCount),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF4E4449),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 32),

                // Comments Header
                Row(
                  children: [
                    Text(
                      AppLocalizations.of(context).communityDiscussionHeading,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF301427),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '(${_comments.length})',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF4E4449),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Comments List
                if (_isLoadingComments)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(
                        color: Color(0xFF301427),
                      ),
                    ),
                  )
                else if (_comments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        AppLocalizations.of(context).noCommentsYetDesc,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF4E4449),
                        ),
                      ),
                    ),
                  )
                else
                  ..._comments.map((comment) => _buildCommentItem(comment)),
              ],
            ),
          ),

          // Comment Input Bar
          Container(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 10,
              bottom: MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0x1A301427))),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    maxLines: null,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(
                        context,
                      ).addCommentFieldHint,
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF4E4449),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF6F3F4),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFF301427),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _isPostingComment ? null : _submitComment,
                  icon: _isPostingComment
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentItem(CommunityComment comment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F7F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  comment.authorName,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF301427),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatTimeAgo(comment.createdAt),
                style: const TextStyle(fontSize: 10, color: Color(0xFF4E4449)),
              ),
              if (comment.isOwner) ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () => _deleteComment(comment.id),
                  child: const Icon(
                    Icons.close,
                    size: 14,
                    color: Color(0xFFBA1A1A),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            comment.content,
            style: const TextStyle(fontSize: 13, color: Color(0xFF1B1B1C)),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} at ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _formatTimeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Create Safety Report Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _CreatePostSheet extends StatefulWidget {
  final ValueChanged<CommunityPost> onPostCreated;
  final Position? initialPosition;

  const _CreatePostSheet({required this.onPostCreated, this.initialPosition});

  @override
  State<_CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<_CreatePostSheet> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();

  CommunityCategory _selectedCategory = CommunityCategory.suspiciousActivity;
  bool _attachLocation = false;
  Position? _acquiredPosition;
  LatLng? _pinpointLocation;
  bool _isExactPinpoint = false;
  double? _pinpointDistanceMeters;
  bool _isLocating = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPosition != null) {
      _acquiredPosition = widget.initialPosition;
      _pinpointLocation = LatLng(
        widget.initialPosition!.latitude,
        widget.initialPosition!.longitude,
      );
      _attachLocation = true;
      _isExactPinpoint = true;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentGpsLocation() async {
    setState(() => _isLocating = true);
    final res = await NearbyService().getCurrentLocation(forceFresh: true);
    if (!mounted) return;
    setState(() => _isLocating = false);

    if (res.isSuccess && res.position != null) {
      final pos = res.position!;
      setState(() {
        _acquiredPosition = pos;
        _pinpointLocation = LatLng(pos.latitude, pos.longitude);
        _isExactPinpoint = true;
        _pinpointDistanceMeters = 0.0;
        _attachLocation = true;
      });

      // Reverse geocode locality name
      try {
        final rev = await NearbyService().reverseGeocode(
          lat: pos.latitude,
          lng: pos.longitude,
        );
        if (mounted &&
            rev['success'] == true &&
            rev['formattedLocation'] != null) {
          _locationController.text = rev['formattedLocation'].toString();
        }
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Current GPS location detected. You can adjust the pin on the map if needed.',
            ),
            duration: Duration(seconds: 3),
            backgroundColor: Color(0xFF2E7D32),
          ),
        );
      }
    } else {
      LocationHelper.showLocationErrorGuidance(
        context,
        type: res.type,
        onRetry: _useCurrentGpsLocation,
      );
    }
  }

  Future<void> _openLocationPicker() async {
    Position? gps = _acquiredPosition ?? widget.initialPosition;
    if (gps == null) {
      final res = await NearbyService().getCurrentLocation(forceFresh: false);
      if (res.isSuccess && res.position != null) {
        gps = res.position;
        if (mounted) {
          _acquiredPosition = gps;
        }
      }
    }

    if (!mounted) return;

    final LatLng? initialPoint =
        _pinpointLocation ??
        (gps != null ? LatLng(gps.latitude, gps.longitude) : null);

    final result = await Navigator.of(context).push<LocationPickerResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => LocationPickerDialog(
          initialLocation: initialPoint,
          userGpsPosition: gps,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _pinpointLocation = result.point;
        _isExactPinpoint = true;
        _pinpointDistanceMeters = result.distanceMeters;
        _attachLocation = true;
        if (result.address != null && result.address!.isNotEmpty) {
          _locationController.text = result.address!;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.isWithin5Km
                ? 'Exact location pinpointed (within 5 km radius)'
                : 'Exact incident location pinpointed on map',
          ),
          duration: const Duration(seconds: 2),
          backgroundColor: const Color(0xFF301427),
        ),
      );
    }
  }

  void _clearAttachedLocation() {
    setState(() {
      _attachLocation = false;
      _pinpointLocation = null;
      _isExactPinpoint = false;
      _pinpointDistanceMeters = null;
    });
  }

  Future<void> _submitPost() async {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    if (title.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).enterTitleAtLeast3Chars),
        ),
      );
      return;
    }

    if (description.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).describeConcernAtLeast10Chars,
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final double? finalLat = _attachLocation
        ? (_isExactPinpoint
              ? _pinpointLocation?.latitude
              : _acquiredPosition?.latitude)
        : null;
    final double? finalLng = _attachLocation
        ? (_isExactPinpoint
              ? _pinpointLocation?.longitude
              : _acquiredPosition?.longitude)
        : null;

    final res = await CommunityService().createPost(
      title: title,
      description: description,
      category: _selectedCategory.apiKey,
      locationName: _locationController.text.trim().isNotEmpty
          ? _locationController.text.trim()
          : null,
      latitude: finalLat,
      longitude: finalLng,
      exactLocation: _attachLocation,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true && res['post'] != null) {
      Navigator.pop(context);
      widget.onPostCreated(res['post'] as CommunityPost);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).safetyAlertPublishedSuccess,
          ),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).localizeBackendMessage(
              res['message'],
              fallback: AppLocalizations.of(context).failedToSubmitReport,
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.campaign, color: Color(0xFF301427), size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).postSafetyAlertTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF301427),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  AppLocalizations.of(context).incidentCategory,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF301427),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CommunityCategory.values.map((cat) {
                    final isSel = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            cat.icon,
                            size: 14,
                            color: isSel ? Colors.white : cat.color,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            cat.localizedLabel(AppLocalizations.of(context)),
                          ),
                        ],
                      ),
                      selected: isSel,
                      selectedColor: const Color(0xFF301427),
                      backgroundColor: const Color(0xFFF6F3F4),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: isSel ? Colors.white : const Color(0xFF1B1B1C),
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      ),
                      onSelected: (selected) {
                        if (selected) setState(() => _selectedCategory = cat);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                Text(
                  AppLocalizations.of(context).title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF301427),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleController,
                  maxLength: 200,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(context).titlePlaceholder,
                    filled: true,
                    fillColor: const Color(0xFFF6F3F4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                Text(
                  AppLocalizations.of(context).description,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF301427),
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _descriptionController,
                  maxLines: 4,
                  maxLength: 3000,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(
                      context,
                    ).descriptionPlaceholder,
                    filled: true,
                    fillColor: const Color(0xFFF6F3F4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // ── Location Details & Options ─────────────────────────────
                Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      size: 16,
                      color: Color(0xFF301427),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        AppLocalizations.of(context).locationDetailsOptional,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF301427),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Use your current GPS position or pinpoint/adjust the exact location on the map.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF4E4449)),
                ),
                const SizedBox(height: 10),

                // 2 Action Buttons: [ Use My Current Location ] & [ Pinpoint / Adjust on Map ]
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isLocating ? null : _useCurrentGpsLocation,
                        icon: _isLocating
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF301427),
                                ),
                              )
                            : Icon(
                                Icons.my_location_rounded,
                                size: 16,
                                color:
                                    (_attachLocation &&
                                        _pinpointLocation != null &&
                                        _pinpointDistanceMeters != null &&
                                        _pinpointDistanceMeters! < 10)
                                    ? Colors.white
                                    : const Color(0xFF301427),
                              ),
                        label: Text(
                          _isLocating
                              ? 'Locating...'
                              : 'Use My Current Location',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color:
                                (_attachLocation &&
                                    _pinpointLocation != null &&
                                    _pinpointDistanceMeters != null &&
                                    _pinpointDistanceMeters! < 10)
                                ? Colors.white
                                : const Color(0xFF301427),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor:
                              (_attachLocation &&
                                  _pinpointLocation != null &&
                                  _pinpointDistanceMeters != null &&
                                  _pinpointDistanceMeters! < 10)
                              ? const Color(0xFF301427)
                              : const Color(0xFFF6F3F4),
                          side: BorderSide(
                            color:
                                (_attachLocation &&
                                    _pinpointLocation != null &&
                                    _pinpointDistanceMeters != null &&
                                    _pinpointDistanceMeters! < 10)
                                ? const Color(0xFF301427)
                                : Colors.grey.shade300,
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openLocationPicker,
                        icon: Icon(
                          Icons.map_rounded,
                          size: 16,
                          color:
                              (_isExactPinpoint &&
                                  _attachLocation &&
                                  _pinpointLocation != null)
                              ? Colors.white
                              : const Color(0xFF301427),
                        ),
                        label: Text(
                          _pinpointLocation != null
                              ? 'Adjust Pin on Map'
                              : 'Pinpoint on Map',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color:
                                (_isExactPinpoint &&
                                    _attachLocation &&
                                    _pinpointLocation != null)
                                ? Colors.white
                                : const Color(0xFF301427),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor:
                              (_isExactPinpoint &&
                                  _attachLocation &&
                                  _pinpointLocation != null)
                              ? const Color(0xFF301427)
                              : const Color(0xFFF6F3F4),
                          side: BorderSide(
                            color:
                                (_isExactPinpoint &&
                                    _attachLocation &&
                                    _pinpointLocation != null)
                                ? const Color(0xFF301427)
                                : Colors.grey.shade300,
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Attached Location Card (shows GPS or Pinpointed coordinates)
                if (_attachLocation &&
                    ((!_isExactPinpoint && _acquiredPosition != null) ||
                        (_isExactPinpoint && _pinpointLocation != null))) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _isExactPinpoint
                          ? const Color(0xFFFDF7F9)
                          : const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _isExactPinpoint
                            ? const Color(0xFFF2D9E4)
                            : const Color(0xFFA5D6A7),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _isExactPinpoint
                                ? const Color(0xFF301427)
                                : const Color(0xFF2E7D32),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isExactPinpoint
                                ? Icons.place_rounded
                                : Icons.gps_fixed_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _isExactPinpoint
                                          ? 'Exact Location Pinpointed'
                                          : 'Current GPS Location',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: _isExactPinpoint
                                            ? const Color(0xFF301427)
                                            : const Color(0xFF2E7D32),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          (_pinpointDistanceMeters == null ||
                                              _pinpointDistanceMeters! <= 5000)
                                          ? const Color(0xFFE8F5E9)
                                          : const Color(0xFFF3E5F5),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      _isExactPinpoint
                                          ? (_pinpointDistanceMeters != null
                                                ? (_pinpointDistanceMeters! <=
                                                          5000
                                                      ? 'Within 5 km (${(_pinpointDistanceMeters! / 1000).toStringAsFixed(1)} km)'
                                                      : 'Exact Pin (${(_pinpointDistanceMeters! / 1000).toStringAsFixed(1)} km)')
                                                : 'Exact Pinpoint')
                                          : 'Within 5 km (GPS fix)',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            (_pinpointDistanceMeters == null ||
                                                _pinpointDistanceMeters! <=
                                                    5000)
                                            ? const Color(0xFF2E7D32)
                                            : const Color(0xFF6A1B9A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _isExactPinpoint
                                    ? 'Lat: ${_pinpointLocation!.latitude.toStringAsFixed(6)}, Lng: ${_pinpointLocation!.longitude.toStringAsFixed(6)}'
                                    : 'Lat: ${_acquiredPosition!.latitude.toStringAsFixed(4)}, Lng: ${_acquiredPosition!.longitude.toStringAsFixed(4)} (coarsened ~110m)',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF4E4449),
                                  fontFamily: 'monospace',
                                ),
                              ),
                              if (_isExactPinpoint) ...[
                                const SizedBox(height: 4),
                                GestureDetector(
                                  onTap: _openLocationPicker,
                                  child: const Text(
                                    'Tap here to adjust pin on map',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF301427),
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            size: 18,
                            color: Colors.grey,
                          ),
                          tooltip: 'Detach Location',
                          onPressed: _clearAttachedLocation,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

                // Landmark or Location Name TextField
                TextField(
                  controller: _locationController,
                  maxLength: 255,
                  decoration: InputDecoration(
                    hintText: AppLocalizations.of(
                      context,
                    ).locationDetailsPlaceholder,
                    prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: Color(0xFF705D67),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF6F3F4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (_isLocating) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      color: Color(0xFF301427),
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                // Submit Button
                ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitPost,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF301427),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          AppLocalizations.of(context).publishReportBtn,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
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

// ─────────────────────────────────────────────────────────────────────────────
// Edit Safety Report Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _EditPostSheet extends StatefulWidget {
  final CommunityPost post;
  final ValueChanged<CommunityPost> onPostUpdated;

  const _EditPostSheet({required this.post, required this.onPostUpdated});

  @override
  State<_EditPostSheet> createState() => _EditPostSheetState();
}

class _EditPostSheetState extends State<_EditPostSheet> {
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _locationController;
  late CommunityCategory _selectedCategory;
  LatLng? _pinpointLocation;
  bool _hasLocationChanged = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.post.title);
    _descriptionController = TextEditingController(
      text: widget.post.description,
    );
    _locationController = TextEditingController(
      text: widget.post.locationName ?? '',
    );
    _selectedCategory = widget.post.category;
    if (widget.post.latitude != null && widget.post.longitude != null) {
      _pinpointLocation = LatLng(widget.post.latitude!, widget.post.longitude!);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _openLocationPicker() async {
    final result = await Navigator.of(context).push<LocationPickerResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) =>
            LocationPickerDialog(initialLocation: _pinpointLocation),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _pinpointLocation = result.point;
        _hasLocationChanged = true;
        if (result.address != null && result.address!.isNotEmpty) {
          _locationController.text = result.address!;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'New location selected. Tap "Save Changes" to confirm updates.',
          ),
          duration: Duration(seconds: 2),
          backgroundColor: Color(0xFF301427),
        ),
      );
    }
  }

  Future<void> _updatePost() async {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    if (title.length < 3 || description.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).titleAndDescRequired),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final res = await CommunityService().updatePost(
      id: widget.post.id,
      title: title,
      description: description,
      category: _selectedCategory.apiKey,
      locationName: _hasLocationChanged
          ? (_locationController.text.trim().isNotEmpty
                ? _locationController.text.trim()
                : null)
          : null,
      latitude: _hasLocationChanged ? _pinpointLocation?.latitude : null,
      longitude: _hasLocationChanged ? _pinpointLocation?.longitude : null,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true && res['post'] != null) {
      Navigator.pop(context);
      widget.onPostUpdated(res['post'] as CommunityPost);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).reportUpdatedSuccess),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context).localizeBackendMessage(
              res['message'],
              fallback: AppLocalizations.of(context).failedToUpdateReport,
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    AppLocalizations.of(context).editReport,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF301427),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  AppLocalizations.of(context).category,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: CommunityCategory.values.map((cat) {
                    final isSel = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(
                        cat.localizedLabel(AppLocalizations.of(context)),
                      ),
                      selected: isSel,
                      selectedColor: const Color(0xFF301427),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: isSel ? Colors.white : Colors.black87,
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedCategory = cat);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(context).title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFFF6F3F4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppLocalizations.of(context).description,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _descriptionController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: const Color(0xFFF6F3F4),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Location Adjustment with Confirmation
                const Text(
                  'Incident Location',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6F3F4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _hasLocationChanged
                          ? const Color(0xFF301427)
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        color: _pinpointLocation != null
                            ? const Color(0xFFBA1A1A)
                            : Colors.grey,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _locationController.text.isNotEmpty
                                  ? _locationController.text
                                  : (_pinpointLocation != null
                                        ? 'Pinpoint: ${_pinpointLocation!.latitude.toStringAsFixed(5)}, ${_pinpointLocation!.longitude.toStringAsFixed(5)}'
                                        : 'No location attached'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (_pinpointLocation != null)
                              Text(
                                '${_pinpointLocation!.latitude.toStringAsFixed(6)}, ${_pinpointLocation!.longitude.toStringAsFixed(6)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _openLocationPicker,
                        icon: const Icon(
                          Icons.edit_location_alt_rounded,
                          size: 16,
                        ),
                        label: Text(
                          _pinpointLocation != null ? 'Adjust' : 'Set Pin',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF301427),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _isSubmitting ? null : _updatePost,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF301427),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          AppLocalizations.of(context).saveChanges,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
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

// ─────────────────────────────────────────────────────────────────────────────
// Thermal Heatmap Layer (Multi-Pass Spatial KDE Density Radiations)
// ─────────────────────────────────────────────────────────────────────────────
class ThermalHeatmapLayer extends StatelessWidget {
  final List<SafetyHotspotModel> hotspots;

  const ThermalHeatmapLayer({super.key, required this.hotspots});

  @override
  Widget build(BuildContext context) {
    if (hotspots.isEmpty) return const SizedBox.shrink();
    final camera = MapCamera.of(context);

    return MobileLayerTransformer(
      child: CustomPaint(
        painter: _ThermalHeatmapPainter(hotspots: hotspots, camera: camera),
        size: camera.size,
      ),
    );
  }
}

class _ThermalHeatmapPainter extends CustomPainter {
  final List<SafetyHotspotModel> hotspots;
  final MapCamera camera;
  static const Distance _distance = Distance();

  _ThermalHeatmapPainter({required this.hotspots, required this.camera});

  @override
  void paint(Canvas canvas, Size size) {
    if (hotspots.isEmpty || size.isEmpty) return;

    final viewport = Offset.zero & size;
    canvas.save();
    canvas.clipRect(viewport);

    // 1. Project each report to screen space with real Haversine radius R = 250m
    final List<
      ({Offset center, double radius, HotspotRiskLevel level, double score})
    >
    visibleNodes = [];

    for (final h in hotspots) {
      final point = LatLng(h.latitude, h.longitude);
      final center = camera.getOffsetFromOrigin(point);

      // Convert real Haversine radius R = 250m to screen pixels at current camera zoom
      final offsetPoint = _distance.offset(
        point,
        _CommunityScreenState.heatmapRadiusMeters,
        90.0,
      );
      final edge = camera.getOffsetFromOrigin(offsetPoint);
      final double geoPixels = (edge - center).distance;

      // Zoom-adaptive clamping ensures smooth pan/zoom without degenerate 0px or infinite bounds
      final double minPx = (camera.zoom * 2.2).clamp(16.0, 48.0);
      final double maxPx = (camera.zoom * 14.0).clamp(40.0, 320.0);
      final double radiusPixels = geoPixels.clamp(minPx, maxPx);

      if (viewport.overlaps(
        Rect.fromCircle(center: center, radius: radiusPixels),
      )) {
        visibleNodes.add((
          center: center,
          radius: radiusPixels,
          level: h.riskLevel,
          score: h.riskScore,
        ));
      }
    }

    // 2. Multi-pass rendering strictly adhering to the 4-tier risk scale:
    //    Score below 2: Green (Low)
    //    2 to below 4: Yellow (Moderate)
    //    4 to below 7: Orange (Elevated)
    //    7 or more: Red (High)

    // Pass 1: Low Density - Soft Green Field (all visible reports)
    for (final n in visibleNodes) {
      _drawGreenField(canvas, n.center, n.radius, 0.40);
    }

    // Pass 2: Moderate - Warm Yellow Field (score >= 2.0)
    for (final n in visibleNodes) {
      if (n.level == HotspotRiskLevel.yellow ||
          n.level == HotspotRiskLevel.orange ||
          n.level == HotspotRiskLevel.red) {
        final factor = (n.score / 4.0).clamp(0.40, 1.0);
        _drawYellowField(canvas, n.center, n.radius * 0.75, factor);
      }
    }

    // Pass 3: Elevated - Vivid Orange Field (score >= 4.0)
    for (final n in visibleNodes) {
      if (n.level == HotspotRiskLevel.orange ||
          n.level == HotspotRiskLevel.red) {
        final factor = (n.score / 7.0).clamp(0.50, 1.0);
        _drawOrangeField(canvas, n.center, n.radius * 0.50, factor);
      }
    }

    // Pass 4: High - Crimson Core Epicenter (score >= 7.0)
    for (final n in visibleNodes) {
      if (n.level == HotspotRiskLevel.red) {
        final factor = (n.score / 10.0).clamp(0.60, 1.0);
        _drawCrimsonCore(canvas, n.center, n.radius * 0.30, factor);
      }
    }

    canvas.restore();
  }

  void _drawGreenField(
    Canvas canvas,
    Offset center,
    double radius,
    double intensity,
  ) {
    final alpha = (0.32 + intensity * 0.25).clamp(0.20, 0.55);
    _drawRadialBand(
      canvas,
      center,
      radius,
      [
        const Color(0xFF00E676).withValues(alpha: alpha),
        const Color(0xFF00E676).withValues(alpha: alpha * 0.50),
        const Color(0xFF00C853).withValues(alpha: alpha * 0.15),
        Colors.transparent,
      ],
      const [0.0, 0.45, 0.75, 1.0],
    );
  }

  void _drawYellowField(
    Canvas canvas,
    Offset center,
    double radius,
    double factor,
  ) {
    _drawRadialBand(
      canvas,
      center,
      radius,
      [
        const Color(0xFFFFD600).withValues(alpha: 0.60 * factor),
        const Color(0xFFFFEA00).withValues(alpha: 0.35 * factor),
        Colors.transparent,
      ],
      const [0.0, 0.55, 1.0],
    );
  }

  void _drawOrangeField(
    Canvas canvas,
    Offset center,
    double radius,
    double factor,
  ) {
    _drawRadialBand(
      canvas,
      center,
      radius,
      [
        const Color(0xFFFF9100).withValues(alpha: 0.72 * factor),
        const Color(0xFFFF6D00).withValues(alpha: 0.40 * factor),
        Colors.transparent,
      ],
      const [0.0, 0.55, 1.0],
    );
  }

  void _drawCrimsonCore(
    Canvas canvas,
    Offset center,
    double radius,
    double factor,
  ) {
    _drawRadialBand(
      canvas,
      center,
      radius,
      [
        const Color(0xFFE53935).withValues(alpha: 0.88 * factor),
        const Color(0xFFFF1744).withValues(alpha: 0.50 * factor),
        Colors.transparent,
      ],
      const [0.0, 0.52, 1.0],
    );
  }

  void _drawRadialBand(
    Canvas canvas,
    Offset center,
    double radius,
    List<Color> colors,
    List<double> stops,
  ) {
    if (radius <= 1.0) return;
    final paint = Paint()
      ..shader = ui.Gradient.radial(center, radius, colors, stops);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _ThermalHeatmapPainter oldDelegate) =>
      oldDelegate.hotspots != hotspots || oldDelegate.camera != camera;
}
