import 'package:flutter_test/flutter_test.dart';
import 'package:monee/data/models.dart';
import 'package:monee/data/update_service.dart';

void main() {
  test('parses release tags with or without a v prefix', () {
    expect(parseVersion('v1.2.3'), [1, 2, 3]);
    expect(parseVersion('2.0'), [2, 0, 0]);
    expect(parseVersion('v2.0.0-beta.1'), [2, 0, 0]);
    expect(parseVersion('nightly'), isNull);
  });

  test('compares semantic versions', () {
    expect(isNewerVersion('v1.2.1', '1.2.0'), isTrue);
    expect(isNewerVersion('v1.3.0', '1.2.9'), isTrue);
    expect(isNewerVersion('v2.0.0', '1.99.99'), isTrue);
    expect(isNewerVersion('v1.2.0', '1.2.0'), isFalse);
    expect(isNewerVersion('v1.1.9', '1.2.0'), isFalse);
    expect(isNewerVersion('v1.2.0', '1.2.0+7'), isFalse);
  });

  test('hidden savings account ids survive settings round trip', () {
    const settings = AppSettings(hiddenAccountIds: ['acc_1', 'acc_2']);
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.hiddenAccountIds, ['acc_1', 'acc_2']);
    expect(const AppSettings().hiddenAccountIds, isEmpty);
  });
}
