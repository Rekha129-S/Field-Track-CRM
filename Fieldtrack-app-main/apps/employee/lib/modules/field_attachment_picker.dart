import 'package:ft_supabase/ft_supabase.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<XFile?> captureFieldPhoto() {
  return ImagePicker().pickImage(
    source: ImageSource.camera,
    imageQuality: 82,
    maxWidth: 1920,
  );
}

Future<String> uploadFieldPhoto(XFile photo, {required String folder}) async {
  final userId = FtSupabase.user?.id;
  if (userId == null) {
    throw StateError('Sign in before uploading a photo.');
  }

  final path = '$userId/$folder/${DateTime.now().microsecondsSinceEpoch}.jpg';
  await FtSupabase.client.storage.from('fieldtrack-attachments').uploadBinary(
        path,
        await photo.readAsBytes(),
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          upsert: false,
        ),
      );
  return path;
}
