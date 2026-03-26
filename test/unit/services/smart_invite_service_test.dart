import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/services/smart_invite_service.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/controllers/referral_controller.dart';
import 'package:fantasy_league/config/app_config.dart';

class MockAuthService extends Mock implements AuthService {}
class MockReferralController extends Mock implements ReferralController {}

void main() {
  late SmartInviteService service;

  setUp(() {
    service = SmartInviteService();
  });

  tearDown(() {
    Get.reset();
  });

  group('SmartInviteService Link Generation', () {
    test('generateSmartInviteLink should create correct web link', () {
      const charCode = 'ABC12345';
      final link = service.generateSmartInviteLink(charCode);
      
      expect(link, contains(AppConfig.webLandingPageUrl));
      expect(link, contains('code=$charCode'));
    });

    test('isValidInviteLink should accurately identify valid links', () {
      final validLink = '${AppConfig.webLandingPageUrl}?code=XYZ789';
      final invalidLink = 'https://wrongdomain.com?code=XYZ789';
      final missingCode = '${AppConfig.webLandingPageUrl}';

      expect(service.isValidInviteLink(validLink), isTrue);
      expect(service.isValidInviteLink(invalidLink), isFalse);
      expect(service.isValidInviteLink(missingCode), isFalse);
    });

    test('extractInviteCode should retrieve code from valid link', () {
      const code = 'PROMO2026';
      final link = '${AppConfig.webLandingPageUrl}?code=$code';
      
      expect(service.extractInviteCode(link), code);
    });

    test('extractInviteCode should return null for invalid link', () {
      expect(service.extractInviteCode('not-a-link'), isNull);
    });
  });

  group('SmartInviteService Utility', () {
    test('generateQRCodeData should match smart invite link', () {
      const code = 'QR123';
      final qrData = service.generateQRCodeData(code);
      final inviteLink = service.generateSmartInviteLink(code);
      
      expect(qrData, inviteLink);
    });
  });
}
