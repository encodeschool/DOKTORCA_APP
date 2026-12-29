import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/route_service.dart';
import '../../localization/strings.dart';
import '../../widgets/glass_surface.dart';
import '../../widgets/route_planner_card.dart';

class PharmacyOffersSheet extends StatefulWidget {
  const PharmacyOffersSheet({super.key, required this.medicine});

  final String medicine;

  @override
  State<PharmacyOffersSheet> createState() => _PharmacyOffersSheetState();
}

class _PharmacyOffersSheetState extends State<PharmacyOffersSheet> {
  final _api = ApiClient.instance;
  final _mapController = MapController();
  List<_PharmacyOffer> _offers = const [];
  Position? _position;
  List<LatLng> _route = const [];
  RoutePlan? _routePlan;
  LatLng? _routeOrigin;
  LatLng? _routeDestination;
  _PharmacyOffer? _routeTarget;
  TravelMode _travelMode = TravelMode.car;
  String? _routingOfferKey;
  String? _error;
  String? _locationMessage;
  bool _loading = true;
  bool _locating = false;
  bool _geocoding = false;
  bool _sortNearest = false;
  bool _mapReady = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Position?> _getPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _locationMessage = Strings.t('pharmacyLocationUnavailable');
        return null;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _locationMessage = Strings.t('pharmacyLocationUnavailable');
        return null;
      }
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
        timeLimit: const Duration(seconds: 8),
      );
    } on Exception {
      _locationMessage = Strings.t('pharmacyLocationUnavailable');
      return null;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _locationMessage = null;
      _route = const [];
      _routePlan = null;
      _routeOrigin = null;
      _routeDestination = null;
      _routeTarget = null;
      _mapReady = false;
    });
    try {
      final position = await _getPosition();
      if (!mounted) return;
      _position = position;
      _sortNearest = position != null;

      final response = await _api.pharmacyCatalog(
        widget.medicine,
        latitude: position?.latitude,
        longitude: position?.longitude,
        limit: 60,
      ) as List;
      if (!mounted) return;

      final offers = response
          .map((value) =>
              _PharmacyOffer.fromJson(Map<String, dynamic>.from(value as Map)))
          .toList();
      setState(() {
        _offers = _withDistances(offers, position);
        _loading = false;
        _geocoding = true;
      });

      for (var index = 0; index < offers.length && index < 12; index++) {
        final offer = offers[index];
        if (offer.isReferencePrice) continue;
        if (offer.latitude != null && offer.longitude != null) continue;
        if ((offer.address ?? '').isEmpty && (offer.city ?? '').isEmpty) {
          continue;
        }
        try {
          final result = await _api.geocode(_destination(offer));
          if (!mounted) return;
          if (result is List && result.isNotEmpty) {
            final first = Map<String, dynamic>.from(result.first as Map);
            final latitude = (first['latitude'] as num?)?.toDouble();
            final longitude = (first['longitude'] as num?)?.toDouble();
            if (latitude != null && longitude != null) {
              setState(() {
                _offers = _offers
                    .map((item) =>
                        item.sourceProductId == offer.sourceProductId &&
                                item.pharmacyName == offer.pharmacyName
                            ? item.withLocation(
                                latitude,
                                longitude,
                                position == null
                                    ? null
                                    : _distanceKm(
                                        position.latitude,
                                        position.longitude,
                                        latitude,
                                        longitude))
                            : item)
                    .toList();
              });
            }
          }
        } on ApiException {
          if (mounted) {
            setState(() => _locationMessage = Strings.t('pharmacyMapPartial'));
          }
        }
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = Strings.t('requestFailed'));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _geocoding = false;
        });
      }
    }
  }

  Future<void> _refreshLocation() async {
    setState(() {
      _locating = true;
      _locationMessage = null;
    });
    final position = await _getPosition();
    if (!mounted) return;
    setState(() {
      _position = position;
      _sortNearest = position != null;
      _offers = _withDistances(_offers, position);
      _route = const [];
      _routePlan = null;
      _routeOrigin = null;
      _routeDestination = null;
      _routeTarget = null;
      _locating = false;
    });
  }

  List<_PharmacyOffer> _withDistances(
      List<_PharmacyOffer> offers, Position? position) {
    if (position == null) return offers;
    return offers.map((offer) {
      if (offer.latitude == null || offer.longitude == null) return offer;
      return offer.withLocation(
        offer.latitude!,
        offer.longitude!,
        _distanceKm(position.latitude, position.longitude, offer.latitude!,
            offer.longitude!),
      );
    }).toList();
  }

  double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  String _destination(_PharmacyOffer offer) => [
        offer.pharmacyName,
        offer.address,
        offer.city,
        'Uzbekistan',
      ].whereType<String>().where((value) => value.isNotEmpty).join(', ');

  List<_PharmacyOffer> get _sortedOffers {
    final values = [..._offers];
    values.sort((a, b) {
      if (_sortNearest && _position != null) {
        final distanceA = a.distanceKm ?? double.infinity;
        final distanceB = b.distanceKm ?? double.infinity;
        if (distanceA != distanceB) return distanceA.compareTo(distanceB);
      }
      return a.price.compareTo(b.price);
    });
    return values;
  }

  _PharmacyOffer? get _cheapest {
    final pharmacyOffers = _offers.where((offer) => !offer.isReferencePrice);
    if (pharmacyOffers.isEmpty) return null;
    return pharmacyOffers.reduce((a, b) => a.price <= b.price ? a : b);
  }

  _PharmacyOffer? get _closest {
    if (_position == null) return null;
    final located = _offers
        .where((offer) => !offer.isReferencePrice && offer.distanceKm != null);
    if (located.isEmpty) return null;
    return located.reduce((a, b) => a.distanceKm! <= b.distanceKm! ? a : b);
  }

  Future<void> _openDirections(_PharmacyOffer offer, bool yandex) async {
    final destination = offer.latitude != null && offer.longitude != null
        ? '${offer.latitude},${offer.longitude}'
        : _destination(offer);
    final uri = yandex
        ? Uri.https('yandex.com', '/maps/', {
            'rtext': '~$destination',
            'rtt': 'auto',
          })
        : Uri.https('www.google.com', '/maps/dir/', {
            'api': '1',
            'destination': destination,
          });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('mapOpenFailed'))),
        );
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('mapOpenFailed'))),
        );
      }
    }
  }

  String _offerKey(_PharmacyOffer offer) =>
      '${offer.sourceProductId}-${offer.pharmacyName}';

  Future<void> _routeToOffer(
    _PharmacyOffer offer, {
    TravelMode mode = TravelMode.car,
  }) async {
    if (_routingOfferKey != null) return;
    final isCurrentTarget = _routeTarget != null &&
        _routeDestination != null &&
        _offerKey(_routeTarget!) == _offerKey(offer);
    setState(() {
      _routingOfferKey = _offerKey(offer);
      _route = const [];
      _routePlan = null;
      if (!isCurrentTarget) {
        _routeOrigin = null;
        _routeDestination = null;
        _routeTarget = null;
      }
      _travelMode = mode;
    });

    Position? position = _position;
    try {
      if (position == null &&
          mode != TravelMode.transit &&
          _locationMessage == null) {
        position = await _getPosition();
      }

      var destination = offer.latitude != null && offer.longitude != null
          ? LatLng(offer.latitude!, offer.longitude!)
          : null;
      if (destination == null) {
        final result = await _api.geocode(_destination(offer));
        if (!mounted) return;
        if (result is List && result.isNotEmpty) {
          final first = Map<String, dynamic>.from(result.first as Map);
          final latitude = (first['latitude'] as num?)?.toDouble();
          final longitude = (first['longitude'] as num?)?.toDouble();
          if (latitude != null && longitude != null) {
            destination = LatLng(latitude, longitude);
            final locatedOffer = offer.withLocation(
              latitude,
              longitude,
              position == null
                  ? null
                  : _distanceKm(position.latitude, position.longitude, latitude,
                      longitude),
            );
            setState(() {
              if (position != null) _position = position;
              _routeTarget = locatedOffer;
              _offers = _offers
                  .map((item) =>
                      _offerKey(item) == _offerKey(offer) ? locatedOffer : item)
                  .toList();
            });
          }
        }
      }
      if (destination == null) {
        throw const FormatException('Could not locate this pharmacy.');
      }

      final origin = position == null
          ? null
          : LatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() {
        if (position != null) _position = position;
        _routeOrigin = origin;
        _routeDestination = destination;
        _routeTarget ??= offer;
      });
      if (origin != null) {
        final plan = await RouteService.route(
          origin,
          destination,
          mode: mode,
        );
        if (!mounted) return;
        setState(() {
          _routePlan = plan;
          _route = plan?.points ?? const [];
        });
        if (_mapReady && plan != null) {
          _mapController.fitCamera(
            CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(plan.points),
              padding: const EdgeInsets.all(36),
            ),
          );
        }
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('routeFailed'))),
        );
      }
    } finally {
      if (mounted) setState(() => _routingOfferKey = null);
    }
  }

  Future<void> _startRoute() async {
    final destination = _routeDestination;
    if (destination == null) return;
    final uri = RouteService.navigationUri(
      _routeOrigin,
      destination,
      _travelMode,
    );
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('mapOpenFailed'))),
        );
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('mapOpenFailed'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final offers =
        _sortedOffers.where((offer) => !offer.isReferencePrice).toList();
    final referencePrices = _offers
        .where((offer) => offer.isReferencePrice)
        .toList()
      ..sort((a, b) => a.price.compareTo(b.price));
    final located = offers
        .where((offer) => offer.latitude != null && offer.longitude != null)
        .toList();
    final canSortByDistance =
        _position != null && offers.any((offer) => offer.distanceKm != null);
    final center = _closest ?? (located.isNotEmpty ? located.first : null);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .88,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(Strings.t('pharmacyAvailability'),
                            style: text.labelMedium?.copyWith(
                                color: scheme.primary,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(widget.medicine,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: Strings.t('close'),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(Strings.t('pharmacyAvailabilityNote'),
                  style:
                      text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
              if (_locationMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_locationMessage!,
                      style: text.bodySmall?.copyWith(color: scheme.error)),
                ),
              if (offers.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      label: Text(Strings.t('lowestPrice')),
                      selected: !_sortNearest || !canSortByDistance,
                      onSelected: (_) => setState(() => _sortNearest = false),
                    ),
                    ChoiceChip(
                      label: Text(Strings.t('nearestPharmacy')),
                      selected: _sortNearest && canSortByDistance,
                      onSelected: !canSortByDistance
                          ? null
                          : (_) => setState(() => _sortNearest = true),
                    ),
                    TextButton.icon(
                      onPressed: _locating ? null : _refreshLocation,
                      icon: _locating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.my_location_rounded, size: 17),
                      label: Text(Strings.t('useMyLocation')),
                    ),
                  ],
                ),
              if (_loading || _geocoding)
                const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 10),
              Expanded(
                child: _loading
                    ? Center(child: Text(Strings.t('pharmacyOffersLoading')))
                    : _error != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!,
                                    textAlign: TextAlign.center,
                                    style: text.bodyMedium
                                        ?.copyWith(color: scheme.error)),
                                const SizedBox(height: 10),
                                FilledButton(
                                    onPressed: _load,
                                    child: Text(Strings.t('retry'))),
                              ],
                            ),
                          )
                        : offers.isEmpty && referencePrices.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        Strings.t('noPharmacyOffers'),
                                        textAlign: TextAlign.center,
                                        style: text.titleSmall,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        Strings.t(
                                            'pharmacyCatalogCoverageNote'),
                                        textAlign: TextAlign.center,
                                        style: text.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : ListView(
                                children: [
                                  if (referencePrices.isNotEmpty) ...[
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 5),
                                      child: Text(
                                        Strings.t('publicStartingPrices'),
                                        style: text.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                        Strings.t('publicStartingPriceNote'),
                                        style: text.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant),
                                      ),
                                    ),
                                    for (final reference in referencePrices)
                                      _offerTile(
                                        reference,
                                        isCheapest: false,
                                        isClosest: false,
                                      ),
                                  ],
                                  if (offers.isNotEmpty &&
                                      located.isNotEmpty &&
                                      center != null)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: SizedBox(
                                        height: 230,
                                        child: FlutterMap(
                                          mapController: _mapController,
                                          options: MapOptions(
                                            initialCenter: LatLng(
                                                center.latitude!,
                                                center.longitude!),
                                            initialZoom: 12,
                                            onMapReady: () => _mapReady = true,
                                          ),
                                          children: [
                                            TileLayer(
                                              urlTemplate:
                                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                              userAgentPackageName:
                                                  'uz.salomat.health',
                                            ),
                                            if (_route.length > 1)
                                              PolylineLayer(
                                                polylines: [
                                                  Polyline(
                                                    points: _route,
                                                    strokeWidth: 5,
                                                    color: scheme.primary,
                                                  ),
                                                ],
                                              ),
                                            MarkerLayer(
                                              markers: [
                                                if (_position != null)
                                                  Marker(
                                                    point: LatLng(
                                                        _position!.latitude,
                                                        _position!.longitude),
                                                    width: 34,
                                                    height: 34,
                                                    child: Container(
                                                      decoration: BoxDecoration(
                                                        shape: BoxShape.circle,
                                                        color: scheme.primary
                                                            .withAlpha(36),
                                                        border: Border.all(
                                                          color: Colors.white,
                                                          width: 2,
                                                        ),
                                                      ),
                                                      alignment:
                                                          Alignment.center,
                                                      child: Container(
                                                        width: 13,
                                                        height: 13,
                                                        decoration:
                                                            BoxDecoration(
                                                          shape:
                                                              BoxShape.circle,
                                                          color: scheme.primary,
                                                          border: Border.all(
                                                            color: Colors.white,
                                                            width: 2,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                for (final offer in located)
                                                  Marker(
                                                    point: LatLng(
                                                        offer.latitude!,
                                                        offer.longitude!),
                                                    width: 42,
                                                    height: 46,
                                                    child: Tooltip(
                                                      message:
                                                          '${offer.pharmacyName} · ${_formatPrice(offer.price)}',
                                                      child: Icon(
                                                        Icons
                                                            .local_pharmacy_rounded,
                                                        size: _closest == offer
                                                            ? 38
                                                            : 32,
                                                        color: _closest == offer
                                                            ? scheme.tertiary
                                                            : scheme.primary,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SimpleAttributionWidget(
                                              source: Text(
                                                  '© OpenStreetMap contributors'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  else if (offers.isNotEmpty)
                                    GlassSurface(
                                      padding: const EdgeInsets.all(14),
                                      child: Row(
                                        children: [
                                          Icon(Icons.map_outlined,
                                              color: scheme.primary),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                                Strings.t(
                                                    'pharmacyMapSearchFallback'),
                                                style: text.bodySmall),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (_routeTarget != null &&
                                      _routeDestination != null) ...[
                                    const SizedBox(height: 10),
                                    RoutePlannerCard(
                                      destinationName:
                                          _routeTarget!.pharmacyName,
                                      mode: _travelMode,
                                      route: _routePlan,
                                      loading: _routingOfferKey ==
                                          _offerKey(_routeTarget!),
                                      onModeChanged: (mode) => _routeToOffer(
                                        _routeTarget!,
                                        mode: mode,
                                      ),
                                      onStart: _startRoute,
                                    ),
                                  ],
                                  if (offers.isNotEmpty) ...[
                                    const SizedBox(height: 10),
                                    for (final offer in offers)
                                      _offerTile(
                                        offer,
                                        isCheapest: _cheapest == offer,
                                        isClosest: _closest == offer,
                                      ),
                                  ],
                                ],
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _offerTile(_PharmacyOffer offer,
      {required bool isCheapest, required bool isClosest}) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    if (offer.isReferencePrice) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: GlassSurface(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${Strings.t('fromPrice')} ${_formatPrice(offer.price)}',
                  style: text.titleMedium?.copyWith(
                      color: scheme.primary, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(offer.productName,
                  style:
                      text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text(
                  '${Strings.t('updated')}: ${_formatUpdated(offer.lastSeenAt)}',
                  style: text.labelSmall
                      ?.copyWith(color: scheme.onSurfaceVariant)),
              TextButton.icon(
                onPressed: () => _openOsonProduct(offer),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(Strings.t('viewOnOsonApteka')),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(_formatPrice(offer.price),
                    style: text.titleMedium?.copyWith(
                        color: scheme.primary, fontWeight: FontWeight.w800)),
                if (isCheapest)
                  _offerBadge(Strings.t('lowestPrice'), scheme.tertiary),
                if (isClosest)
                  _offerBadge(
                      '${offer.distanceKm!.toStringAsFixed(1)} km · ${Strings.t('nearestPharmacy')}',
                      scheme.primary),
              ],
            ),
            const SizedBox(height: 5),
            Text(offer.pharmacyName,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              [offer.address, offer.city]
                  .whereType<String>()
                  .where((value) => value.isNotEmpty)
                  .join(', ')
                  .ifEmpty(Strings.t('addressUnavailable')),
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (offer.openingHours?.isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${Strings.t('openingHours')}: ${offer.openingHours}',
                  style:
                      text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openDirections(offer, false),
                  icon: const Icon(Icons.directions_rounded, size: 17),
                  label: const Text('Google Maps'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openDirections(offer, true),
                  icon: const Icon(Icons.directions_rounded, size: 17),
                  label: const Text('Yandex Maps'),
                ),
                OutlinedButton.icon(
                  onPressed: _routingOfferKey == null
                      ? () => _routeToOffer(offer)
                      : null,
                  icon: _routingOfferKey == _offerKey(offer)
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.directions_rounded, size: 17),
                  label: Text(Strings.t('route')),
                ),
              ],
            ),
            Text(
              '${Strings.t('updated')}: ${_formatUpdated(offer.lastSeenAt)}',
              style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openOsonProduct(_PharmacyOffer offer) async {
    final uri = Uri.tryParse(offer.productUrl);
    if (uri == null) return;
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('mapOpenFailed'))),
        );
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('mapOpenFailed'))),
        );
      }
    }
  }

  Widget _offerBadge(String label, Color color) => DecoratedBox(
        decoration: BoxDecoration(
          color: color.withAlpha(24),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  )),
        ),
      );

  String _formatPrice(double price) =>
      '${price.toStringAsFixed(price == price.roundToDouble() ? 0 : 2)} UZS';

  String _formatUpdated(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return MaterialLocalizations.of(context).formatShortDate(parsed.toLocal());
  }
}

class _PharmacyOffer {
  const _PharmacyOffer({
    required this.sourceProductId,
    required this.productName,
    required this.productUrl,
    required this.pharmacyName,
    required this.priceType,
    required this.price,
    required this.lastSeenAt,
    this.address,
    this.city,
    this.openingHours,
    this.latitude,
    this.longitude,
    this.distanceKm,
  });

  final String sourceProductId;
  final String productName;
  final String productUrl;
  final String pharmacyName;
  final String priceType;
  final double price;
  final String lastSeenAt;
  final String? address;
  final String? city;
  final String? openingHours;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;

  bool get isReferencePrice => priceType == 'PUBLIC_STARTING_PRICE';

  factory _PharmacyOffer.fromJson(Map<String, dynamic> json) => _PharmacyOffer(
        sourceProductId: json['sourceProductId'] as String? ?? '',
        productName: json['name'] as String? ?? '',
        productUrl: json['productUrl'] as String? ?? '',
        pharmacyName: json['pharmacyName'] as String? ?? '',
        priceType: json['priceType'] as String? ?? 'PHARMACY_OFFER',
        price: (json['price'] as num).toDouble(),
        lastSeenAt: json['lastSeenAt'] as String? ?? '',
        address: json['pharmacyAddress'] as String?,
        city: json['pharmacyCity'] as String?,
        openingHours: json['openingHours'] as String?,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      );

  _PharmacyOffer withLocation(
      double latitude, double longitude, double? distanceKm) {
    return _PharmacyOffer(
      sourceProductId: sourceProductId,
      productName: productName,
      productUrl: productUrl,
      pharmacyName: pharmacyName,
      priceType: priceType,
      price: price,
      lastSeenAt: lastSeenAt,
      address: address,
      city: city,
      openingHours: openingHours,
      latitude: latitude,
      longitude: longitude,
      distanceKm: distanceKm,
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
