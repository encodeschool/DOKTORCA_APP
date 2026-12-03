import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';

/// Secure chat with a doctor. Refreshes every 5 seconds (WebSocket push can replace this later).
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.peerId, required this.peerName});
  final String peerId;
  final String peerName;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _api = ApiClient.instance;
  final _text = TextEditingController();
  List<dynamic> _messages = [];
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final list = await _api.get('/messages/with/${widget.peerId}') as List;
      if (mounted)
        setState(() {
          _messages = list;
          _error = null;
        });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _send() async {
    if (_text.text.trim().isEmpty) return;
    final body = _text.text;
    _text.clear();
    try {
      await _api.post('/messages',
          body: {'recipientId': widget.peerId, 'body': body});
      await _refresh();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.peerName)),
      body: Column(children: [
        if (_error != null)
          Padding(padding: const EdgeInsets.all(8), child: Text(_error!)),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final m = _messages[i];
              final mine = m['recipientId'] == widget.peerId;
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Card(
                  color: mine
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                  child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(m['body'])),
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              Expanded(
                  child: TextField(
                      controller: _text,
                      onSubmitted: (_) => _send(),
                      decoration:
                          InputDecoration(hintText: Strings.t('message')))),
              IconButton(onPressed: _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}
