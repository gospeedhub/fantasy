import 'package:flutter_test/flutter_test.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/services/deep_link_service.dart';
import 'package:fantasy_league/config/app_config.dart';

class MockGetStorage extends Mock implements GetStorage {}

void main() {
  late DeepLinkService service;
  late MockGetStorage mockStorage;

  setUp(() {
    mockStorage = MockGetStorage();

    // Configure Storage Mock
    when(() => mockStorage.read<String>(any())).thenReturn(null);
    when(() => mockStorage.write(any(), any())).thenAnswer((_) async {});
    when(() => mockStorage.remove(any())).thenAnswer((_) async {});

    // We need to inject the mock storage into the service
    // Since DeepLinkService creates its own GetStorage() by default,
    // we might need to modify it to allow dependency injection or use a different approach.
    // However, for pure unit testing of handling methods, we can proceed.

    service = DeepLinkService(storage: mockStorage);
    service.onInit();
  });

  group('DeepLinkService Link Handling', () {
    test('handleIncomingLink should extract code from custom scheme', () {
      const code = 'CUSTOM123';
      final link =
          '${AppConfig.customScheme.replaceAll("://", "")}://invite?code=$code';

      service.handleIncomingLink(link);

      expect(service.pendingInviteCode.value, code);
      verify(() => mockStorage.write(any(), code)).called(1);
    });

    test(
      'handleIncomingLink should extract code from web link and persist',
      () {
        const code = 'WEB456';
        final link = '${AppConfig.webLandingPageUrl}/?code=$code';

        service.handleIncomingLink(link);

        expect(service.pendingInviteCode.value, code);
        verify(() => mockStorage.write(any(), code)).called(1);
      },
    );

    test('consumePendingInviteCode should return and clear code', () {
      service.pendingInviteCode.value = 'TEST789';

      final code = service.consumePendingInviteCode();

      expect(code, 'TEST789');
      expect(service.pendingInviteCode.value, isNull);
      verify(() => mockStorage.remove(any())).called(2);
    });
  });

  group('DeepLinkService Install Referrer Extraction', () {
    test(
      'extractInviteCodeFromReferrer should handle structured invite_code',
      () {
        const code = 'PROF123';
        const rawReferrer =
            'utm_source=invite&utm_medium=referral&invite_code=$code';

        final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

        expect(extracted, code);
      },
    );

    test(
      'extractInviteCodeFromReferrer should handle structured code alias',
      () {
        const code = 'ALIAS456';
        const rawReferrer =
            'utm_source=google-play&utm_medium=organic&code=$code';

        final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

        expect(extracted, code);
      },
    );

    test('extractInviteCodeFromReferrer should handle user reported case', () {
      const rawReferrer =
          'utm_source=invite&utm_medium=referral&invite_code=53DB94BB';

      final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

      expect(extracted, '53DB94BB');
    });

    test(
      'extractInviteCodeFromReferrer should handle encoded user reported case',
      () {
        const rawReferrer =
            'utm_source%3Dinvite%26utm_medium%3Dreferral%26invite_code%3D53DB94BB';

        final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

        expect(extracted, '53DB94BB');
      },
    );

    test(
      'extractInviteCodeFromReferrer should handle legacy invite_code_ prefix',
      () {
        const code = 'LEGACY789';
        const rawReferrer = 'invite_code_$code';

        final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

        expect(extracted, code);
      },
    );

    test(
      'extractInviteCodeFromReferrer should handle legacy prefix within larger string',
      () {
        const code = 'NESTED012';
        const rawReferrer =
            'utm_source=fb&utm_medium=click&invite_code_$code&other=val';

        final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

        expect(extracted, code);
      },
    );

    test(
      'extractInviteCodeFromReferrer should return null for organic/empty referrer',
      () {
        const rawReferrer = 'utm_source=google-play&utm_medium=organic';

        final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

        expect(extracted, isNull);
      },
    );

    test(
      'extractInviteCodeFromReferrer should return null for malformed referrer',
      () {
        const rawReferrer = 'some_random_string_without_code';

        final extracted = service.extractInviteCodeFromReferrer(rawReferrer);

        expect(extracted, isNull);
      },
    );
  });

  group('DeepLinkService Platform Detection', () {
    test('currentPlatform should return expected values', () {
      // Note: In tests, kIsWeb is false and Platform.isAndroid/ios depend on environment
      final platform = service.currentPlatform;
      expect(
        platform,
        anyOf(['android', 'ios', 'macos', 'linux', 'windows', 'unknown']),
      );
    });
  });
}
