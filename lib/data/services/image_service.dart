import 'dart:convert';

import 'package:image_picker/image_picker.dart';

class ImageService {
  final _picker = ImagePicker();

  /// Zwraca małą miniaturę jako base64 (zapisywaną w dokumencie produktu,
  /// dzięki czemu widzą ją wszyscy członkowie spiżarni). Null = anulowano.
  Future<String?> pick(ImageSource source) async {
    final x = await _picker.pickImage(
        source: source, maxWidth: 400, maxHeight: 400, imageQuality: 70);
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    if (bytes.length > 600 * 1024) {
      throw Exception('Zdjęcie jest za duże');
    }
    return base64Encode(bytes);
  }
}
