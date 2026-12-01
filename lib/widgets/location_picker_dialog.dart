import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../services/nearby_service.dart';

/// Result returned from [LocationPickerDialog]
class LocationPickerResult {
  final LatLng point;
  final String? address;
  final double? distanceMeters;
  final bool isWithin5Km;
  final bool isExact;

  const LocationPickerResult({
    required this.point,
    this.address,
    this.distanceMeters,
    required this.isWithin5Km,
    this.isExact = true,
  });
}

/// Fullscreen interactive map picker that allows a user to:
/// 1. See their current GPS location and a 5 km proximity radius ring.
/// 2. Tap anywhere or pan and center to pinpoint the exact incident coordinates.
/// 3. View live reverse geocoded address and distance from current GPS.
class LocationPickerDialog extends StatefulWidget {
  final LatLng? initialLocation;
  final Position? userGpsPosition;

  const LocationPickerDialog({
    super.key,
    this.initialLocation,
    this.userGpsPosition,
  });

  @override
  State<LocationPickerDialog> createState() => _LocationPickerDialogState();
}

class _LocationPickerDialogState extends State<LocationPickerDialog> {
  static const Color _primary = Color(0xFF301427);
  static const Color _accentRed = Color(0xFFBA1A1A);
  static const Color _onSurface = Color(0xFF1B1B1C);
  static const Color _onSurfaceVariant = Color(0xFF4E4449);
  static const Color _surface = Color(0xFFFCF8F9);

  final MapController _mapController = MapController();
  Position? _userGpsPosition;
  LatLng? _selectedPoint;
  String? _resolvedAddress;
  bool _isGeocoding = false;
  bool _isDetectingLocation = false;
  // ignore: unused_field
  bool _hasUserPlacedPin = false;
  Timer? _geocodeDebounce;

  double? get _distanceFromGps {
    if (_userGpsPosition == null || _selectedPoint == null) return null;
    return Geolocator.distanceBetween(
      _userGpsPosition!.latitude,
      _userGpsPosition!.longitude,
      _selectedPoint!.latitude,
      _selectedPoint!.longitude,
    );
  }

  bool get _isWithin5Km {
    final dist = _distanceFromGps;
    if (dist == null) return true;
    return dist <= 5000.0;
  }

  @override
  void initState() {
    super.initState();
    _userGpsPosition = widget.userGpsPosition;

    if (widget.initialLocation != null) {
      _selectedPoint = widget.initialLocation!;
      _hasUserPlacedPin = true;
      _reverseGeocodePoint(_selectedPoint!);
    } else {
      _hasUserPlacedPin = false;
      // Proactively detect user's actual GPS location for map centering only.
      // The user must explicitly tap the map or click "Use My Current Location" to select.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _detectCurrentGpsLocation(autoPlacePin: false);
      });
    }
  }

  @override
  void dispose() {
    _geocodeDebounce?.cancel();
    super.dispose();
  }

  Future<void> _detectCurrentGpsLocation({bool autoPlacePin = true}) async {
    if (_isDetectingLocation) return;
    setState(() => _isDetectingLocation = true);

    final res = await NearbyService().getCurrentLocation(forceFresh: true);
    if (!mounted) return;
    setState(() => _isDetectingLocation = false);

    if (res.type != LocationResultType.success || res.position == null) {
      LocationHelper.showLocationErrorGuidance(
        context,
        type: res.type,
        customMessage: res.errorMessage,
        onRetry: () => _detectCurrentGpsLocation(autoPlacePin: autoPlacePin),
      );
      return;
    }

    final pos = res.position!;
    final userPoint = LatLng(pos.latitude, pos.longitude);

    setState(() {
      _userGpsPosition = pos;
      if (autoPlacePin) {
        _selectedPoint = userPoint;
        _hasUserPlacedPin = true;
      }
    });

    try {
      _mapController.move(userPoint, 16.0);
    } catch (_) {}

    if (autoPlacePin) {
      _reverseGeocodePoint(userPoint);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Current GPS location detected. You can drag or tap to adjust the pin.',
          ),
          duration: Duration(seconds: 2),
          backgroundColor: Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _onMapTapped(LatLng point) {
    setState(() {
      _selectedPoint = point;
      _hasUserPlacedPin = true;
    });
    _debounceGeocode(point);
  }

  void _debounceGeocode(LatLng point) {
    _geocodeDebounce?.cancel();
    _geocodeDebounce = Timer(const Duration(milliseconds: 350), () {
      _reverseGeocodePoint(point);
    });
  }

  Future<void> _reverseGeocodePoint(LatLng point) async {
    if (!mounted) return;
    setState(() => _isGeocoding = true);
    try {
      final res = await NearbyService().reverseGeocode(
        lat: point.latitude,
        lng: point.longitude,
      );
      if (mounted &&
          res['success'] == true &&
          res['formattedLocation'] != null) {
        setState(() {
          _resolvedAddress = res['formattedLocation'].toString();
          _isGeocoding = false;
        });
      } else {
        if (mounted) setState(() => _isGeocoding = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  void _centerOnUserGps() {
    if (_userGpsPosition != null) {
      final userPoint = LatLng(
        _userGpsPosition!.latitude,
        _userGpsPosition!.longitude,
      );
      try {
        _mapController.move(userPoint, 16.0);
      } catch (_) {}
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Centered on your current GPS location.'),
          duration: Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      _detectCurrentGpsLocation(autoPlacePin: false);
    }
  }

  void _pinAtMapCenter() {
    final center = _mapController.camera.center;
    _onMapTapped(center);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Pin placed at camera center. You can tap anywhere to adjust.',
        ),
        duration: Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _confirmSelection() {
    if (_selectedPoint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please select an incident location by tapping the map or using your current location.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xFFC62828),
        ),
      );
      return;
    }
    final dist = _distanceFromGps;
    Navigator.of(context).pop(
      LocationPickerResult(
        point: _selectedPoint!,
        address: _resolvedAddress,
        distanceMeters: dist,
        isWithin5Km: dist == null || dist <= 5000.0,
        isExact: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final LatLng? gpsPoint = _userGpsPosition != null
        ? LatLng(_userGpsPosition!.latitude, _userGpsPosition!.longitude)
        : null;

    final dist = _distanceFromGps;
    final isWithin5Km = _isWithin5Km;
    final defaultMapCenter =
        _selectedPoint ?? (gpsPoint ?? const LatLng(22.546, 72.923));

    return Scaffold(
      backgroundColor: _surface,
      appBar: AppBar(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pinpoint Incident Location',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              'Tap map to place exact coordinates',
              style: TextStyle(fontSize: 11, color: Color(0xFFF2D9E4)),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _confirmSelection,
            icon: const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 18,
            ),
            label: const Text(
              'Confirm',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // ── FlutterMap ──────────────────────────────────────────────────────────
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: defaultMapCenter,
              initialZoom: _selectedPoint != null
                  ? 15.5
                  : (gpsPoint != null ? 15.5 : 12.0),
              minZoom: 4.0,
              maxZoom: 18.0,
              onTap: (tapPos, point) => _onMapTapped(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.nirbhay.app',
                maxZoom: 19,
              ),

              // 5 km boundary circle around GPS position (if GPS available)
              if (gpsPoint != null)
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: gpsPoint,
                      radius: 5000,
                      useRadiusInMeter: true,
                      color: _primary.withValues(alpha: 0.08),
                      borderColor: _primary.withValues(alpha: 0.45),
                      borderStrokeWidth: 1.8,
                    ),
                  ],
                ),

              // Markers Layer: User GPS + Pinpoint marker
              MarkerLayer(
                markers: [
                  // User GPS Marker (pulsing blue dot)
                  if (gpsPoint != null)
                    Marker(
                      point: gpsPoint,
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      child: Tooltip(
                        message: 'Your Current GPS Location',
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF1976D2,
                                ).withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                            ),
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1976D2),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFF1976D2,
                                    ).withValues(alpha: 0.5),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.my_location,
                                  color: Colors.white,
                                  size: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Pinpoint Marker (Incident Location)
                  if (_selectedPoint != null)
                    Marker(
                      point: _selectedPoint!,
                      width: 48,
                      height: 58,
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: _accentRed,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.place_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          Container(width: 3.5, height: 7, color: _accentRed),
                          Container(
                            width: 10,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),

          // ── Top Hint Pill ───────────────────────────────────────────────────────
          Positioned(
            top: 12,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.touch_app_rounded,
                    color: _primary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _selectedPoint != null
                          ? 'Tap anywhere on map or center to adjust pin'
                          : 'Tap map or press "Use My Current Location"',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _onSurface,
                      ),
                    ),
                  ),
                  if (gpsPoint != null) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2D9E4),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        '5 km ring shown',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: _primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // ── Map Floating Control Buttons ────────────────────────────────────────
          Positioned(
            right: 14,
            top: 66,
            child: Column(
              children: [
                _buildMapCircleButton(
                  icon: Icons.my_location_rounded,
                  tooltip: _userGpsPosition != null
                      ? 'Recenter to My GPS'
                      : 'Detect My Current Location',
                  color: _userGpsPosition != null
                      ? const Color(0xFF1976D2)
                      : _onSurfaceVariant,
                  onTap: _centerOnUserGps,
                ),
                const SizedBox(height: 8),
                _buildMapCircleButton(
                  icon: Icons.filter_center_focus_rounded,
                  tooltip: 'Drop Pin at Camera Center',
                  color: _primary,
                  onTap: _pinAtMapCenter,
                ),
                const SizedBox(height: 8),
                _buildMapCircleButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoom In',
                  color: _onSurfaceVariant,
                  onTap: () {
                    final nextZoom = (_mapController.camera.zoom + 1.0).clamp(
                      4.0,
                      18.0,
                    );
                    _mapController.move(_mapController.camera.center, nextZoom);
                  },
                ),
                const SizedBox(height: 8),
                _buildMapCircleButton(
                  icon: Icons.remove_rounded,
                  tooltip: 'Zoom Out',
                  color: _onSurfaceVariant,
                  onTap: () {
                    final nextZoom = (_mapController.camera.zoom - 1.0).clamp(
                      4.0,
                      18.0,
                    );
                    _mapController.move(_mapController.camera.center, nextZoom);
                  },
                ),
              ],
            ),
          ),

          // ── Prominent "Use My Current Location" Floating Button ──────────────────
          Positioned(
            left: 20,
            right: 20,
            bottom: 215,
            child: Center(
              child: ElevatedButton.icon(
                onPressed: _isDetectingLocation
                    ? null
                    : () => _detectCurrentGpsLocation(autoPlacePin: true),
                icon: _isDetectingLocation
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.my_location_rounded, size: 18),
                label: Text(
                  _isDetectingLocation
                      ? 'Detecting Location...'
                      : 'Use My Current Location',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  elevation: 5,
                  shadowColor: Colors.black38,
                ),
              ),
            ),
          ),

          // ── Bottom Sheet with Address, Proximity & Confirm Button ───────────────
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: _selectedPoint == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.info_outline_rounded,
                              color: _primary,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'No location selected yet',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: _primary,
                                ),
                              ),
                            ),
                            if (_isDetectingLocation)
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _primary,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tap anywhere on the map or tap "Use My Current Location" above to pinpoint the exact incident position.',
                          style: TextStyle(
                            fontSize: 12,
                            color: _onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _isDetectingLocation
                                ? null
                                : () => _detectCurrentGpsLocation(
                                    autoPlacePin: true,
                                  ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _primary,
                              side: const BorderSide(color: _primary),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Detect My GPS Location',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Distance & Proximity Badge Row
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isWithin5Km
                                    ? const Color(0xFFE8F5E9)
                                    : const Color(0xFFF3E5F5),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isWithin5Km
                                      ? const Color(0xFFA5D6A7)
                                      : const Color(0xFFCE93D8),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isWithin5Km
                                        ? Icons.check_circle_rounded
                                        : Icons.location_pin,
                                    size: 13,
                                    color: isWithin5Km
                                        ? const Color(0xFF2E7D32)
                                        : const Color(0xFF6A1B9A),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    dist != null
                                        ? (dist < 15
                                              ? 'At your current GPS position'
                                              : (isWithin5Km
                                                    ? 'Within 5 km (${(dist / 1000).toStringAsFixed(2)} km from GPS)'
                                                    : 'Pinpointed (${(dist / 1000).toStringAsFixed(1)} km from GPS)'))
                                        : 'Exact Pinpoint Coordinates',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isWithin5Km
                                          ? const Color(0xFF2E7D32)
                                          : const Color(0xFF6A1B9A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${_selectedPoint!.latitude.toStringAsFixed(6)}, ${_selectedPoint!.longitude.toStringAsFixed(6)}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _onSurfaceVariant,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Resolved Address
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.place_rounded,
                              color: _accentRed,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _isGeocoding
                                  ? const Row(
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
                                          'Resolving address...',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: _onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      _resolvedAddress ??
                                          'Selected coordinates on map',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: _onSurface,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Confirm Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _confirmSelection,
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text(
                              'Confirm Exact Location',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapCircleButton({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    );
  }
}
