import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../../core/api_client.dart';
import '../../core/config.dart';
import '../../core/realtime_events.dart';
import '../../core/session.dart';
import '../../localization/strings.dart';

const _maxMediaBytes = 10 * 1024 * 1024;
const _mediaExtensions = [
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
  'mp4',
  'webm',
  'mov',
];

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
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  final Map<String, Uint8List> _images = {};
  StreamSubscription<RealtimeEvent>? _events;
  PlatformFile? _attachment;
  String? _attachmentType;
  String? _error;
  bool _sending = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _events = RealtimeEvents.instance.stream.listen((event) {
      if (event.type != 'message' || event.data is! Map) return;
      final message = event.data as Map;
      if (message['senderId'] == widget.peerId ||
          message['recipientId'] == widget.peerId) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    final events = _events;
    if (events != null) unawaited(events.cancel());
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final result = await _api.get('/messages/with/${widget.peerId}') as List;
      final messages = result.cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _loading = false;
        _error = null;
      });
      for (final message in messages) {
        final id = message['id']?.toString();
        if (id != null &&
            message['mediaType']?.toString().startsWith('image/') == true &&
            !_images.containsKey(id)) {
          unawaited(_loadImage(id));
        }
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadImage(String id) async {
    try {
      final bytes = await _api.messageMedia(id);
      if (mounted) setState(() => _images[id] = Uint8List.fromList(bytes));
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _pickMedia() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: _mediaExtensions,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      if (!mounted) return;
      final selected = result.files.single;
      if (selected.size > _maxMediaBytes) {
        setState(() => _error = Strings.t('attachmentTooLarge'));
        return;
      }
      final contentType = _contentType(selected);
      if (contentType == null) {
        setState(() => _error = Strings.t('attachmentLoadFailed'));
        return;
      }
      setState(() {
        _attachment = selected;
        _attachmentType = contentType;
        _error = null;
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
            () => _error = error.message ?? Strings.t('attachmentLoadFailed'));
      }
    }
  }

  String? _contentType(PlatformFile file) {
    final extension = file.extension?.toLowerCase();
    const types = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'mp4': 'video/mp4',
      'webm': 'video/webm',
      'mov': 'video/quicktime',
    };
    return types[extension];
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    final attachment = _attachment;
    if (_sending || (body.isEmpty && attachment == null)) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (attachment != null) {
        final bytes = attachment.bytes ??
            (attachment.path == null
                ? null
                : await File(attachment.path!).readAsBytes());
        if (bytes == null || _attachmentType == null) {
          throw ApiException(Strings.t('attachmentLoadFailed'));
        }
        await _api.sendMessageMedia(
          widget.peerId,
          body,
          attachment.name,
          bytes,
          _attachmentType!,
        );
      } else {
        await _api.post('/messages', body: {
          'recipientId': widget.peerId,
          'body': body,
        });
      }
      _text.clear();
      if (mounted) {
        setState(() {
          _attachment = null;
          _attachmentType = null;
        });
      }
      await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FileSystemException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: colors.outlineVariant),
        ),
        titleSpacing: 8,
        title: Row(
          children: [
            CircleAvatar(
              radius: 21,
              backgroundColor: colors.surfaceContainerHigh,
              foregroundColor: colors.primary,
              child: Text(widget.peerName.trim().isEmpty
                  ? '?'
                  : widget.peerName.trim()[0].toUpperCase()),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.peerName,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    Strings.t('secureCareChat'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_error != null)
            MaterialBanner(
              content: Text(_error!),
              actions: [
                TextButton(
                  onPressed: () => setState(() => _error = null),
                  child: Text(Strings.t('close')),
                ),
              ],
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.forum_outlined,
                                  size: 38, color: colors.primary),
                              const SizedBox(height: 12),
                              Text(
                                Strings.t('startConversation'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scroll,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
                        itemCount: _messages.length,
                        itemBuilder: (_, index) =>
                            _messageBubble(_messages[index], colors),
                      ),
          ),
          _composer(colors),
        ],
      ),
    );
  }

  Widget _messageBubble(Map<String, dynamic> message, ColorScheme colors) {
    final mine = message['recipientId'] == widget.peerId;
    final id = message['id']?.toString() ?? '';
    final mediaType = message['mediaType']?.toString() ?? '';
    final body = message['body']?.toString() ?? '';
    final sentAt = DateTime.tryParse(message['sentAt']?.toString() ?? '');
    final background = mine ? colors.primary : colors.surfaceContainerHigh;
    final foreground = mine ? colors.onPrimary : colors.onSurface;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
        ),
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 7),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(
            color: mine
                ? colors.primary.withValues(alpha: .18)
                : colors.outlineVariant.withValues(alpha: .75),
          ),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(
              color: colors.shadow.withValues(alpha: .04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mediaType.startsWith('image/'))
              if (_images[id] != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    _images[id]!,
                    width: 250,
                    fit: BoxFit.cover,
                  ),
                )
              else
                const SizedBox(
                  width: 220,
                  height: 130,
                  child: Center(child: CircularProgressIndicator()),
                ),
            if (mediaType.startsWith('video/'))
              _VideoAttachment(messageId: id, colors: colors),
            if (body.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(body, style: TextStyle(color: foreground)),
              ),
            if (message['mediaName'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  message['mediaName'].toString(),
                  style: TextStyle(
                    color: foreground.withValues(alpha: .75),
                    fontSize: 11,
                  ),
                ),
              ),
            if (sentAt != null)
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  TimeOfDay.fromDateTime(sentAt).format(context),
                  style: TextStyle(
                    color: foreground.withValues(alpha: .7),
                    fontSize: 10,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _composer(ColorScheme colors) {
    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_attachment != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.attach_file, size: 18, color: colors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(_attachment!.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() {
                          _attachment = null;
                          _attachmentType = null;
                        }),
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: Strings.t('removeAttachment'),
                      ),
                    ],
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    onPressed: _sending ? null : _pickMedia,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    tooltip: Strings.t('attachPhotoVideo'),
                    style: IconButton.styleFrom(
                      foregroundColor: colors.primary,
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: 2000,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: Strings.t('writeMessage'),
                        counterText: '',
                        filled: true,
                        fillColor: colors.surfaceContainerLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: colors.outlineVariant),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: colors.outlineVariant),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              BorderSide(color: colors.primary, width: 1.5),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 15, vertical: 12),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_upward),
                    tooltip: Strings.t('send'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoAttachment extends StatefulWidget {
  const _VideoAttachment({required this.messageId, required this.colors});
  final String messageId;
  final ColorScheme colors;
  @override
  State<_VideoAttachment> createState() => _VideoAttachmentState();
}

class _VideoAttachmentState extends State<_VideoAttachment> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await ApiClient.instance.get('/users/me');
      final token = await Session.accessToken();
      final controller = VideoPlayerController.networkUrl(
        Uri.parse('${AppConfig.apiUrl}/messages/${widget.messageId}/media'),
        httpHeaders: token == null ? {} : {'Authorization': 'Bearer $token'},
      );
      try {
        await controller.initialize();
      } on PlatformException {
        await controller.dispose();
        rethrow;
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PlatformException catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_error != null) {
      return SizedBox(
        width: 220,
        height: 120,
        child: Center(child: Text(_error!, textAlign: TextAlign.center)),
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox(
        width: 220,
        height: 120,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return SizedBox(
      width: 250,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: VideoPlayer(controller),
            ),
          ),
          IconButton(
            onPressed: () async {
              if (controller.value.isPlaying) {
                await controller.pause();
              } else {
                await controller.play();
              }
              if (mounted) setState(() {});
            },
            icon: Icon(controller.value.isPlaying
                ? Icons.pause_circle
                : Icons.play_circle),
            color: widget.colors.primary,
            tooltip: Strings.t('playVideo'),
          ),
        ],
      ),
    );
  }
}
