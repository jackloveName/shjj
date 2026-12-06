import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ImageAttachmentService {
  ImageAttachmentService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<List<String>> pickImages({required int limit}) async {
    if (limit <= 0) return const [];
    final files = await _picker.pickMultiImage(
      limit: limit,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 88,
    );
    if (files.isEmpty) return const [];

    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory(p.join(documents.path, 'ledger_images'));
    await directory.create(recursive: true);

    final saved = <String>[];
    for (var index = 0; index < files.length && saved.length < limit; index++) {
      final source = files[index];
      final extension = p.extension(source.path).toLowerCase();
      final safeExtension =
          const {'.jpg', '.jpeg', '.png', '.heic', '.webp'}.contains(extension)
          ? extension
          : '.jpg';
      final filename =
          '${DateTime.now().microsecondsSinceEpoch}_$index$safeExtension';
      final destination = p.join(directory.path, filename);
      await source.saveTo(destination);
      saved.add(destination);
    }
    return saved;
  }
}
