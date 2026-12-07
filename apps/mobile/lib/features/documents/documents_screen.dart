import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../localization/strings.dart';
import '../../widgets/async_view.dart';

/// Upload PDF / JPG / PNG medical documents. The server stores them encrypted on its local disk.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});
  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  late Future<List<dynamic>> _future = _load();
  Future<List<dynamic>> _load() async =>
      await ApiClient.instance.get('/documents') as List;

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  Future<void> _upload() async {
    final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true);
    final file = result?.files.single;
    if (file == null || file.bytes == null) return;
    final ext = (file.extension ?? '').toLowerCase();
    final type = ext == 'pdf'
        ? 'application/pdf'
        : ext == 'png'
            ? 'image/png'
            : 'image/jpeg';
    try {
      await ApiClient.instance.uploadDocument(file.name, file.bytes!, type);
      _reload();
    } on ApiException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.t('documents'))),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _upload,
          icon: const Icon(Icons.upload_file),
          label: Text(Strings.t('upload'))),
      body: AsyncView<List<dynamic>>(
        future: _future,
        onRetry: _reload,
        isEmpty: (l) => l.isEmpty,
        builder: (_, items) => ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final d in items)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.description),
                  title: Text(d['name']),
                  subtitle: Text('${(d['sizeBytes'] as num) ~/ 1024} KB'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await ApiClient.instance.delete('/documents/${d['id']}');
                      _reload();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
