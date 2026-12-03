import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../localization/strings.dart';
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
      _load();
    });
    _moveCamera(center);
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
      _load();
    });
  }

  void _selectItem(_MapItem item) {
    setState(() => _selectedItem = item);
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
    return Material(
      color: scheme.surface.withAlpha(245),
      elevation: 5,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: Strings.t('zoomIn'),
            onPressed: () => _zoomBy(1),
            icon: const Icon(Icons.add),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          IconButton(
            tooltip: Strings.t('zoomOut'),
            onPressed: () => _zoomBy(-1),
            icon: const Icon(Icons.remove),
            constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          ),
          if (showNorthReset) ...[
            Divider(height: 1, color: scheme.outlineVariant),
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
    final scheme = Theme.of(context).colorScheme;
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
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _center,
                        width: 20,
                        height: 20,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: scheme.primary,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(55),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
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
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Material(
                    elevation: 5,
                    shadowColor: Colors.black.withAlpha(35),
                    color: scheme.surface,
                    shape: const CircleBorder(),
                    child: Builder(
                      builder: (scaffoldContext) => IconButton(
                        tooltip: Strings.t('menu'),
                        onPressed: () =>
                            Scaffold.of(scaffoldContext).openDrawer(),
                        icon: const Icon(Icons.menu_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Material(
                      elevation: 5,
                      shadowColor: Colors.black.withAlpha(35),
                      borderRadius: BorderRadius.circular(16),
                      color: scheme.surface,
                      child: TextField(
                        controller: _city,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _searchCity(),
                        decoration: InputDecoration(
                          hintText: Strings.t('searchCity'),
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searching
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                )
                              : IconButton(
                                  tooltip: Strings.t('search'),
                                  onPressed: _searchCity,
                                  icon: const Icon(Icons.arrow_forward),
                                ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Material(
                    elevation: 5,
                    shadowColor: Colors.black.withAlpha(35),
                    color: scheme.surface,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: Strings.t('currentLocation'),
                      onPressed: _locating ? null : _locate,
                      icon: _locating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location),
                    ),
                  ),
                ],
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
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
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
          _resultsSliver(),
          const SliverToBoxAdapter(child: SizedBox(height: 22)),
        ],
      ),
    );
  }

  Widget _drawerHeader() {
    final title =
        _type == 'DOCTORS' ? Strings.t('nearby') : Strings.t('nearbyPlaces');
    return Column(
      children: [
        const SizedBox(height: 10),
        Container(
          width: 38,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.outlineVariant,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
        if (!widget.isSignedIn)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 14, 0),
            child: Row(
              children: [
                Icon(
                  Icons.explore_outlined,
                  size: 19,
                  color: Theme.of(context).colorScheme.primary,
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
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: _openFilters,
                icon: const Icon(Icons.tune, size: 19),
                label: Text(Strings.t('filters')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _categoryFilters() => SizedBox(
        height: 48,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final type in _types)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(Strings.t(_typeLabels[type]!)),
                  selected: _type == type,
                  onSelected: (_) => _selectType(type),
                  showCheckmark: false,
                ),
              ),
          ],
        ),
      );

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
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Card(
        child: ListTile(
          leading:
              const CircleAvatar(child: Icon(Icons.local_hospital_outlined)),
          title: Text(item.title),
          subtitle: Text(item.subtitle),
          trailing: Text(
            '${item.distanceKm.toStringAsFixed(1)} ${Strings.t('km')}',
          ),
        ),
      ),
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
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Card(
                    child: ListTile(
                      onTap: () => _selectItem(item),
                      leading: CircleAvatar(
                        backgroundColor:
                            Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(_placeIcon(_type)),
                      ),
                      title: Text(item.title),
                      subtitle: Text(item.subtitle),
                      trailing: Text(
                        '${item.distanceKm.toStringAsFixed(1)} ${Strings.t('km')}',
                      ),
                    ),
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
        return Icons.local_pharmacy_outlined;
      case 'LABORATORY':
        return Icons.science_outlined;
      case 'HOSPITAL':
        return Icons.local_hospital_outlined;
      default:
        return Icons.medical_services_outlined;
    }
  }

  Widget _mapMarker(_MapItem item) {
    final scheme = Theme.of(context).colorScheme;
    final selected = identical(_selectedItem, item);
    final color = selected ? scheme.primary : scheme.surface;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: scheme.primary, width: 2),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(55), blurRadius: 8),
        ],
      ),
      child: Icon(
        item.doctor == null ? _placeIcon(_type) : Icons.medical_services,
        color: selected ? scheme.onPrimary : scheme.primary,
        size: 21,
      ),
    );
  }
}
