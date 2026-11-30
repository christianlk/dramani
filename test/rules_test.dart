import 'package:dramani/config.dart';
import 'package:dramani/services/api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only Gmail / Yahoo / Outlook / iCloud addresses are accepted', () {
    expect(AppConfig.emailAllowed('ami@gmail.com'), isTrue);
    expect(AppConfig.emailAllowed('ami@yahoo.fr'), isTrue);
    expect(AppConfig.emailAllowed('ami@hotmail.com'), isTrue);
    expect(AppConfig.emailAllowed('ami@outlook.fr'), isTrue);
    expect(AppConfig.emailAllowed('ami@icloud.com'), isTrue);
    expect(AppConfig.emailAllowed('ami@entreprise.bj'), isFalse);
    expect(AppConfig.emailAllowed('pasunemail'), isFalse);
  });

  test('FCFA formatting', () {
    expect(fcfa(5000), '5 000 FCFA');
    expect(fcfa(200), '200 FCFA');
    expect(fcfa(-500), '-500 FCFA');
  });

  test('server error codes become French messages', () {
    expect(frenchError(ApiError('DEVICE_TAKEN')), contains('déjà lié'));
    expect(frenchError(ApiError('SUBSCRIPTION_REQUIRED')), contains('Abonnement'));
  });
}
