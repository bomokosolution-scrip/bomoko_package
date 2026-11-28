import 'package:flutter_test/flutter_test.dart';

import 'package:bomoko_package/core/format.dart';
import 'package:bomoko_package/core/i18n.dart';

void main() {
  test('formatBytes', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(2048), '2.0 KB');
  });

  test('traductions FR/EN', () {
    expect(translate('fr', 'tab_apps'), 'Applications');
    expect(translate('en', 'tab_apps'), 'Apps');
    expect(translate('fr', 'apps_count', {'n': '3'}), '3 applications');
  });
}
