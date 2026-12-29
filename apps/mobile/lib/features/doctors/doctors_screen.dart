import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/route_service.dart';
import '../../core/theme.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/route_planner_card.dart';
import 'doctor.dart';
import 'doctor_card.dart';
import 'doctor_detail_screen.dart';

enum _LocationIssue {
  serviceDisabled,
  permissionDenied,
  permissionBlocked,
  unavailable
}

/// Full map canvas with a draggable nearby-care drawer.
class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({
    super.key,
    required this.isSignedIn,
    required this.onNavigate,
    required this.onRequestSignIn,
  });
  final bool isSignedIn;
  final Future<void> Function(int index) onNavigate;
  final Future<bool> Function() onRequestSignIn;
  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _MapItem {
  const _MapItem({
    required this.title,
    required this.subtitle,
    required this.lat,
    required this.lon,
    required this.distanceKm,
    this.doctor,
  });

  final String title;
  final String subtitle;
  final double lat;
  final double lon;
  final double distanceKm;
  final Doctor? doctor;
}

const _types = ['DOCTORS', 'CLINIC', 'HOSPITAL', 'LABORATORY', 'PHARMACY'];
const _typeLabels = {
  'DOCTORS': 'doctors',
  'CLINIC': 'clinic',
  'HOSPITAL': 'hospital',
  'LABORATORY': 'laboratory',
  'PHARMACY': 'pharmacy',
};
const _defaultSpecializations = [
  'Pediatrics',
  'Cardiology',
  'Dermatology',
  'Therapy',
];

class _DoctorsScreenState extends State<DoctorsScreen> {
  final _api = ApiClient.instance;
  final _mapController = MapController();
  final _sheetController = DraggableScrollableController();
  final _city = TextEditingController();

  String _type = 'DOCTORS';
  String? _specialization;
  List<String> _specializations = List.of(_defaultSpecializations);
  double _radiusKm = 5;
  LatLng _center = const LatLng(AppConfig.fallbackLat, AppConfig.fallbackLon);
  LatLng? _movedTo;
  _MapItem? _selectedItem;
  List<_MapItem> _items = const [];
  _LocationIssue? _locationIssue;
  LatLng? _userLocation;
  List<LatLng> _route = const [];
  RoutePlan? _routePlan;
  LatLng? _routeOrigin;
  _MapItem? _routeTarget;
  TravelMode _travelMode = TravelMode.car;
  _MapItem? _routingItem;
  Future<List<_MapItem>>? _future;
  bool _mapReady = false;
  bool _locating = true;
  bool _searching = false;
  int _loadGeneration = 0;
  double _sheetExtent = 0.4;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    _sheetController.addListener(_onSheetExtentChanged);
    _loadSpecializations();
    _locate();
  }

  @override
  void dispose() {
    _sheetController.removeListener(_onSheetExtentChanged);
    _city.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  void _onSheetExtentChanged() {
    if (!_sheetController.isAttached || !mounted) return;
    final extent = _sheetController.size;
    if ((extent - _sheetExtent).abs() < 0.01) return;
    setState(() => _sheetExtent = extent);
  }

  Future<void> _loadSpecializations() async {
    try {
      final values =
          (await _api.get('/doctors/specializations') as List).cast<String>();
      if (!mounted) return;
      setState(() {
        _specializations =
            values.isEmpty ? List.of(_defaultSpecializations) : values;
        if (_specialization != null &&
            !_specializations.contains(_specialization)) {
          _specializations.insert(0, _specialization!);
        }
      });
    } on ApiException catch (error) {
      if (mounted) _showMessage(error.message);
    }
  }

  Future<void> _locate() async {
    if (mounted) setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _locationIssue = _LocationIssue.serviceDisabled;
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _locationIssue = _LocationIssue.permissionBlocked;
        return;
      }
      if (permission == LocationPermission.denied) {
        _locationIssue = _LocationIssue.permissionDenied;
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      _center = LatLng(position.latitude, position.longitude);
      _userLocation = _center;
      _locationIssue = null;
      _movedTo = null;
    } on Exception catch (error) {
      _locationIssue = _LocationIssue.unavailable;
      if (mounted) _showMessage('${Strings.t('locationUnavailable')} $error');
    } finally {
      if (mounted) {
        setState(() {
          _locating = false;
          _load();
        });
        if (_locationIssue == null) _moveCamera(_center);
      }
    }
  }

  Future<void> _openLocationSettings() async {
    try {
      if (_locationIssue == _LocationIssue.serviceDisabled) {
        await Geolocator.openLocationSettings();
      } else if (_locationIssue == _LocationIssue.permissionBlocked) {
        await Geolocator.openAppSettings();
      } else {
        await _locate();
      }
    } on Exception catch (error) {
      if (mounted) _showMessage('${Strings.t('locationUnavailable')} $error');
    }
  }

  void _onMapReady() {
    _mapReady = true;
    _moveCamera(_center);
  }

  void _moveCamera(LatLng center, {double zoom = 13}) {
    if (_mapReady) _mapController.move(center, zoom);
  }

  void _zoomBy(double amount) {
    if (!_mapReady) return;
    final camera = _mapController.camera;
    final zoom = (camera.zoom + amount).clamp(3.0, 19.0).toDouble();
    _mapController.move(camera.center, zoom);
  }

  void _resetNorth() {
    if (_mapReady) _mapController.rotate(0);
  }

  void _moveTo(LatLng center) {
    setState(() {
      _center = center;
      _movedTo = null;
      _selectedItem = null;
      _route = const [];
      _routePlan = null;
      _routeOrigin = null;
      _routeTarget = null;
      _load();
    });
    _moveCamera(center);
  }

  bool _isRouting(_MapItem item) {
    final active = _routingItem;
    return active != null &&
        active.title == item.title &&
        active.lat == item.lat &&
        active.lon == item.lon;
  }

  void _load() {
    _items = const [];
    _future = _loadItems(++_loadGeneration);
  }

  Future<List<_MapItem>> _loadItems(int generation) async {
    final items = await _fetch();
    if (mounted && generation == _loadGeneration) {
      setState(() => _items = items);
    }
    return items;
  }

  Future<List<_MapItem>> _fetch() async {
    final query = {
      'latitude': '${_center.latitude}',
      'longitude': '${_center.longitude}',
      'radius': '$_radiusKm',
    };
    if (_type == 'DOCTORS') {
      if (_specialization != null) query['specialization'] = _specialization!;
      final json = await _api.get('/doctors/nearby', query: query) as List;
      return json.map((entry) {
        final doctor = Doctor.fromJson(entry as Map<String, dynamic>);
        return _MapItem(
          title: doctor.fullName,
          subtitle: '${doctor.specialization} · ${doctor.clinicName}',
          lat: doctor.latitude,
          lon: doctor.longitude,
          distanceKm: doctor.distanceKm,
          doctor: doctor,
        );
      }).toList();
    }
    query['type'] = _type;
    final json = await _api.get('/places/nearby', query: query) as List;
    return json.map((entry) {
      final place = entry as Map<String, dynamic>;
      return _MapItem(
        title: place['name'] as String,
        subtitle:
            '${place['address'] ?? ''} ${place['openingHours'] ?? ''}'.trim(),
        lat: (place['latitude'] as num).toDouble(),
        lon: (place['longitude'] as num).toDouble(),
        distanceKm: (place['distanceKm'] as num).toDouble(),
      );
    }).toList();
  }

  Future<void> _searchCity() async {
    final query = _city.text.trim();
    if (query.isEmpty || _searching) return;
    setState(() => _searching = true);
    try {
      final results =
          await _api.get('/maps/geocode', query: {'q': query}) as List;
      if (results.isEmpty) {
        _showMessage(Strings.t('locationNotFound'));
        return;
      }
      final result = results.first as Map<String, dynamic>;
      _moveTo(LatLng(
        (result['latitude'] as num).toDouble(),
        (result['longitude'] as num).toDouble(),
      ));
    } on ApiException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openFilters() async {
    var radius = _radiusKm;
    var specialization = _specialization;
    final height = MediaQuery.sizeOf(context).height * 0.72;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(Strings.t('filters'),
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(Strings.t('distance')),
                      Text('${radius.round()} ${Strings.t('km')}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  Slider(
                    value: radius,
                    min: 1,
                    max: 25,
                    divisions: 24,
                    label: '${radius.round()} ${Strings.t('km')}',
                    onChanged: (value) => setModalState(() => radius = value),
                  ),
                  if (_type == 'DOCTORS') ...[
                    const SizedBox(height: 12),
                    Text(Strings.t('specialization'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final item in _specializations)
                              FilterChip(
                                label: Text(item),
                                selected: specialization == item,
                                onSelected: (selected) => setModalState(() =>
                                    specialization = selected ? item : null),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => setModalState(() {
                          radius = 5;
                          specialization = null;
                        }),
                        child: Text(Strings.t('clearFilters')),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _radiusKm = radius;
                            _specialization = specialization;
                            _selectedItem = null;
                            _load();
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: Text(Strings.t('applyFilters')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _selectType(String type) {
    if (_type == type) return;
    setState(() {
      _type = type;
      _selectedItem = null;
      _route = const [];
      _routePlan = null;
      _routeOrigin = null;
      _routeTarget = null;
      _load();
    });
  }

  void _selectItem(_MapItem item) {
    setState(() {
      _selectedItem = item;
      _route = const [];
      _routePlan = null;
      _routeOrigin = null;
      _routeTarget = null;
    });
    _moveCamera(LatLng(item.lat, item.lon), zoom: 14);
    if (_sheetController.isAttached) {
      _sheetController.animateTo(
        0.56,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _open(_MapItem item) {
    final doctor = item.doctor;
    if (doctor == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DoctorDetailScreen(
          doctorId: doctor.id,
          isSignedIn: widget.isSignedIn,
          onRequestSignIn: widget.onRequestSignIn,
        ),
      ),
    );
  }

  Future<void> _routeTo(
    _MapItem item, {
    TravelMode mode = TravelMode.car,
  }) async {
    if (_routingItem != null) return;
    setState(() {
      _routingItem = item;
      _route = const [];
      _routePlan = null;
      _routeOrigin = _userLocation;
      _routeTarget = item;
      _travelMode = mode;
      _selectedItem = item;
    });
    try {
      if (_userLocation == null && mode != TravelMode.transit) {
        await _locate();
      }
      final origin = _userLocation;
      if (origin == null) {
        if (mode != TravelMode.transit) {
          _showMessage(Strings.t('routeLocationUnavailable'));
          return;
        }
        if (mounted) {
          setState(() {
            _route = const [];
            _routePlan = null;
            _routeOrigin = null;
            _selectedItem = item;
          });
        }
        return;
      }
      final route = await RouteService.route(
        origin,
        LatLng(item.lat, item.lon),
        mode: mode,
      );
      if (!mounted) return;
      setState(() {
        _route = route?.points ?? const [];
        _routePlan = route;
        _routeOrigin = origin;
        _selectedItem = item;
      });
      if (route != null) {
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(route.points),
            padding: const EdgeInsets.all(48),
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) _showMessage('${Strings.t('routeFailed')} $error');
    } finally {
      if (mounted) setState(() => _routingItem = null);
    }
  }

  Future<void> _startNavigation(_MapItem item) async {
    try {
      final opened = await launchUrl(
        RouteService.navigationUri(
          _routeOrigin ?? _userLocation,
          LatLng(item.lat, item.lon),
          _travelMode,
        ),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) _showMessage(Strings.t('mapOpenFailed'));
    } on Exception catch (error) {
      if (mounted) _showMessage('${Strings.t('mapOpenFailed')} $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _locationIssueText() {
    switch (_locationIssue!) {
      case _LocationIssue.serviceDisabled:
        return Strings.t('locationServicesOff');
      case _LocationIssue.permissionDenied:
        return Strings.t('locationPermissionRequired');
      case _LocationIssue.permissionBlocked:
        return Strings.t('locationPermissionBlocked');
      case _LocationIssue.unavailable:
        return Strings.t('locationUnavailable');
    }
  }

  Future<void> _searchThisArea() async {
    final center = _movedTo;
    if (center == null) return;
    _moveTo(center);
  }

  void _closeDrawerAndNavigate(int index) {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onNavigate(index);
    });
  }

  void _closeDrawerAndSignIn() {
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _requestSignInFromDrawer();
    });
  }

  Future<void> _requestSignInFromDrawer() async {
    await widget.onRequestSignIn();
  }

  Widget _navigationDrawer() {
    final scheme = Theme.of(context).colorScheme;
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              color: scheme.primary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Image.asset(
                      'assets/icon.png',
                      width: 48,
                      height: 48,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Salomat',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  if (!widget.isSignedIn) ...[
                    const SizedBox(height: 4),
                    Text(
                      Strings.t('guestMode'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onPrimary.withAlpha(205),
                          ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 10),
                children: [
                  _drawerItem(Icons.map_outlined, 'doctors', 1),
                  _drawerItem(Icons.home_outlined, 'home', 0),
                  _drawerItem(Icons.calendar_month_outlined, 'appointments', 2),
                  _drawerItem(Icons.favorite_border, 'health', 3),
                  _drawerItem(Icons.person_outline, 'profile', 4),
                ],
              ),
            ),
            if (!widget.isSignedIn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _closeDrawerAndSignIn,
                    icon: const Icon(Icons.login),
                    label: Text(Strings.t('login')),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _drawerItem(IconData icon, String label, int index) {
    final locked = !widget.isSignedIn && index != 1;
    return ListTile(
      leading: Icon(icon),
      title: Text(Strings.t(label)),
      selected: index == 1,
      trailing: locked
          ? Tooltip(
              message: Strings.t('signInRequired'),
              child: const Icon(Icons.lock_outline, size: 18),
            )
          : null,
      onTap: () => _closeDrawerAndNavigate(index),
    );
  }

  Widget _mapManipulationControls() {
    final scheme = Theme.of(context).colorScheme;
    final showNorthReset = _rotation.abs() > 0.5;
    return GlassSurface(
      radius: 17,
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: Strings.t('zoomIn'),
            onPressed: () => _zoomBy(1),
            icon: const Icon(Icons.add),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          ),
          Divider(
              height: 1, indent: 8, endIndent: 8, color: scheme.outlineVariant),
          IconButton(
            tooltip: Strings.t('zoomOut'),
            onPressed: () => _zoomBy(-1),
            icon: const Icon(Icons.remove),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          ),
          if (showNorthReset) ...[
            Divider(
                height: 1,
                indent: 8,
                endIndent: 8,
                color: scheme.outlineVariant),
            IconButton(
              tooltip: Strings.t('resetNorth'),
              onPressed: _resetNorth,
              icon: const Icon(Icons.navigation),
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: _navigationDrawer(),
      body: LayoutBuilder(
        builder: (context, constraints) => Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom: 13,
                  minZoom: 3,
                  maxZoom: 19,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all,
                  ),
                  onMapReady: _onMapReady,
                  onPositionChanged: (camera, hasGesture) {
                    if (!hasGesture && camera.rotation == _rotation) return;
                    setState(() {
                      if (hasGesture) _movedTo = camera.center;
                      _rotation = camera.rotation;
                    });
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'uz.salomat.health',
                  ),
                  if (_route.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _route,
                          strokeWidth: 5,
                          color: AppTheme.teal,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      if (_userLocation != null)
                        Marker(
                          point: _userLocation!,
                          width: 34,
                          height: 34,
                          child: _currentLocationMarker(),
                        ),
                      for (final item in _items)
                        Marker(
                          point: LatLng(item.lat, item.lon),
                          width: 44,
                          height: 44,
                          child: GestureDetector(
                            onTap: () => _selectItem(item),
                            child: _mapMarker(item),
                          ),
                        ),
                    ],
                  ),
                  const SimpleAttributionWidget(
                    source: Text('© OpenStreetMap contributors'),
                  ),
                ],
              ),
            ),
            _mapSearchControls(),
            if (_movedTo != null)
              Positioned(
                top: MediaQuery.paddingOf(context).top + 78,
                right: 16,
                child: FilledButton.tonalIcon(
                  onPressed: _searchThisArea,
                  icon: const Icon(Icons.search),
                  label: Text(Strings.t('searchArea')),
                ),
              ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeOut,
              right: 16,
              bottom: constraints.maxHeight * _sheetExtent + 12,
              child: _mapManipulationControls(),
            ),
            DraggableScrollableSheet(
              controller: _sheetController,
              initialChildSize: 0.4,
              minChildSize: 0.19,
              maxChildSize: 0.88,
              snap: true,
              snapSizes: const [0.19, 0.4, 0.88],
              builder: (context, scrollController) => _resultsDrawer(
                context,
                scrollController,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapSearchControls() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassSurface(
                radius: 21,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Row(
                  children: [
                    Builder(
                      builder: (scaffoldContext) => IconButton(
                        tooltip: Strings.t('menu'),
                        onPressed: () =>
                            Scaffold.of(scaffoldContext).openDrawer(),
                        icon: const Icon(Icons.menu_open_rounded),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _city,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _searchCity(),
                        decoration: InputDecoration(
                          hintText: Strings.t('searchCity'),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: AppTheme.teal.withAlpha(220),
                          ),
                          isDense: true,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                            horizontal: 2,
                          ),
                        ),
                      ),
                    ),
                    if (_searching)
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    else
                      IconButton(
                        tooltip: Strings.t('search'),
                        onPressed: _searchCity,
                        icon: const Icon(Icons.arrow_forward_rounded),
                      ),
                    Container(
                      width: 1,
                      height: 28,
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    IconButton(
                      tooltip: Strings.t('currentLocation'),
                      onPressed: _locating ? null : _locate,
                      icon: _locating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.near_me_rounded),
                    ),
                  ],
                ),
              ),
              if (_locationIssue != null) _locationIssueBanner(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _locationIssueBanner() {
    final permanentlyBlocked =
        _locationIssue == _LocationIssue.permissionBlocked;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GlassSurface(
        radius: 18,
        tint: Theme.of(context).colorScheme.errorContainer.withAlpha(225),
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
        child: Row(
          children: [
            const Icon(Icons.location_off_outlined, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _locationIssueText(),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            TextButton(
              onPressed: _openLocationSettings,
              child: Text(Strings.t(
                permanentlyBlocked ||
                        _locationIssue == _LocationIssue.serviceDisabled
                    ? 'allowLocation'
                    : 'retry',
              )),
            ),
            IconButton(
              tooltip: Strings.t('notNow'),
              onPressed: () => setState(() => _locationIssue = null),
              icon: const Icon(Icons.close, size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultsDrawer(
      BuildContext context, ScrollController scrollController) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 18,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: CustomScrollView(
        controller: scrollController,
        slivers: [
          SliverToBoxAdapter(child: _drawerHeader()),
          SliverToBoxAdapter(child: _categoryFilters()),
          if (_type == 'DOCTORS')
            SliverToBoxAdapter(child: _specializationFilters()),
          if (_selectedItem != null)
            SliverToBoxAdapter(child: _selectedItemCard(_selectedItem!)),
          if (_routeTarget != null)
            SliverToBoxAdapter(child: _routePlannerCard(_routeTarget!)),
          _resultsSliver(),
          const SliverToBoxAdapter(child: SizedBox(height: 22)),
        ],
      ),
    );
  }

  Widget _drawerHeader() {
    final title =
        _type == 'DOCTORS' ? Strings.t('nearby') : Strings.t('nearbyPlaces');
    final titleIcon =
        _type == 'DOCTORS' ? Icons.medical_services_rounded : _placeIcon(_type);
    return Column(
      children: [
        const SizedBox(height: 11),
        Container(
          width: 40,
          height: 5,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.outlineVariant,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        if (!widget.isSignedIn)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 0),
            child: Row(
              children: [
                const Icon(
                  Icons.public_rounded,
                  size: 20,
                  color: AppTheme.teal,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    Strings.t('guestMode'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                TextButton(
                  onPressed: widget.onRequestSignIn,
                  child: Text(Strings.t('login')),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppTheme.citron.withAlpha(125),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(titleIcon, color: AppTheme.pine, size: 20),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                ),
              ),
              _filterButton(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _categoryFilters() => SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final type in _types)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(
                    type == 'DOCTORS'
                        ? Icons.medical_services_rounded
                        : _placeIcon(type),
                    size: 17,
                    color: _type == type ? AppTheme.pine : AppTheme.slate,
                  ),
                  label: Text(Strings.t(_typeLabels[type]!)),
                  selected: _type == type,
                  onSelected: (_) => _selectType(type),
                  showCheckmark: false,
                ),
              ),
          ],
        ),
      );

  Widget _filterButton() {
    final activeFilters =
        (_radiusKm == 5 ? 0 : 1) + (_specialization == null ? 0 : 1);
    return Tooltip(
      message: Strings.t('filters'),
      child: Material(
        color: AppTheme.mineral,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: _openFilters,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.tune_rounded, size: 19, color: AppTheme.pine),
                const SizedBox(width: 7),
                Text(
                  Strings.t('filters'),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.pine,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (activeFilters > 0) ...[
                  const SizedBox(width: 7),
                  Container(
                    width: 19,
                    height: 19,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppTheme.pine,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$activeFilters',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _specializationFilters() => SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          children: [
            for (final specialization in _specializations)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(specialization),
                  selected: _specialization == specialization,
                  onSelected: (selected) => setState(() {
                    _specialization = selected ? specialization : null;
                    _selectedItem = null;
                    _load();
                  }),
                ),
              ),
          ],
        ),
      );

  Widget _selectedItemCard(_MapItem item) {
    if (item.doctor != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
        child: DoctorCard(
          doctor: item.doctor!,
          onTap: () => _moveCamera(LatLng(item.lat, item.lon)),
          onBook: () => _open(item),
          onRoute: () => _routeTo(item),
          routeLoading: _isRouting(item),
          routeDisabled: _routingItem != null || _locating,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: _placeCard(item,
          onTap: () => _moveCamera(LatLng(item.lat, item.lon)),
          onRoute: () => _routeTo(item),
          routeLoading: _isRouting(item),
          routeDisabled: _routingItem != null || _locating),
    );
  }

  Widget _routePlannerCard(_MapItem item) {
    return RoutePlannerCard(
      destinationName: item.title,
      mode: _travelMode,
      route: _routePlan,
      loading: _isRouting(item),
      onModeChanged: (mode) => _routeTo(item, mode: mode),
      onStart: () => _startNavigation(item),
    );
  }

  Widget _resultsSliver() => FutureBuilder<List<_MapItem>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(Strings.t('loading')),
                  ],
                ),
              ),
            );
          }
          if (snapshot.hasError) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
                child: Column(
                  children: [
                    Text('${Strings.t('requestFailed')}: ${snapshot.error}',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => setState(_load),
                      icon: const Icon(Icons.refresh),
                      label: Text(Strings.t('retry')),
                    ),
                  ],
                ),
              ),
            );
          }
          final items = snapshot.data ?? const <_MapItem>[];
          if (items.isEmpty) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
                child: Text(Strings.t('empty'), textAlign: TextAlign.center),
              ),
            );
          }
          return SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                    child: Text(
                      '${items.length} ${Strings.t('results')}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  );
                }
                final item = items[index - 1];
                if (item.doctor != null) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: DoctorCard(
                      doctor: item.doctor!,
                      onTap: () => _selectItem(item),
                      onBook: () => _open(item),
                      onRoute: () => _routeTo(item),
                      routeLoading: _isRouting(item),
                      routeDisabled: _routingItem != null || _locating,
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _placeCard(
                    item,
                    onTap: () => _selectItem(item),
                    onRoute: () => _routeTo(item),
                    routeLoading: _isRouting(item),
                    routeDisabled: _routingItem != null || _locating,
                  ),
                );
              },
              childCount: items.length + 1,
            ),
          );
        },
      );

  IconData _placeIcon(String type) {
    switch (type) {
      case 'PHARMACY':
        return Icons.local_pharmacy_rounded;
      case 'LABORATORY':
        return Icons.biotech_rounded;
      case 'HOSPITAL':
        return Icons.local_hospital_rounded;
      case 'CLINIC':
        return Icons.health_and_safety_rounded;
      default:
        return Icons.medical_services_rounded;
    }
  }

  Widget _placeCard(
    _MapItem item, {
    required VoidCallback onTap,
    required VoidCallback onRoute,
    required bool routeLoading,
    required bool routeDisabled,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.citron.withAlpha(115),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  _placeIcon(_type),
                  color: AppTheme.pine,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    if (item.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${item.distanceKm.toStringAsFixed(1)} ${Strings.t('km')}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: AppTheme.teal,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 7),
                  OutlinedButton.icon(
                    onPressed: routeDisabled ? null : onRoute,
                    icon: routeLoading
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.directions_rounded, size: 16),
                    label: Text(Strings.t('route')),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _currentLocationMarker() => Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppTheme.teal.withAlpha(36),
          border: Border.all(color: Colors.white, width: 2),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.teal,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: AppTheme.pine.withAlpha(70),
                blurRadius: 8,
              ),
            ],
          ),
        ),
      );

  Widget _mapMarker(_MapItem item) {
    final selected = identical(_selectedItem, item);
    final markerColor = selected ? AppTheme.pine : AppTheme.teal;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(
          Icons.location_on_rounded,
          size: 43,
          color: markerColor,
          shadows: [
            Shadow(
              color: AppTheme.pine.withAlpha(65),
              blurRadius: 7,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        Positioned(
          top: 5,
          child: Icon(
            item.doctor == null ? _placeIcon(_type) : Icons.person_rounded,
            color: selected ? AppTheme.citron : Colors.white,
            size: 17,
          ),
        ),
      ],
    );
  }
}
