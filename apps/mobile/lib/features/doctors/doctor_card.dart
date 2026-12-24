import 'package:flutter/material.dart';
import '../../localization/strings.dart';
import 'doctor.dart';

class DoctorCard extends StatelessWidget {
  const DoctorCard({
    super.key,
    required this.doctor,
    this.onBook,
    this.onRoute,
    this.routeLoading = false,
    this.routeDisabled = false,
    this.onTap,
  });
  final Doctor doctor;
  final VoidCallback? onBook;
  final VoidCallback? onRoute;
  final bool routeLoading;
  final bool routeDisabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.secondaryContainer.withAlpha(90),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(children: [
                CircleAvatar(
                    radius: 28,
                    backgroundColor: scheme.primaryContainer,
                    child: const Icon(Icons.person)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(doctor.fullName,
                            style: Theme.of(context).textTheme.titleMedium),
                        Text('${doctor.specialization} · ${doctor.clinicName}'),
                        const SizedBox(height: 4),
                        Text(
                            '⭐ ${doctor.rating}   ${doctor.distanceKm.toStringAsFixed(1)} ${Strings.t('km')}'),
                      ]),
                ),
              ]),
              if (onRoute != null || onBook != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      if (onRoute != null)
                        OutlinedButton.icon(
                          onPressed: routeDisabled ? null : onRoute,
                          icon: routeLoading
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.directions_rounded, size: 17),
                          label: Text(Strings.t('route')),
                        ),
                      if (onBook != null)
                        FilledButton(
                          onPressed: onBook,
                          style: FilledButton.styleFrom(
                              minimumSize: const Size(80, 44)),
                          child: Text(Strings.t('book')),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
