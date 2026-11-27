import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class MediaPermissionException implements Exception {
  final String message;
  final bool permanentlyDenied;

  const MediaPermissionException(this.message, {this.permanentlyDenied = false});

  @override
  String toString() => message;
}

class MediaService {
  final ImagePicker _picker = ImagePicker();

  Future<File?> pickImage(ImageSource source) async {
    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();

      if (status.isPermanentlyDenied) {
        throw const MediaPermissionException(
          'Camera access is permanently denied. Enable it in Settings.',
          permanentlyDenied: true,
        );
      }
      if (!status.isGranted && !status.isLimited) {
        throw const MediaPermissionException('Camera permission is needed to take photos.');
      }
    }

    final XFile? picked = await _picker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1080,
    );

    if (picked == null) return null;
    return File(picked.path);
  }

  Future<String> saveToAppStorage(File image, String id) async {
    final directory = await getApplicationDocumentsDirectory();
    final dotIndex = image.path.lastIndexOf('.');
    final extension = dotIndex != -1 ? image.path.substring(dotIndex) : '.jpg';
    final savedFile = await image.copy('${directory.path}/diary_$id$extension');
    return savedFile.path;
  }

  Future<void> deleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
    }
  }
}
