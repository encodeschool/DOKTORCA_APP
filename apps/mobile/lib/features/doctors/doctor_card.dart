import 'package:flutter/material.dart';
import '../../localization/strings.dart';
import 'doctor.dart';

class DoctorCard extends StatelessWidget {
  const DoctorCard({super.key, required this.doctor, this.onBook, this.onTap});
  final Doctor doctor;
  final VoidCallback? onBook;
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
          child: Row(children: [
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
            FilledButton(
              onPressed: onBook,
              style: FilledButton.styleFrom(minimumSize: const Size(80, 44)),
              child: Text(Strings.t('book')),
            ),
          ]),
        ),
      ),
    );
  }
}
