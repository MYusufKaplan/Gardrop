import 'package:flutter_test/flutter_test.dart';
import 'package:gardrop/widgets/mannequin_view_carousel.dart';

void main() {
  group('mannequinViewPaths', () {
    test('expands _4v.jpg into 4 ordered view paths', () {
      const primary = 'users/alice/abc-123_4v.jpg';
      expect(mannequinViewPaths(primary), [
        'users/alice/abc-123_4v.jpg',
        'users/alice/abc-123_4v_v1.jpg',
        'users/alice/abc-123_4v_v2.jpg',
        'users/alice/abc-123_4v_v3.jpg',
      ]);
    });

    test('returns single-element list for legacy single-view images', () {
      const legacy = 'users/alice/abc-123.jpg';
      expect(mannequinViewPaths(legacy), [legacy]);
    });

    test('handles uppercase extension and root-relative paths', () {
      const root = 'deadbeef_4v.PNG';
      expect(mannequinViewPaths(root), [
        'deadbeef_4v.PNG',
        'deadbeef_4v_v1.PNG',
        'deadbeef_4v_v2.PNG',
        'deadbeef_4v_v3.PNG',
      ]);
    });
  });
}
