import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';
import '../../widgets/glass_surface.dart';
import '../chat/chat_screen.dart';

/// My appointments: cancel, message the doctor, and review completed visits.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _api = ApiClient.instance;
  late Future<List<dynamic>> _future = _load();
  String _filter = 'UPCOMING';

  Future<List<dynamic>> _load() async =>
      await _api.get('/appointments/mine') as List;

  void _reload() {
    if (!mounted) return;
    setState(() => _future = _load());
  }

  Future<void> _cancel(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(Strings.t('cancelConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(Strings.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(Strings.t('cancel')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _api.delete('/appointments/$id');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('appointmentCancelled'))),
        );
      }
      _reload();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _review(String appointmentId) async {
    var rating = 5.0;
    final comment = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(Strings.t('review')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${Strings.t('rating')}: ${rating.toInt()} ★'),
              Slider(
                value: rating,
                min: 1,
                max: 5,
                divisions: 4,
                onChanged: (value) => setLocal(() => rating = value),
              ),
              TextField(
                controller: comment,
                decoration: InputDecoration(labelText: Strings.t('comment')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(Strings.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(Strings.t('save')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _api.post('/reviews', body: {
        'appointmentId': appointmentId,
        'rating': rating.toInt(),
        'comment': comment.text,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(Strings.t('reviewSaved'))),
        );
      }
      _reload();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      comment.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('appointments'))),
      body: AsyncView<List<dynamic>>(
        future: _future,
        onRetry: _reload,
        isEmpty: (items) => items.isEmpty,
        builder: (_, items) {
          final text = Theme.of(context).textTheme;
          final scheme = Theme.of(context).colorScheme;
          final visible = items.where((item) {
            final status = item['status'] as String;
            if (_filter == 'UPCOMING') return status == 'CONFIRMED';
            return status == _filter;
          }).toList();
          final counts = {
            'UPCOMING':
                items.where((item) => item['status'] == 'CONFIRMED').length,
            'COMPLETED':
                items.where((item) => item['status'] == 'COMPLETED').length,
            'CANCELLED':
                items.where((item) => item['status'] == 'CANCELLED').length,
          };

          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  Strings.t('appointmentsIntro'),
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in [
                        'UPCOMING',
                        'COMPLETED',
                        'CANCELLED'
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            selected: _filter == filter,
                            label: Text(
                              '${_filterLabel(filter)} ${counts[filter]}',
                            ),
                            onSelected: (_) => setState(() => _filter = filter),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (visible.isEmpty)
                  GlassSurface(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(
                          Icons.event_available_outlined,
                          color: scheme.primary,
                          size: 32,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          Strings.t('appointmentsEmptyTitle'),
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          Strings.t('appointmentsEmptyText'),
                          textAlign: TextAlign.center,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final item in visible)
                    _AppointmentRecord(
                      appointment: Map<String, dynamic>.from(item as Map),
                      onCancel: _cancel,
                      onReview: _review,
                      onMessage: (doctorUserId, doctorName) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              peerId: doctorUserId,
                              peerName: doctorName,
                            ),
                          ),
                        );
                      },
                    ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _filterLabel(String filter) {
    switch (filter) {
      case 'COMPLETED':
        return Strings.t('completed');
      case 'CANCELLED':
        return Strings.t('cancelled');
      default:
        return Strings.t('upcoming');
    }
  }
}

class _AppointmentRecord extends StatelessWidget {
  const _AppointmentRecord({
    required this.appointment,
    required this.onCancel,
    required this.onReview,
    required this.onMessage,
  });

  final Map<String, dynamic> appointment;
  final Future<void> Function(String id) onCancel;
  final Future<void> Function(String id) onReview;
  final void Function(String doctorUserId, String doctorName) onMessage;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final status = appointment['status'] as String;
    final when = DateTime.parse(appointment['startsAt']).toLocal();
    final isConfirmed = status == 'CONFIRMED';
    final isCompleted = status == 'COMPLETED';
    final statusColor = isConfirmed
        ? scheme.secondary
        : isCompleted
            ? scheme.primary
            : scheme.error;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    _monthName(when.month),
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '${when.day}',
                    style:
                        text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${when.hour}:${when.minute.toString().padLeft(2, '0')}',
                    style: text.labelSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withAlpha(24),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isConfirmed
                              ? Icons.schedule_rounded
                              : isCompleted
                                  ? Icons.check_circle_outline
                                  : Icons.cancel_outlined,
                          size: 14,
                          color: statusColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _statusLabel(status),
                          style: text.labelSmall?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    appointment['doctorName'] as String,
                    style:
                        text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${appointment['clinicName']} · ${appointment['type']}',
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (appointment['memberName'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        '${Strings.t('appointmentFor')}: ${appointment['memberName']}',
                        style: text.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (isConfirmed)
                        OutlinedButton.icon(
                          onPressed: () => onCancel(appointment['id']),
                          icon: const Icon(Icons.close_rounded, size: 17),
                          label: Text(Strings.t('cancel')),
                        ),
                      if (isCompleted)
                        FilledButton.icon(
                          onPressed: () => onReview(appointment['id']),
                          icon: const Icon(
                            Icons.star_outline_rounded,
                            size: 17,
                          ),
                          label: Text(Strings.t('review')),
                        ),
                      if (appointment['doctorUserId'] != null)
                        TextButton.icon(
                          onPressed: () => onMessage(
                            appointment['doctorUserId'],
                            appointment['doctorName'],
                          ),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 17,
                          ),
                          label: Text(Strings.t('message')),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'COMPLETED':
        return Strings.t('completed');
      case 'CANCELLED':
        return Strings.t('cancelled');
      default:
        return Strings.t('confirmed');
    }
  }

  String _monthName(int month) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[month - 1];
  }
}
