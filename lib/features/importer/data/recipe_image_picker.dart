import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// Raw image payload selected from Camera or Gallery for client-side Gemini Vision OCR.
class PickedRecipeImage {
  const PickedRecipeImage({
    required this.bytes,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String mimeType;
}

/// Abstraction over `image_picker` so OCR UI flows can be tested deterministically.
abstract interface class RecipeImagePicker {
  Future<PickedRecipeImage?> pickImage(ImageSource source);
}

class DeviceRecipeImagePicker implements RecipeImagePicker {
  DeviceRecipeImagePicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedRecipeImage?> pickImage(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;

    return PickedRecipeImage(
      bytes: bytes,
      mimeType: inferMimeType(file.mimeType, file.path),
    );
  }

  static String inferMimeType(String? explicitMime, String path) {
    final cleaned = explicitMime?.trim().toLowerCase() ?? '';
    if (cleaned.startsWith('image/')) return cleaned;

    final lowerPath = path.toLowerCase();
    if (lowerPath.endsWith('.png')) return 'image/png';
    if (lowerPath.endsWith('.webp')) return 'image/webp';
    if (lowerPath.endsWith('.heic')) return 'image/heic';
    if (lowerPath.endsWith('.heif')) return 'image/heif';
    return 'image/jpeg';
  }
}
