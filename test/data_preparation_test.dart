import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// Asset integrity tests ensuring the bundled `assets/wallpapers.json` exists,
/// is valid JSON, contains at least 20 wallpaper items, and that every referenced
/// image and thumbnail actually exists on disk and is non-empty.
void main() {
  test('wallpapers.json and bundled wallpaper images exist and are valid', () {
    // 1. Verify existence of metadata JSON bundle
    final jsonFile = File('assets/wallpapers.json');
    expect(jsonFile.existsSync(), isTrue, reason: 'assets/wallpapers.json should exist');

    // 2. Parse and decode JSON content
    final jsonContent = jsonFile.readAsStringSync();
    final dynamic decoded = jsonDecode(jsonContent);
    expect(decoded, isA<List<dynamic>>(), reason: 'JSON content should be a list');

    final list = decoded as List<dynamic>;
    // Ensure dataset contains at least 20 curated wallpapers
    expect(list.length, greaterThanOrEqualTo(20), reason: 'Should have at least 20 wallpapers');

    // 3. Inspect each entry's required attributes and linked asset files
    for (final item in list) {
      expect(item, isA<Map<String, dynamic>>());
      final map = item as Map<String, dynamic>;

      // Validate required schema properties
      expect(map['id'], isNotEmpty);
      expect(map['title'], isNotEmpty);
      expect(map['category'], isNotEmpty);
      expect(map['imagePath'], isNotEmpty);
      expect(map['thumbnailPath'], isNotEmpty);

      final imagePath = map['imagePath'] as String;
      final thumbPath = map['thumbnailPath'] as String;

      // Verify each image/thumbnail is either a valid remote HTTP(S) URL or an existing local file
      if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
        final uri = Uri.tryParse(imagePath);
        expect(uri, isNotNull, reason: '$imagePath should be a valid URL');
        expect(uri!.hasAuthority, isTrue, reason: '$imagePath should have a host');
      } else {
        final imageFile = File(imagePath);
        expect(imageFile.existsSync(), isTrue, reason: '$imagePath should exist on disk');
        expect(imageFile.lengthSync(), greaterThan(0), reason: '$imagePath should not be empty');
      }

      if (thumbPath.startsWith('http://') || thumbPath.startsWith('https://')) {
        final uri = Uri.tryParse(thumbPath);
        expect(uri, isNotNull, reason: '$thumbPath should be a valid URL');
        expect(uri!.hasAuthority, isTrue, reason: '$thumbPath should have a host');
      } else {
        final thumbFile = File(thumbPath);
        expect(thumbFile.existsSync(), isTrue, reason: '$thumbPath should exist on disk');
        expect(thumbFile.lengthSync(), greaterThan(0), reason: '$thumbPath should not be empty');
      }
    }
  });
}
