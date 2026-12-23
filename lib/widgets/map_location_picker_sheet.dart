import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/theme.dart';

/// Result returned when a customer confirms their delivery pin on the map
/// or uses live GPS current location.
@immutable
class PickedMapLocation {
  const PickedMapLocation({
    required this.latitude,
    required this.longitude,
    required this.addressLabel,
    required this.area,
    required this.town,
    required this.county,
    required this.distanceKm,
    this.buildingDetails = '',
  });

  final double latitude;
  final double longitude;
  final String addressLabel;
  final String area;
  final String town;
  final String county;
  final double distanceKm;
  final String buildingDetails;
}

class _SearchResult {
  const _SearchResult({
    required this.title,
    required this.subtitle,
    required this.displayName,
    required this.lat,
    required this.lng,
    required this.area,
    required this.town,
    required this.county,
    required this.placeType,
  });

  final String title;
  final String subtitle;
  final String displayName;
  final double lat;
  final double lng;
  final String area;
  final String town;
  final String county;
  final String placeType;
}

/// Interactive map & place search picker centered on Luton Hospital Pharmacy
/// (China Centre, Ngong Road, Nairobi: -1.299354665308045, 36.796933755825656) with:
/// - 1-tap GPS "Deliver to My Current Location"
/// - Dual-engine Kenya place search (Photon + Nominatim) for apartments,
///   businesses, plazas, hospitals, offices, roads, and estates
/// - Optional apartment/floor/suite note for Bolt Send riders.
class MapLocationPickerScreen extends StatefulWidget {
  const MapLocationPickerScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialAddressLabel,
  });

  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialAddressLabel;

  /// Luton Hospital Pharmacy single branch dispatch origin (China Centre, Ngong Road).
  static const LatLng pharmacyOrigin =
      LatLng(LutonBrandInfo.originLatitude, LutonBrandInfo.originLongitude);

  static Future<PickedMapLocation?> show(
    BuildContext context, {
    double? initialLatitude,
    double? initialLongitude,
    String? initialAddressLabel,
  }) {
    return Navigator.of(context).push<PickedMapLocation>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => MapLocationPickerScreen(
          initialLatitude: initialLatitude,
          initialLongitude: initialLongitude,
          initialAddressLabel: initialAddressLabel,
        ),
      ),
    );
  }

  /// Fetches the user's current GPS position, reverse-geocodes the street/area,
  /// and returns a ready-to-quote [PickedMapLocation].
  /// Throws a [FormatException] with a clear user-facing message if GPS is off
  /// or permission is denied.
  static Future<PickedMapLocation> detectCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const FormatException(
        'Location services (GPS) are turned off. Please enable GPS on your phone and retry.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const FormatException(
        'Location permission denied. Allow location access to deliver to your current location.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const FormatException(
        'Location permission is permanently denied. Enable it in Android Settings → Apps → Luton Pharmacy → Permissions.',
      );
    }

    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (_) {
      position = await Geolocator.getLastKnownPosition();
    }

    if (position == null) {
      throw const FormatException(
        'Could not get a GPS fix right now. Move near a window or search your apartment/business on the map.',
      );
    }

    final pin = LatLng(position.latitude, position.longitude);
    const distance = Distance();
    final distanceKm = distance.as(LengthUnit.Kilometer, pharmacyOrigin, pin);

    final resolved = await _reverseGeocodePoint(pin);
    return PickedMapLocation(
      latitude: pin.latitude,
      longitude: pin.longitude,
      addressLabel: resolved.addressLabel,
      area: resolved.area,
      town: resolved.town,
      county: resolved.county,
      distanceKm: distanceKm,
    );
  }

  static Future<_ResolvedAddress> _reverseGeocodePoint(LatLng point) async {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://nominatim.openstreetmap.org',
        connectTimeout: const Duration(seconds: 7),
        receiveTimeout: const Duration(seconds: 9),
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'LutonHospitalPharmacyApp/1.0 (info@lutonhospital.co.ke)',
        },
      ),
    );
    try {
      final resp = await dio.get<dynamic>(
        '/reverse',
        queryParameters: {
          'lat': point.latitude,
          'lon': point.longitude,
          'format': 'json',
          'addressdetails': 1,
          'zoom': 18,
        },
      );
      if (resp.data is Map<String, dynamic>) {
        final data = resp.data as Map<String, dynamic>;
        final addr = data['address'] is Map<String, dynamic>
            ? data['address'] as Map<String, dynamic>
            : const <String, dynamic>{};

        final building = _firstNonEmpty([
          data['name'],
          addr['building'],
          addr['amenity'],
          addr['shop'],
          addr['office'],
          addr['residential'],
        ]);
        final road = _firstNonEmpty([
          addr['road'],
          addr['pedestrian'],
          addr['footway'],
        ]);
        final area = _firstNonEmpty([
              addr['suburb'],
              addr['neighbourhood'],
              addr['quarter'],
              addr['village'],
              addr['residential'],
              road,
            ]) ??
            'Nairobi';
        final town = _firstNonEmpty([
              addr['city'],
              addr['town'],
              addr['county'],
            ]) ??
            'Nairobi';
        final county = _firstNonEmpty([
              addr['county'],
              addr['state'],
              town,
            ]) ??
            'Nairobi';

        final parts = <String>[
          if (building != null && building.isNotEmpty) building,
          if (road != null && road.isNotEmpty && road != building) road,
          if (area.isNotEmpty && area != road && area != building) area,
          if (town.isNotEmpty && town != area) town,
        ];

        final label = parts.isNotEmpty
            ? parts.join(', ')
            : (data['display_name']?.toString() ??
                'Current Location (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})');

        return _ResolvedAddress(
          addressLabel: label,
          area: area,
          town: town,
          county: county,
        );
      }
    } catch (_) {
      // Fallback to coordinates below.
    }
    return _ResolvedAddress(
      addressLabel:
          'Pinned Location (${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)})',
      area: 'Nairobi',
      town: 'Nairobi',
      county: 'Nairobi',
    );
  }

  static String? _firstNonEmpty(List<dynamic> values) {
    for (final v in values) {
      final s = v?.toString().trim() ?? '';
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  @override
  State<MapLocationPickerScreen> createState() =>
      _MapLocationPickerScreenState();
}

class _ResolvedAddress {
  const _ResolvedAddress({
    required this.addressLabel,
    required this.area,
    required this.town,
    required this.county,
  });

  final String addressLabel;
  final String area;
  final String town;
  final String county;
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _buildingNoteController = TextEditingController();

  final Dio _photon = Dio(
    BaseOptions(
      baseUrl: 'https://photon.komoot.io',
      connectTimeout: const Duration(seconds: 7),
      receiveTimeout: const Duration(seconds: 9),
      headers: const {
        'Accept': 'application/json',
        'User-Agent': 'LutonHospitalPharmacyApp/1.0 (info@lutonhospital.co.ke)',
      },
    ),
  );

  final Dio _nominatim = Dio(
    BaseOptions(
      baseUrl: 'https://nominatim.openstreetmap.org',
      connectTimeout: const Duration(seconds: 7),
      receiveTimeout: const Duration(seconds: 9),
      headers: const {
        'Accept': 'application/json',
        'User-Agent': 'LutonHospitalPharmacyApp/1.0 (info@lutonhospital.co.ke)',
      },
    ),
  );

  late LatLng _selectedPin;
  String _addressLabel = 'Search apartment, business, or tap Use My Location';
  String _area = 'Nairobi';
  String _town = 'Nairobi';
  String _county = 'Nairobi';
  bool _isResolving = false;
  bool _isLocatingGps = false;
  bool _isSearching = false;
  String? _searchStatusHint;
  List<_SearchResult> _searchResults = const [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _selectedPin = (widget.initialLatitude != null &&
            widget.initialLongitude != null)
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : MapLocationPickerScreen.pharmacyOrigin;
    if (widget.initialAddressLabel != null &&
        widget.initialAddressLabel!.trim().isNotEmpty) {
      _addressLabel = widget.initialAddressLabel!.trim();
    } else {
      _reverseGeocode(_selectedPin);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _buildingNoteController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  double get _distanceKm {
    const distance = Distance();
    return distance.as(
      LengthUnit.Kilometer,
      MapLocationPickerScreen.pharmacyOrigin,
      _selectedPin,
    );
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _searchResults = const [];
        _searchStatusHint = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () => _searchPlaces(q));
  }

  Future<void> _searchPlaces(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    setState(() {
      _isSearching = true;
      _searchStatusHint = null;
    });

    // Query Photon (fast POI/apartment/business autocomplete biased to Nairobi)
    // and Nominatim (Kenya street/estate index) in parallel for maximum hit rate.
    final results = <_SearchResult>[];

    Future<List<_SearchResult>> fetchPhoton() async {
      try {
        final resp = await _photon.get<dynamic>(
          '/api/',
          queryParameters: {
            'q': trimmed,
            'lat': -1.2921,
            'lon': 36.8219,
            'limit': 8,
            // Kenya bounding box (minLon, minLat, maxLon, maxLat)
            'bbox': '33.9,-4.7,41.9,5.0',
            'lang': 'en',
          },
        );
        final out = <_SearchResult>[];
        final features = resp.data is Map<String, dynamic>
            ? resp.data['features']
            : null;
        if (features is List) {
          for (final raw in features.whereType<Map<String, dynamic>>()) {
            final geom = raw['geometry'];
            final props = raw['properties'];
            if (geom is! Map || props is! Map) continue;
            final coords = geom['coordinates'];
            if (coords is! List || coords.length < 2) continue;
            final lng = (coords[0] as num?)?.toDouble();
            final lat = (coords[1] as num?)?.toDouble();
            if (lat == null || lng == null) continue;

            final country = (props['country'] ?? '').toString().toLowerCase();
            final countryCode =
                (props['countrycode'] ?? '').toString().toLowerCase();
            if (countryCode.isNotEmpty && countryCode != 'ke') continue;
            if (country.isNotEmpty &&
                countryCode.isEmpty &&
                !country.contains('kenya')) {
              continue;
            }

            final name = (props['name'] ?? '').toString().trim();
            final street = (props['street'] ?? '').toString().trim();
            final district = (props['district'] ?? '').toString().trim();
            final locality = (props['locality'] ?? '').toString().trim();
            final city = (props['city'] ?? '').toString().trim();
            final county = (props['county'] ?? props['state'] ?? '').toString().trim();
            final osmValue = (props['osm_value'] ?? props['type'] ?? '').toString();

            final title = name.isNotEmpty
                ? name
                : (street.isNotEmpty
                    ? street
                    : (district.isNotEmpty ? district : city));
            if (title.isEmpty) continue;

            final area = district.isNotEmpty
                ? district
                : (locality.isNotEmpty
                    ? locality
                    : (street.isNotEmpty ? street : title));
            final town = city.isNotEmpty ? city : 'Nairobi';
            final subParts = <String>[
              if (street.isNotEmpty && street != title) street,
              if (district.isNotEmpty && district != title && district != street)
                district,
              if (town.isNotEmpty && town != title && town != district) town,
            ];
            final subtitle = subParts.isNotEmpty ? subParts.join(', ') : 'Kenya';
            final full = subParts.isNotEmpty ? '$title, $subtitle' : title;

            out.add(
              _SearchResult(
                title: title,
                subtitle: subtitle,
                displayName: full,
                lat: lat,
                lng: lng,
                area: area,
                town: town,
                county: county.isNotEmpty ? county : town,
                placeType: osmValue,
              ),
            );
          }
        }
        return out;
      } catch (_) {
        return const [];
      }
    }

    Future<List<_SearchResult>> fetchNominatim() async {
      try {
        final resp = await _nominatim.get<dynamic>(
          '/search',
          queryParameters: {
            'q': trimmed,
            'countrycodes': 'ke',
            'format': 'json',
            'addressdetails': 1,
            'namedetails': 1,
            'limit': 6,
          },
        );
        final out = <_SearchResult>[];
        if (resp.data is List) {
          for (final item
              in (resp.data as List).whereType<Map<String, dynamic>>()) {
            final lat = double.tryParse((item['lat'] ?? '').toString());
            final lng = double.tryParse((item['lon'] ?? '').toString());
            if (lat == null || lng == null) continue;

            final addr = item['address'] is Map<String, dynamic>
                ? item['address'] as Map<String, dynamic>
                : const <String, dynamic>{};
            final namedetails = item['namedetails'] is Map<String, dynamic>
                ? item['namedetails'] as Map<String, dynamic>
                : const <String, dynamic>{};

            final display = (item['display_name'] ?? '').toString().trim();
            final title = (namedetails['name'] ??
                    item['name'] ??
                    addr['building'] ??
                    addr['amenity'] ??
                    addr['road'] ??
                    addr['suburb'] ??
                    display.split(',').first)
                .toString()
                .trim();
            final area = (addr['suburb'] ??
                    addr['neighbourhood'] ??
                    addr['quarter'] ??
                    addr['road'] ??
                    addr['town'] ??
                    title)
                .toString()
                .trim();
            final town = (addr['city'] ??
                    addr['town'] ??
                    addr['county'] ??
                    'Nairobi')
                .toString()
                .trim();
            final county =
                (addr['county'] ?? addr['state'] ?? town).toString().trim();
            final subtitleParts = display
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty && s != title)
                .take(3)
                .toList();

            out.add(
              _SearchResult(
                title: title.isNotEmpty ? title : 'Selected Location',
                subtitle: subtitleParts.isNotEmpty
                    ? subtitleParts.join(', ')
                    : town,
                displayName: display.isNotEmpty ? display : title,
                lat: lat,
                lng: lng,
                area: area.isNotEmpty ? area : 'Nairobi',
                town: town.isNotEmpty ? town : 'Nairobi',
                county: county.isNotEmpty ? county : 'Nairobi',
                placeType: (item['type'] ?? item['class'] ?? '').toString(),
              ),
            );
          }
        }
        return out;
      } catch (_) {
        return const [];
      }
    }

    final batches = await Future.wait<List<_SearchResult>>([
      fetchPhoton(),
      fetchNominatim(),
    ]);

    // Merge & deduplicate results within ~50m of each other.
    const dist = Distance();
    for (final batch in batches) {
      for (final candidate in batch) {
        final duplicate = results.any(
          (existing) =>
              dist.as(
                LengthUnit.Meter,
                LatLng(existing.lat, existing.lng),
                LatLng(candidate.lat, candidate.lng),
              ) <
              50,
        );
        if (!duplicate) {
          results.add(candidate);
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _searchResults = results.take(8).toList();
      _isSearching = false;
      _searchStatusHint = _searchResults.isEmpty
          ? 'No exact match found. Try a nearby road/estate or tap the map to drop your pin.'
          : null;
    });
  }

  Future<void> _useMyCurrentLocation() async {
    if (_isLocatingGps) return;
    setState(() {
      _isLocatingGps = true;
      _searchResults = const [];
      _searchStatusHint = null;
    });

    try {
      final picked = await MapLocationPickerScreen.detectCurrentLocation();
      if (!mounted) return;
      final point = LatLng(picked.latitude, picked.longitude);
      setState(() {
        _selectedPin = point;
        _addressLabel = picked.addressLabel;
        _area = picked.area;
        _town = picked.town;
        _county = picked.county;
        _isLocatingGps = false;
        _isResolving = false;
      });
      _mapController.move(point, 16.5);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Located: ${picked.addressLabel}'),
            duration: const Duration(seconds: 2),
          ),
        );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _isLocatingGps = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLocatingGps = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to detect GPS right now. Check GPS or search your location.',
            ),
          ),
        );
    }
  }

  Future<void> _reverseGeocode(LatLng point) async {
    setState(() => _isResolving = true);
    final resolved = await MapLocationPickerScreen._reverseGeocodePoint(point);
    if (!mounted) return;
    setState(() {
      _addressLabel = resolved.addressLabel;
      _area = resolved.area;
      _town = resolved.town;
      _county = resolved.county;
      _isResolving = false;
    });
  }

  void _selectPoint(LatLng point, {bool moveMap = false}) {
    setState(() {
      _selectedPin = point;
      _searchResults = const [];
      _searchStatusHint = null;
    });
    if (moveMap) {
      _mapController.move(point, 16);
    }
    _reverseGeocode(point);
  }

  void _selectSearchResult(_SearchResult item) {
    final point = LatLng(item.lat, item.lng);
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedPin = point;
      _addressLabel = item.displayName;
      _area = item.area;
      _town = item.town;
      _county = item.county;
      _searchResults = const [];
      _searchStatusHint = null;
      _searchController.text = item.title;
    });
    _mapController.move(point, 16.5);
  }

  void _confirmLocation() {
    final buildingNote = _buildingNoteController.text.trim();
    final fullLabel = buildingNote.isNotEmpty
        ? '$buildingNote, $_addressLabel'
        : _addressLabel;

    Navigator.of(context).pop(
      PickedMapLocation(
        latitude: _selectedPin.latitude,
        longitude: _selectedPin.longitude,
        addressLabel: fullLabel,
        area: _area,
        town: _town,
        county: _county,
        distanceKm: _distanceKm,
        buildingDetails: buildingNote,
      ),
    );
  }

  IconData _iconForPlaceType(String type) {
    final t = type.toLowerCase();
    if (t.contains('apart') || t.contains('house') || t.contains('residential')) {
      return Icons.apartment_rounded;
    }
    if (t.contains('shop') ||
        t.contains('mall') ||
        t.contains('office') ||
        t.contains('commercial') ||
        t.contains('bank') ||
        t.contains('hotel') ||
        t.contains('restaurant')) {
      return Icons.business_rounded;
    }
    if (t.contains('hospital') || t.contains('clinic') || t.contains('pharm')) {
      return Icons.local_hospital_outlined;
    }
    return Icons.location_on_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final distKm = _distanceKm;
    const distanceCalc = Distance();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: LutonColors.inkPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: LutonColors.hairline),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Delivery Location',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: LutonColors.inkPrimary,
              ),
            ),
            Text(
              'Search apartment, business, or use your live GPS',
              style: TextStyle(
                fontSize: 11,
                color: LutonColors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedPin,
              initialZoom: 15,
              minZoom: 6,
              maxZoom: 19,
              onTap: (_, point) => _selectPoint(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'ke.co.lutonhospital.apps',
              ),
              MarkerLayer(
                markers: [
                  // Luton Hospital Pharmacy origin marker
                  Marker(
                    point: MapLocationPickerScreen.pharmacyOrigin,
                    width: 40,
                    height: 40,
                    child: Tooltip(
                      message: 'Luton Hospital Pharmacy (Dispatch Origin)',
                      child: Container(
                        decoration: BoxDecoration(
                          color: LutonColors.primaryGreen,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.local_pharmacy_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  // Customer's selected delivery pin
                  Marker(
                    point: _selectedPin,
                    width: 52,
                    height: 52,
                    alignment: Alignment.topCenter,
                    child: const Icon(
                      Icons.location_on_rounded,
                      color: LutonColors.accentRed,
                      size: 46,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Top Search Bar + 1-Tap "Deliver to My Current Location" Pill
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              children: [
                Material(
                  elevation: 4,
                  shadowColor: Colors.black.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white,
                  child: TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    onSubmitted: _searchPlaces,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText:
                          'Search apartment, business, mall, estate or road...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: LutonColors.inkMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: LutonColors.inkPrimary,
                      ),
                      suffixIcon: _isSearching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : (_searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchResults = const [];
                                      _searchStatusHint = null;
                                    });
                                  },
                                )
                              : null),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                // Prominent 1-Tap "Deliver to My Current Location" Button
                Align(
                  alignment: Alignment.centerLeft,
                  child: Material(
                    elevation: 3,
                    shadowColor: Colors.black.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(24),
                    color: Colors.white,
                    child: InkWell(
                      onTap: _isLocatingGps ? null : _useMyCurrentLocation,
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_isLocatingGps)
                              const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: LutonColors.primaryGreen,
                                ),
                              )
                            else
                              const Icon(
                                Icons.my_location_rounded,
                                size: 17,
                                color: LutonColors.primaryGreen,
                              ),
                            const SizedBox(width: 7),
                            Text(
                              _isLocatingGps
                                  ? 'Detecting your GPS location...'
                                  : 'Deliver to My Current Location',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: LutonColors.inkPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                if (_searchResults.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    constraints: const BoxConstraints(maxHeight: 260),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: LutonColors.hairline),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _searchResults.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: LutonColors.hairline),
                      itemBuilder: (context, index) {
                        final item = _searchResults[index];
                        final km = distanceCalc.as(
                          LengthUnit.Kilometer,
                          MapLocationPickerScreen.pharmacyOrigin,
                          LatLng(item.lat, item.lng),
                        );
                        return ListTile(
                          dense: true,
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              _iconForPlaceType(item.placeType),
                              size: 18,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          title: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: LutonColors.inkPrimary,
                            ),
                          ),
                          subtitle: Text(
                            item.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.2,
                              color: LutonColors.inkSecondary,
                            ),
                          ),
                          trailing: Text(
                            '${km.toStringAsFixed(1)} km',
                            style: const TextStyle(
                              fontSize: 10.8,
                              fontWeight: FontWeight.w700,
                              color: LutonColors.inkMuted,
                            ),
                          ),
                          onTap: () => _selectSearchResult(item),
                        );
                      },
                    ),
                  )
                else if (_searchStatusHint != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: LutonColors.hairline),
                    ),
                    child: Text(
                      _searchStatusHint!,
                      style: const TextStyle(
                        fontSize: 11.8,
                        color: LutonColors.inkSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Live GPS FAB
          Positioned(
            right: 12,
            bottom: 242,
            child: FloatingActionButton.small(
              heroTag: 'gps_current_location_fab',
              backgroundColor: Colors.white,
              foregroundColor: LutonColors.primaryGreen,
              tooltip: 'Use My Current GPS Location',
              onPressed: _isLocatingGps ? null : _useMyCurrentLocation,
              child: _isLocatingGps
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),

          // Bottom Confirmation Card + Optional Apartment / Business Suite Note
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Material(
                elevation: 8,
                shadowColor: Colors.black.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: LutonColors.accentRed,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isResolving
                                      ? 'Resolving street & building...'
                                      : _addressLabel,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: LutonColors.inkPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${distKm.toStringAsFixed(1)} km from Luton Pharmacy • Tap map to fine-tune pin',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: LutonColors.inkMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _buildingNoteController,
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(fontSize: 12.8),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText:
                              'Apartment / House / Floor / Business name (optional)',
                          hintStyle: const TextStyle(
                            fontSize: 12,
                            color: LutonColors.inkMuted,
                          ),
                          prefixIcon: const Icon(
                            Icons.apartment_outlined,
                            size: 18,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: LutonColors.hairline),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton.icon(
                          onPressed: (_isResolving || _isLocatingGps)
                              ? null
                              : _confirmLocation,
                          icon: const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Confirm Delivery Location',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
