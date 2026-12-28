import '../../core/api_client.dart';
import 'health_widget_sync.dart';

@pragma('vm:entry-point')
Future<void> waterQuickAddWidgetCallback(Uri? data) async {
  if (data?.scheme != 'doktorca' ||
      data?.host != 'water' ||
      data?.path != '/add') {
    return;
  }

  final amount = int.tryParse(data?.queryParameters['ml'] ?? '');
  if (amount == null || amount < 1 || amount > 1000) {
    await HealthWidgetSync.setWaterQuickAddStatus('waterQuickAddFailed');
    return;
  }

  final api = ApiClient.instance;
  String? selfMemberId;
  try {
    final members = await api.get('/family');
    if (members is! List) {
      await HealthWidgetSync.setWaterQuickAddStatus('waterQuickAddFailed');
      return;
    }
    for (final member in members) {
      if (member is Map &&
          member['relation'] == 'SELF' &&
          member['id'] is String) {
        selfMemberId = member['id'] as String;
        break;
      }
    }
    if (selfMemberId == null) {
      await HealthWidgetSync.setWaterQuickAddStatus('waterQuickAddSignIn');
      return;
    }
    await api.post('/family/$selfMemberId/measurements', body: {
      'type': 'WATER_ML',
      'value': amount,
    });
  } on ApiException {
    await HealthWidgetSync.setWaterQuickAddStatus('waterQuickAddFailed');
    return;
  }

  final now = DateTime.now();
  final todayStart =
      DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
  try {
    final response = await api.get(
      '/family/$selfMemberId/measurements',
      query: {'type': 'WATER_ML', 'since': todayStart},
    );
    if (response is! List) {
      await HealthWidgetSync.setWaterQuickAddStatus(
        'waterQuickAddSavedRefresh',
      );
      return;
    }

    var todayTotal = 0.0;
    for (final point in response) {
      if (point is! Map || point['at'] is! String || point['value'] is! num) {
        await HealthWidgetSync.setWaterQuickAddStatus(
          'waterQuickAddSavedRefresh',
        );
        return;
      }
      final date = DateTime.tryParse(point['at'] as String)?.toLocal();
      if (date == null) {
        await HealthWidgetSync.setWaterQuickAddStatus(
          'waterQuickAddSavedRefresh',
        );
        return;
      }
      if (date.year == now.year &&
          date.month == now.month &&
          date.day == now.day) {
        todayTotal += (point['value'] as num).toDouble();
      }
    }
    await HealthWidgetSync.updateWater(
      todayTotal.round(),
      saveLabels: false,
    );
  } on ApiException {
    await HealthWidgetSync.setWaterQuickAddStatus(
      'waterQuickAddSavedRefresh',
    );
    return;
  }
  await HealthWidgetSync.setWaterQuickAddStatus('waterQuickAddSaved');
}
