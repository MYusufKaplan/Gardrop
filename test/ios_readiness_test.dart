import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gardrop/services/file_share_helper.dart';
import 'package:gardrop/services/image_service.dart';
import 'package:gardrop/services/reminder_service.dart';

void main() {
  group('ImageService.resolveUploadExtension', () {
    test('detects JPEG magic bytes even when filename ends in .heic', () {
      final jpegBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
      expect(
        ImageService.resolveUploadExtension(jpegBytes, 'IMG_1024.heic'),
        'jpg',
      );
    });

    test('detects PNG magic bytes even when filename ends in .heic', () {
      final pngBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A]);
      expect(
        ImageService.resolveUploadExtension(pngBytes, 'photo.HEIC'),
        'png',
      );
    });

    test('detects WebP magic bytes', () {
      final webpBytes = Uint8List.fromList([
        0x52, 0x49, 0x46, 0x46, // RIFF
        0x00, 0x00, 0x00, 0x00,
        0x57, 0x45, 0x42, 0x50, // WEBP
      ]);
      expect(
        ImageService.resolveUploadExtension(webpBytes, 'image.bin'),
        'webp',
      );
    });

    test('falls back to filename extension or jpg for unknown bytes', () {
      final unknown = Uint8List.fromList([0x00, 0x01, 0x02, 0x03]);
      expect(
        ImageService.resolveUploadExtension(unknown, 'garment.jpeg'),
        'jpeg',
      );
      expect(
        ImageService.resolveUploadExtension(unknown, 'noextension'),
        'jpg',
      );
    });
  });

  group('FileShareHelper.originFromContext', () {
    testWidgets('returns a non-empty Rect within viewport bounds', (
      tester,
    ) async {
      BuildContext? buttonContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Builder(
                builder: (ctx) {
                  buttonContext = ctx;
                  return const SizedBox(width: 120, height: 48);
                },
              ),
            ),
          ),
        ),
      );

      final origin = FileShareHelper.originFromContext(buttonContext);
      expect(origin, isNotNull);
      expect(origin!.isEmpty, isFalse);
      expect(origin.width, 120);
      expect(origin.height, 48);
      final screen = const Rect.fromLTWH(0, 0, 800, 600);
      expect(screen.contains(origin.topLeft), isTrue);
      expect(screen.contains(origin.bottomRight), isTrue);
    });
  });

  group('ReminderService', () {
    const channel = MethodChannel('app.ruella.mobile/reminders');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('scheduleMorning sends hour/minute and succeeds when granted', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });

      final ok = await ReminderService.setEnabled(true, h: 7, m: 30);
      expect(ok, isTrue);
      expect(ReminderService.isEnabled, isTrue);
      expect(ReminderService.formattedTime, '07:30');
      expect(calls.length, 1);
      expect(calls.first.method, 'scheduleMorning');
      expect(calls.first.arguments, {'hour': 7, 'minute': 30});
    });

    test('reverts isEnabled to false when native denies permission', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => false);

      final ok = await ReminderService.setEnabled(true, h: 8, m: 15);
      expect(ok, isFalse);
      expect(ReminderService.isEnabled, isFalse);
    });

    test('cancelMorning is invoked when disabled', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });

      final ok = await ReminderService.setEnabled(false);
      expect(ok, isTrue);
      expect(ReminderService.isEnabled, isFalse);
      expect(calls.length, 1);
      expect(calls.first.method, 'cancelMorning');
    });
  });
}
