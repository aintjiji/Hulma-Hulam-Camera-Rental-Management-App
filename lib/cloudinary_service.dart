import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'config.dart';

/// Uploads gear photos to Cloudinary (unsigned upload) and returns the
/// secure image URL, which is what gets saved in Firestore.
class CloudinaryService {
  static bool get isConfigured =>
      cloudinaryCloudName != 'YOUR_CLOUD_NAME' &&
      cloudinaryUploadPreset != 'YOUR_UNSIGNED_PRESET';

  static Future<String> uploadImage(Uint8List bytes,
      {String filename = 'gear.jpg'}) async {
    if (!isConfigured) {
      throw 'Cloudinary is not set up yet. Fill in lib/config.dart.';
    }
    final uri =
        Uri.parse('https://api.cloudinary.com/v1_1/$cloudinaryCloudName/image/upload');
    final req = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = cloudinaryUploadPreset
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final res = await http.Response.fromStream(
        await req.send().timeout(const Duration(seconds: 45)));
    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw 'Upload failed (HTTP ${res.statusCode}).';
    }
    if (res.statusCode != 200) {
      final err = body['error'];
      throw (err is Map ? err['message'] : null) ?? 'Upload failed (HTTP ${res.statusCode}).';
    }
    return body['secure_url'] as String;
  }
}
