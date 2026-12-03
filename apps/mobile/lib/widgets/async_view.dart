import 'package:flutter/material.dart';
import '../localization/strings.dart';

/// Shows loading, error (with retry) and empty states so no screen is ever blank.
class AsyncView<T> extends StatelessWidget {
  const AsyncView(
      {super.key,
      required this.future,
      required this.builder,
      required this.onRetry,
      this.isEmpty});
  final Future<T>? future;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback onRetry;
  final bool Function(T data)? isEmpty;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snap.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('${snap.error}', textAlign: TextAlign.center)),
              TextButton(onPressed: onRetry, child: Text(Strings.t('retry'))),
            ]),
          );
        }
        final data = snap.data as T;
        if (isEmpty != null && isEmpty!(data))
          return Center(child: Text(Strings.t('noData')));
        return builder(context, data);
      },
    );
  }
}
