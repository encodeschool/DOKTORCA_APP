import 'package:flutter/material.dart';
import '../core/route_service.dart';
import '../localization/strings.dart';

class RoutePlannerCard extends StatelessWidget {
  const RoutePlannerCard({
    super.key,
    required this.destinationName,
    required this.mode,
    required this.route,
    required this.loading,
    required this.onModeChanged,
    required this.onStart,
  });

  final String destinationName;
  final TravelMode mode;
  final RoutePlan? route;
  final bool loading;
  final ValueChanged<TravelMode> onModeChanged;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final modes = <TravelMode, String>{
      TravelMode.car: 'travelModeCar',
      TravelMode.walking: 'travelModeWalking',
      TravelMode.transit: 'travelModeTransit',
      TravelMode.bicycle: 'travelModeBicycle',
    };

    return Card(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              Strings.t('routePlannerTitle'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              destinationName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 10),
            Semantics(
              label: Strings.t('travelMode'),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: modes.entries.map((entry) {
                  return ChoiceChip(
                    label: Text(Strings.t(entry.value)),
                    selected: mode == entry.key,
                    onSelected:
                        loading ? null : (_) => onModeChanged(entry.key),
                  );
                }).toList(),
              ),
            ),
            if (loading) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(Strings.t('routeLoading')),
                ],
              ),
            ] else if (route != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _Estimate(
                      label: Strings.t('estimatedTime'),
                      value:
                          '~${(route!.durationSeconds / 60).round().clamp(1, 99999)} ${Strings.t('minutes')}',
                    ),
                  ),
                  Expanded(
                    child: _Estimate(
                      label: Strings.t('routeDistance'),
                      value: '${route!.distanceKm.toStringAsFixed(1)} km',
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                Strings.t(mode == TravelMode.transit
                    ? 'transitEstimateFallback'
                    : 'routeEstimateUnavailable'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onStart,
                icon: const Icon(Icons.navigation_rounded),
                label: Text(Strings.t('startNavigation')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Estimate extends StatelessWidget {
  const _Estimate({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
