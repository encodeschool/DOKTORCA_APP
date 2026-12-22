import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../localization/strings.dart';

class _UzRegion {
  const _UzRegion({
    required this.id,
    required this.name,
    required this.points,
    required this.healthScore,
    required this.illnessRate,
    required this.happyPeople,
    required this.facilities,
    required this.clinics,
    required this.pharmacies,
    required this.doctors,
    required this.appUsers,
    required this.wristUsers,
  });

  final String id;
  final String name;
  final List<Offset> points;
  final int healthScore;
  final int illnessRate;
  final int happyPeople;
  final int facilities;
  final int clinics;
  final int pharmacies;
  final int doctors;
  final int appUsers;
  final int wristUsers;

  Path path(Size size) {
    final path = Path();
    for (var index = 0; index < points.length; index++) {
      final point =
          Offset(points[index].dx * size.width, points[index].dy * size.height);
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    return path;
  }
}

const _regions = [
  _UzRegion(
    id: 'uz-qr',
    name: 'Karakalpakstan',
    points: [
      Offset(.06, .16),
      Offset(.25, .13),
      Offset(.29, .28),
      Offset(.25, .44),
      Offset(.11, .49),
      Offset(.05, .37)
    ],
    healthScore: 68,
    illnessRate: 42,
    happyPeople: 71,
    facilities: 36,
    clinics: 12,
    pharmacies: 10,
    doctors: 65,
    appUsers: 1530,
    wristUsers: 171,
  ),
  _UzRegion(
    id: 'uz-xo',
    name: 'Khorezm',
    points: [
      Offset(.11, .49),
      Offset(.25, .44),
      Offset(.27, .57),
      Offset(.19, .63),
      Offset(.11, .57)
    ],
    healthScore: 74,
    illnessRate: 37,
    happyPeople: 76,
    facilities: 42,
    clinics: 14,
    pharmacies: 12,
    doctors: 76,
    appUsers: 1810,
    wristUsers: 205,
  ),
  _UzRegion(
    id: 'uz-nw',
    name: 'Navoi',
    points: [
      Offset(.25, .28),
      Offset(.43, .25),
      Offset(.49, .43),
      Offset(.43, .61),
      Offset(.27, .57),
      Offset(.25, .44)
    ],
    healthScore: 81,
    illnessRate: 28,
    happyPeople: 84,
    facilities: 48,
    clinics: 17,
    pharmacies: 14,
    doctors: 86,
    appUsers: 1920,
    wristUsers: 221,
  ),
  _UzRegion(
    id: 'uz-bu',
    name: 'Bukhara',
    points: [
      Offset(.27, .57),
      Offset(.43, .61),
      Offset(.46, .76),
      Offset(.36, .84),
      Offset(.24, .74),
      Offset(.19, .63)
    ],
    healthScore: 72,
    illnessRate: 39,
    happyPeople: 74,
    facilities: 53,
    clinics: 18,
    pharmacies: 15,
    doctors: 96,
    appUsers: 2180,
    wristUsers: 257,
  ),
  _UzRegion(
    id: 'uz-sa',
    name: 'Samarkand',
    points: [
      Offset(.49, .43),
      Offset(.57, .40),
      Offset(.68, .37),
      Offset(.70, .46),
      Offset(.62, .58),
      Offset(.55, .58),
      Offset(.43, .61)
    ],
    healthScore: 86,
    illnessRate: 24,
    happyPeople: 89,
    facilities: 91,
    clinics: 31,
    pharmacies: 26,
    doctors: 164,
    appUsers: 4210,
    wristUsers: 536,
  ),
  _UzRegion(
    id: 'uz-ji',
    name: 'Jizzakh',
    points: [
      Offset(.43, .25),
      Offset(.55, .24),
      Offset(.57, .40),
      Offset(.49, .43)
    ],
    healthScore: 77,
    illnessRate: 33,
    happyPeople: 79,
    facilities: 44,
    clinics: 15,
    pharmacies: 13,
    doctors: 79,
    appUsers: 1640,
    wristUsers: 188,
  ),
  _UzRegion(
    id: 'uz-si',
    name: 'Syrdarya',
    points: [
      Offset(.55, .24),
      Offset(.65, .22),
      Offset(.68, .37),
      Offset(.57, .40)
    ],
    healthScore: 83,
    illnessRate: 26,
    happyPeople: 86,
    facilities: 39,
    clinics: 13,
    pharmacies: 11,
    doctors: 70,
    appUsers: 1470,
    wristUsers: 173,
  ),
  _UzRegion(
    id: 'uz-to',
    name: 'Tashkent Region',
    points: [
      Offset(.65, .22),
      Offset(.77, .25),
      Offset(.80, .40),
      Offset(.68, .37)
    ],
    healthScore: 88,
    illnessRate: 21,
    happyPeople: 91,
    facilities: 112,
    clinics: 38,
    pharmacies: 31,
    doctors: 201,
    appUsers: 5980,
    wristUsers: 774,
  ),
  _UzRegion(
    id: 'uz-tk',
    name: 'Tashkent City',
    points: [
      Offset(.68, .37),
      Offset(.74, .35),
      Offset(.75, .44),
      Offset(.70, .46)
    ],
    healthScore: 92,
    illnessRate: 18,
    happyPeople: 93,
    facilities: 167,
    clinics: 56,
    pharmacies: 47,
    doctors: 298,
    appUsers: 8240,
    wristUsers: 1106,
  ),
  _UzRegion(
    id: 'uz-ng',
    name: 'Namangan',
    points: [
      Offset(.77, .25),
      Offset(.86, .28),
      Offset(.87, .43),
      Offset(.80, .40)
    ],
    healthScore: 79,
    illnessRate: 31,
    happyPeople: 82,
    facilities: 59,
    clinics: 20,
    pharmacies: 16,
    doctors: 106,
    appUsers: 2710,
    wristUsers: 311,
  ),
  _UzRegion(
    id: 'uz-an',
    name: 'Andijan',
    points: [
      Offset(.86, .28),
      Offset(.92, .31),
      Offset(.95, .46),
      Offset(.87, .43)
    ],
    healthScore: 84,
    illnessRate: 25,
    happyPeople: 87,
    facilities: 67,
    clinics: 24,
    pharmacies: 19,
    doctors: 121,
    appUsers: 3420,
    wristUsers: 418,
  ),
  _UzRegion(
    id: 'uz-fa',
    name: 'Fergana',
    points: [
      Offset(.80, .40),
      Offset(.87, .43),
      Offset(.95, .46),
      Offset(.90, .61),
      Offset(.81, .58),
      Offset(.75, .44)
    ],
    healthScore: 82,
    illnessRate: 27,
    happyPeople: 85,
    facilities: 78,
    clinics: 27,
    pharmacies: 22,
    doctors: 140,
    appUsers: 3850,
    wristUsers: 472,
  ),
  _UzRegion(
    id: 'uz-qa',
    name: 'Kashkadarya',
    points: [
      Offset(.43, .61),
      Offset(.55, .58),
      Offset(.62, .73),
      Offset(.57, .87),
      Offset(.46, .76)
    ],
    healthScore: 76,
    illnessRate: 35,
    happyPeople: 78,
    facilities: 62,
    clinics: 21,
    pharmacies: 17,
    doctors: 112,
    appUsers: 2860,
    wristUsers: 329,
  ),
  _UzRegion(
    id: 'uz-su',
    name: 'Surkhandarya',
    points: [
      Offset(.55, .58),
      Offset(.65, .58),
      Offset(.70, .74),
      Offset(.63, .91),
      Offset(.57, .87),
      Offset(.62, .73)
    ],
    healthScore: 73,
    illnessRate: 38,
    happyPeople: 75,
    facilities: 51,
    clinics: 17,
    pharmacies: 15,
    doctors: 92,
    appUsers: 1980,
    wristUsers: 226,
  ),
];

Color _scoreColor(int score) {
  if (score >= 82) return const Color(0xFF0C8176);
  if (score >= 72) return const Color(0xFFD5E77A);
  return const Color(0xFFB83C4A);
}

String _colorHex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

String _svgWithColors(
  String source,
  String selectedId,
  ColorScheme scheme,
) {
  final pathPattern = RegExp(r'<path([^>]*)>');
  return source.replaceAllMapped(pathPattern, (match) {
    final attributes = match.group(1)!;
    final idMatch = RegExp(r'id="([^"]+)').firstMatch(attributes);
    if (idMatch == null) return match.group(0)!;
    final id = idMatch.group(1)!;
    final region = _regions.where((item) => item.id == id).firstOrNull;
    if (region == null) return match.group(0)!;
    final isSelected = id == selectedId;
    final cleanedAttributes = attributes
        .replaceAll(RegExp(r'\s+tabindex="-1"'), '')
        .replaceAll(RegExp(r'\s+aria-checked="[^"]*"'), '');
    return '<path$cleanedAttributes fill="${_colorHex(_scoreColor(region.healthScore))}" '
        'stroke="${_colorHex(isSelected ? scheme.primary : scheme.surface)}" '
        'stroke-width="${isSelected ? 5 : 3}" tabindex="0" role="button" '
        'aria-checked="$isSelected">';
  });
}

class UzbekistanMap extends StatefulWidget {
  const UzbekistanMap({super.key});

  @override
  State<UzbekistanMap> createState() => _UzbekistanMapState();
}

class _UzbekistanMapState extends State<UzbekistanMap> {
  String _selectedId = 'uz-tk';
  late final Future<String> _svgFuture =
      rootBundle.loadString('assets/uzbekistan.svg');

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final selected = _regions.firstWhere((region) => region.id == _selectedId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(Strings.t('regionalHealthMap'), style: text.titleLarge),
        const SizedBox(height: 4),
        Text(
          Strings.t('regionalHealthIntro'),
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 892.4873 / 580.87848,
                child: FutureBuilder<String>(
                  future: _svgFuture,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final size = constraints.biggest;
                        return GestureDetector(
                          onTapDown: (details) {
                            final point = details.localPosition;
                            for (final region in _regions) {
                              if (region.path(size).contains(point)) {
                                setState(() => _selectedId = region.id);
                                break;
                              }
                            }
                          },
                          child: SvgPicture.string(
                            _svgWithColors(
                              snapshot.data!,
                              _selectedId,
                              scheme,
                            ),
                            fit: BoxFit.contain,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _MapLegend(
                    color: const Color(0xFF0C8176),
                    label: Strings.t('regionalLegendHealthy'),
                  ),
                  _MapLegend(
                    color: const Color(0xFFD5E77A),
                    label: Strings.t('regionalLegendWatch'),
                  ),
                  _MapLegend(
                    color: const Color(0xFFB83C4A),
                    label: Strings.t('regionalLegendAttention'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selected.name,
                style: text.titleMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _RegionMetric(
                      label: Strings.t('regionalHealthScore'),
                      value: '${selected.healthScore}',
                    ),
                  ),
                  Expanded(
                    child: _RegionMetric(
                      label: Strings.t('regionalClinics'),
                      value: '${selected.clinics}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _RegionMetric(
                      label: Strings.t('regionalPharmacies'),
                      value: '${selected.pharmacies}',
                    ),
                  ),
                  Expanded(
                    child: _RegionMetric(
                      label: Strings.t('regionalDoctors'),
                      value: '${selected.doctors}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _RegionMetric(
                      label: Strings.t('regionalAppUsers'),
                      value: '${selected.appUsers}',
                    ),
                  ),
                  Expanded(
                    child: _RegionMetric(
                      label: Strings.t('regionalWristUsers'),
                      value: '${selected.wristUsers}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                Strings.t('regionalHealthDetails'),
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MapLegend extends StatelessWidget {
  const _MapLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 5),
        Text(label, style: text.labelSmall),
      ],
    );
  }
}

class _RegionMetric extends StatelessWidget {
  const _RegionMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 3),
        Text(value, style: text.titleSmall),
      ],
    );
  }
}
