import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';

/// Doctor profile, reviews, free time slots and booking.
class DoctorDetailScreen extends StatefulWidget {
  const DoctorDetailScreen({
    super.key,
    required this.doctorId,
    required this.isSignedIn,
    required this.onRequestSignIn,
  });
  final int doctorId;
  final bool isSignedIn;
  final Future<bool> Function() onRequestSignIn;
  @override
  State<DoctorDetailScreen> createState() => _DoctorDetailScreenState();
}

class _DoctorDetailScreenState extends State<DoctorDetailScreen> {
  final _api = ApiClient.instance;
  late Future<Map<String, dynamic>> _doctor;
  Future<List<dynamic>>? _slots;
  DateTime _day = DateTime.now();
  String _type = 'IN_PERSON';
  bool _openingBooking = false;
  late bool _isSignedIn;

  @override
  void initState() {
    super.initState();
    _isSignedIn = widget.isSignedIn;
    _doctor = _loadDoctor();
    _loadSlots();
  }

  @override
  void didUpdateWidget(covariant DoctorDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSignedIn) _isSignedIn = true;
  }

  Future<bool> _ensureSignIn() async {
    if (_isSignedIn || widget.isSignedIn) {
      _isSignedIn = true;
      return true;
    }
    final signedIn = await widget.onRequestSignIn();
    if (signedIn && mounted) setState(() => _isSignedIn = true);
    return signedIn;
  }

  Future<Map<String, dynamic>> _loadDoctor() async {
    final doctor =
        await _api.get('/doctors/${widget.doctorId}') as Map<String, dynamic>;
    doctor['reviews'] = await _api.get('/doctors/${widget.doctorId}/reviews');
    return doctor;
  }

  void _reloadDoctor() {
    if (!mounted) return;
    setState(() {
      _doctor = _loadDoctor();
    });
  }

  void _loadSlots() {
    final date = _day.toIso8601String().substring(0, 10);
    _slots = _api.get('/doctors/${widget.doctorId}/slots',
        query: {'date': date}).then((v) => v as List);
  }

  Future<void> _book(String startsAt, Map<String, dynamic> doctor) async {
    setState(() => _openingBooking = true);
    List<dynamic> familyMembers;
    try {
      if (!await _ensureSignIn()) return;
      familyMembers = await _api.get('/family') as List;
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
      return;
    } finally {
      if (mounted) setState(() => _openingBooking = false);
    }
    if (!mounted) return;
    final booked = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _BookingFlowSheet(
        doctor: doctor,
        familyMembers: familyMembers,
        startsAt: startsAt,
        type: _type,
        onConfirm: (memberId) async {
          try {
            await _api.post('/appointments', body: {
              'doctorId': widget.doctorId,
              'startsAt': startsAt,
              'type': _type,
              if (memberId != null) 'memberId': memberId,
            });
          } on ApiException {
            if (mounted) setState(_loadSlots);
            rethrow;
          }
        },
      ),
    );
    if (booked == true && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(Strings.t('booked'))));
      Navigator.pop(context);
    }
  }

  /// Gives this doctor access to the patient's timeline and prescriptions for 30 days.
  Future<void> _share() async {
    if (!await _ensureSignIn()) return;
    try {
      await _api.post('/consents', body: {
        'doctorId': widget.doctorId,
        'scopes': ['TIMELINE', 'PRESCRIPTIONS'],
        'days': 30
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(Strings.t('shared'))));
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      body: AsyncView<Map<String, dynamic>>(
        future: _doctor,
        onRetry: _reloadDoctor,
        builder: (context, d) => ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
          children: [
            _doctorHero(d),
            const SizedBox(height: 24),
            Text(
              Strings.t('bookingType'),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                    value: 'IN_PERSON', label: Text(Strings.t('inPerson'))),
                if (d['onlineAvailable'] == true)
                  ButtonSegment(
                      value: 'ONLINE', label: Text(Strings.t('online'))),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() => _type = s.first),
            ),
            const SizedBox(height: 22),
            Text(
              Strings.t('chooseDate'),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 58,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (var i = 0; i < 7; i++)
                    _dayChip(DateTime.now().add(Duration(days: i))),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              Strings.t('chooseTime'),
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            _timeSlots(d),
            if (_openingBooking)
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: LinearProgressIndicator(),
              ),
            const SizedBox(height: 18),
            _frostedPanel(
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: theme.colorScheme.primary.withAlpha(22),
                    foregroundColor: theme.colorScheme.primary,
                    child: const Icon(Icons.verified_user_outlined),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      Strings.t('shareRecords'),
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: Strings.t('shareRecords'),
                    onPressed: _share,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            const SizedBox(height: 26),
            Text(
              Strings.t('reviews'),
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final review in d['reviews'] as List)
              _reviewTile(review as Map<String, dynamic>),
          ],
        ),
      ),
    );
  }

  Widget _doctorHero(Map<String, dynamic> doctor) {
    final name = doctor['fullName'] as String;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.pine, AppTheme.teal.withAlpha(225)],
                ),
              ),
            ),
          ),
          Positioned(
            top: -54,
            right: -34,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.citron.withAlpha(35),
              ),
            ),
          ),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(42),
                border: Border.all(color: Colors.white.withAlpha(100)),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CircleAvatar(
                        radius: 32,
                        backgroundColor: AppTheme.citron,
                        foregroundColor: AppTheme.pine,
                        child: Icon(
                          Icons.medical_services_outlined,
                          size: 29,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              doctor['specialization'] as String,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(
                                    color: Colors.white.withAlpha(225),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    doctor['clinicName'] as String,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withAlpha(220),
                        ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _heroTag(
                        Icons.star_rounded,
                        '${doctor['rating']} (${doctor['reviewsCount']})',
                      ),
                      _heroTag(
                        Icons.workspace_premium_outlined,
                        '${doctor['experienceYears']} y',
                      ),
                      _heroTag(
                        Icons.payments_outlined,
                        '${doctor['consultationPrice']} UZS',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroTag(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(38),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withAlpha(74)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppTheme.citron),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }

  Widget _timeSlots(Map<String, dynamic> doctor) {
    return FutureBuilder<List<dynamic>>(
      future: _slots,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _frostedPanel(
            child: const SizedBox(
              height: 54,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snapshot.hasError) {
          return _frostedPanel(
            child: Row(
              children: [
                Expanded(child: Text('${snapshot.error}')),
                TextButton.icon(
                  onPressed: () => setState(_loadSlots),
                  icon: const Icon(Icons.refresh),
                  label: Text(Strings.t('retry')),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
          );
        }

        final slots = snapshot.data ?? const <dynamic>[];
        if (slots.isEmpty) {
          return _frostedPanel(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(child: Text(Strings.t('noSlots'))),
            ),
          );
        }

        return _frostedPanel(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final slot in slots)
                ActionChip(
                  label: Text(_hhmm(slot as String)),
                  onPressed: _openingBooking ? null : () => _book(slot, doctor),
                  backgroundColor:
                      Theme.of(context).colorScheme.surface.withAlpha(190),
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.primary.withAlpha(48),
                  ),
                ),
            ],
          ),
          padding: const EdgeInsets.all(14),
        );
      },
    );
  }

  Widget _frostedPanel({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(14),
  }) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: scheme.surface.withAlpha(225),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: scheme.outlineVariant.withAlpha(170)),
            boxShadow: [
              BoxShadow(
                color: AppTheme.pine.withAlpha(14),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _reviewTile(Map<String, dynamic> review) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.star_rounded, color: AppTheme.teal),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('★' * (review['rating'] as int)),
                  if (review['comment'] != null &&
                      (review['comment'] as String).isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(review['comment'] as String),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayChip(DateTime day) {
    final selected = day.day == _day.day && day.month == _day.month;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text('${day.day}.${day.month}'),
        selected: selected,
        onSelected: (_) => setState(() {
          _day = day;
          _loadSlots();
        }),
      ),
    );
  }

  String _hhmm(String iso) {
    final t = DateTime.parse(iso).toLocal();
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }
}

class _BookingFlowSheet extends StatefulWidget {
  const _BookingFlowSheet({
    required this.doctor,
    required this.familyMembers,
    required this.startsAt,
    required this.type,
    required this.onConfirm,
  });

  final Map<String, dynamic> doctor;
  final List<dynamic> familyMembers;
  final String startsAt;
  final String type;
  final Future<void> Function(String? memberId) onConfirm;

  @override
  State<_BookingFlowSheet> createState() => _BookingFlowSheetState();
}

class _BookingFlowSheetState extends State<_BookingFlowSheet> {
  int _step = 0;
  String? _memberId;
  String? _error;
  bool _saving = false;

  String get _patientName {
    for (final value in widget.familyMembers) {
      final member = value as Map<String, dynamic>;
      if (member['id']?.toString() == _memberId) {
        return member['fullName'] as String;
      }
    }
    return Strings.t('myself');
  }

  Future<void> _confirm() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onConfirm(_memberId);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final memberOptions = widget.familyMembers
        .where((value) => (value as Map<String, dynamic>)['relation'] != 'SELF')
        .toList();
    final when = DateTime.parse(widget.startsAt).toLocal();
    final dateTime =
        '${when.day}.${when.month}.${when.year}  ${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.84,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Strings.t('bookingStep')} ${_step + 1} ${Strings.t('of')} 2',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: (_step + 1) / 2),
                const SizedBox(height: 18),
                Text(
                  Strings.t(_step == 0 ? 'selectPatient' : 'reviewBooking'),
                  style: theme.textTheme.headlineSmall,
                ),
                if (_step == 0) ...[
                  const SizedBox(height: 4),
                  Text(Strings.t('selectPatientHint')),
                  const SizedBox(height: 12),
                  RadioGroup<String?>(
                    groupValue: _memberId,
                    onChanged: (value) => setState(() => _memberId = value),
                    child: Column(
                      children: [
                        RadioListTile<String?>(
                          contentPadding: EdgeInsets.zero,
                          value: null,
                          title: Text(Strings.t('myself')),
                          secondary: const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                        ),
                        for (final value in memberOptions)
                          _memberTile(value as Map<String, dynamic>),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  _summaryRow(
                    Icons.person_outline,
                    Strings.t('appointmentFor'),
                    _patientName,
                  ),
                  _summaryRow(
                    Icons.medical_services_outlined,
                    Strings.t('bookingDoctor'),
                    widget.doctor['fullName'].toString(),
                  ),
                  _summaryRow(
                    Icons.schedule,
                    Strings.t('bookingTime'),
                    dateTime,
                  ),
                  _summaryRow(
                    Icons.event_available_outlined,
                    Strings.t('bookingType'),
                    Strings.t(widget.type == 'ONLINE' ? 'online' : 'inPerson'),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (_step == 1)
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                  _step = 0;
                                  _error = null;
                                }),
                        child: Text(Strings.t('back')),
                      )
                    else
                      TextButton(
                        onPressed:
                            _saving ? null : () => Navigator.pop(context),
                        child: Text(Strings.t('cancel')),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _saving
                          ? null
                          : _step == 0
                              ? () => setState(() => _step = 1)
                              : _confirm,
                      child: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(Strings.t(
                              _step == 0 ? 'continue' : 'confirmBooking',
                            )),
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

  Widget _memberTile(Map<String, dynamic> member) {
    final memberId = member['id'].toString();
    return RadioListTile<String?>(
      contentPadding: EdgeInsets.zero,
      value: memberId,
      title: Text(member['fullName'] as String),
      subtitle: Text(member['relation']?.toString() ?? ''),
      secondary: const CircleAvatar(child: Icon(Icons.family_restroom)),
    );
  }

  Widget _summaryRow(IconData icon, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 21, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelMedium),
                const SizedBox(height: 2),
                Text(value, style: theme.textTheme.titleMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
