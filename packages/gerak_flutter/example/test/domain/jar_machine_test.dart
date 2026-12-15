import 'package:flutter_test/flutter_test.dart';
import 'package:jar/src/domain/cookie.dart';
import 'package:jar/src/domain/flavour.dart';
import 'package:jar/src/domain/jar_effect.dart';
import 'package:jar/src/domain/jar_event.dart';
import 'package:jar/src/domain/jar_machine.dart';
import 'package:jar/src/domain/jar_state.dart';

Cookie cookie(int id) => Cookie(id: id, flavour: Flavour.oat);

OpenJar openWith(int count) =>
    OpenJar([for (var i = 1; i <= count; i++) cookie(i)]);

void main() {
  group('an open jar', () {
    test('adds a cookie and reports it with the new jar', () {
      final step = transition(openWith(1), AddCookie(cookie(2)));
      expect(step.state, isA<OpenJar>());
      expect(step.state.cookies, [cookie(1), cookie(2)]);
      final effect = step.effect as CookieAdded;
      expect(effect.cookie, cookie(2));
      expect(effect.jar, step.state.cookies);
    });

    test('refuses a cookie once full, and stays the same jar', () {
      final full = openWith(jarCapacity);
      final step = transition(full, AddCookie(cookie(99)));
      expect(step.state, same(full));
      expect(step.effect, isA<Unchanged>());
    });

    test('takes the newest cookie', () {
      final step = transition(openWith(3), const TakeCookie());
      expect(step.state.cookies, [cookie(1), cookie(2)]);
      expect((step.effect as CookieTaken).cookie, cookie(3));
    });

    test('has nothing to take when empty', () {
      final empty = openWith(0);
      final step = transition(empty, const TakeCookie());
      expect(step.state, same(empty));
      expect(step.effect, isA<Unchanged>());
    });

    test('seals with its cookies inside', () {
      final step = transition(openWith(2), const ToggleLid());
      expect(step.state, isA<SealedJar>());
      expect(step.state.cookies, [cookie(1), cookie(2)]);
      expect((step.effect as LidMoved).sealed, isTrue);
    });
  });

  group('a sealed jar', () {
    final sealed = SealedJar([cookie(1)]);

    test('ignores adding and taking', () {
      for (final event in [AddCookie(cookie(2)), const TakeCookie()]) {
        final step = transition(sealed, event);
        expect(step.state, same(sealed));
        expect(step.effect, isA<Unchanged>());
      }
    });

    test('opens with its cookies kept', () {
      final step = transition(sealed, const ToggleLid());
      expect(step.state, isA<OpenJar>());
      expect(step.state.cookies, [cookie(1)]);
      expect((step.effect as LidMoved).sealed, isFalse);
    });
  });
}
