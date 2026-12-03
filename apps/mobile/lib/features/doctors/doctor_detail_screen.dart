import 'package:flutter/material.dart';
import '../../core/api_client.dart';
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
    return Scaffold(
      appBar: AppBar(),
      body: AsyncView<Map<String, dynamic>>(
        future: _doctor,
        onRetry: () => setState(() => _doctor = _loadDoctor()),
        builder: (context, d) =>
            ListView(padding: const EdgeInsets.all(16), children: [
          Text(d['fullName'], style: Theme.of(context).textTheme.headlineSmall),
          Text('${d['specialization']} · ${d['clinicName']}'),
          const SizedBox(height: 8),
          Text(
              '⭐ ${d['rating']} (${d['reviewsCount']})   ${d['experienceYears']} y   ${d['languages'] ?? ''}'),
          Text('${d['consultationPrice']} UZS',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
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
          const SizedBox(height: 16),
          Text(Strings.t('chooseDate'),
              style: Theme.of(context).textTheme.titleMedium),
          SizedBox(
            height: 64,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (var i = 0; i < 7; i++)
                _dayChip(DateTime.now().add(Duration(days: i))),
            ]),
          ),
          const SizedBox(height: 12),
          Text(Strings.t('chooseTime'),
              style: Theme.of(context).textTheme.titleMedium),
          SizedBox(
            height: 140,
            child: AsyncView<List<dynamic>>(
              future: _slots,
              onRetry: () => setState(_loadSlots),
              isEmpty: (s) => s.isEmpty,
              builder: (_, slots) => Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in slots)
                  ActionChip(
                    label: Text(_hhmm(s as String)),
                    onPressed: _openingBooking ? null : () => _book(s, d),
                  ),
              ]),
            ),
          ),
          if (_openingBooking)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(),
            ),
          OutlinedButton.icon(
              onPressed: _share,
              icon: const Icon(Icons.verified_user),
              label: Text(Strings.t('shareRecords'))),
          const SizedBox(height: 16),
          Text(Strings.t('reviews'),
              style: Theme.of(context).textTheme.titleMedium),
          for (final r in d['reviews'] as List)
            ListTile(
                title: Text('★' * (r['rating'] as int)),
                subtitle: Text(r['comment'] ?? '')),
        ]),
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
