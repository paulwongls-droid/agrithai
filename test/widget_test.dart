// Basic smoke test: bundled geography JSON loads (see ThaiAmphoeRepository).

import 'package:agrithai/services/thai_amphoe_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Thai amphoe JSON loads with English labels', () async {
    await ThaiAmphoeRepository.ensureLoaded();
    expect(ThaiAmphoeRepository.map['กระบี่'], isNotEmpty);
    expect(
      ThaiAmphoeRepository.amphoeEnglishFor('กระบี่', 'เมืองกระบี่'),
      'Mueang Krabi',
    );
  });
}
