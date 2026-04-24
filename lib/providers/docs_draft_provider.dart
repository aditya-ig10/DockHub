import 'package:flutter_riverpod/flutter_riverpod.dart';

class DocsDraft {
  final String fileId;
  final String title;
  final List<dynamic> deltaJson;
  final DateTime updatedAt;

  const DocsDraft({
    required this.fileId,
    required this.title,
    required this.deltaJson,
    required this.updatedAt,
  });
}

class DocsDraftNotifier extends StateNotifier<Map<String, DocsDraft>> {
  DocsDraftNotifier() : super(const {});

  void save({
    required String fileId,
    required String title,
    required List<dynamic> deltaJson,
  }) {
    state = {
      ...state,
      fileId: DocsDraft(
        fileId: fileId,
        title: title,
        deltaJson: deltaJson,
        updatedAt: DateTime.now(),
      ),
    };
  }
}

final docsDraftProvider =
    StateNotifierProvider<DocsDraftNotifier, Map<String, DocsDraft>>(
  (ref) => DocsDraftNotifier(),
);
