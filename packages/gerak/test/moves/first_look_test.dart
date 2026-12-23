import 'package:gerak/moves.dart';
import 'package:test/test.dart';

void main() {
  test('firstLook draws an unseen page faintly, only as it sets off', () {
    expect(firstLook(0, 0), firstLookOpacity);
    expect(firstLook(0.019, 0), firstLookOpacity);
    expect(firstLook(0.02, 0), 0);
    expect(firstLook(0.5, 0), 0);
    expect(firstLook(0.05, 0, until: 0.1), firstLookOpacity);
    expect(firstLook(0, 0.3), 0.3, reason: 'a page that shows is let be');
    expect(firstLook(1, 1), 1);
  });
}
