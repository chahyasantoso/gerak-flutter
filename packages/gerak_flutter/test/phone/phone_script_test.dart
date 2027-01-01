import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/phone_script.dart';

void main() {
  group('parsePhoneScript', () {
    test('parses a full script with ways and all step types', () {
      const json = '''
{
  "app": "dev.gerak.shop",
  "activity": ".MainActivity",
  "settle": 6000,
  "ways": {
    "as it is": {},
    "no shadows": {"properties": {"debug.shop.shadows": "off"}}
  },
  "steps": [
    {"tap": [0.5, 0.92], "wait": 1500},
    {"swipe": [0.5, 0.8, 0.5, 0.3], "ms": 250, "wait": 1200},
    {"back": true, "wait": 1200},
    {"wait": 500}
  ]
}
''';
      final script = parsePhoneScript(json);
      expect(script.app, 'dev.gerak.shop');
      expect(script.activity, '.MainActivity');
      expect(script.settleMs, 6000);
      expect(script.ways.keys, ['as it is', 'no shadows']);
      expect(script.ways['no shadows']!.properties, {
        'debug.shop.shadows': 'off',
      });
      expect(script.steps, hasLength(4));
      expect(
        script.steps[0],
        isA<TapStep>()
            .having((s) => s.x, 'x', 0.5)
            .having((s) => s.y, 'y', 0.92)
            .having((s) => s.waitMs, 'waitMs', 1500),
      );
      expect(
        script.steps[1],
        isA<SwipeStep>()
            .having((s) => s.x1, 'x1', 0.5)
            .having((s) => s.y1, 'y1', 0.8)
            .having((s) => s.x2, 'x2', 0.5)
            .having((s) => s.y2, 'y2', 0.3)
            .having((s) => s.durationMs, 'durationMs', 250)
            .having((s) => s.waitMs, 'waitMs', 1200),
      );
      expect(
        script.steps[2],
        isA<BackStep>().having((s) => s.waitMs, 'waitMs', 1200),
      );
      expect(
        script.steps[3],
        isA<WaitStep>().having((s) => s.waitMs, 'waitMs', 500),
      );
    });

    test('wants an apk from every way or from none', () {
      String script(String other) =>
          '{"app": "dev.gerak.shop", "steps": [{"back": true}], '
          '"ways": {"now": {"apk": "now.apk"}, "before": $other}}';
      expect(
        parsePhoneScript(script('{"apk": "before.apk"}')).ways['before']!.apk,
        'before.apk',
      );
      // It would measure the build that the way before it has installed.
      expect(
        () => parsePhoneScript(script('{}')),
        throwsA(
          isA<FormatException>().having(
            (it) => it.message,
            'message',
            contains('all of them an apk, or none'),
          ),
        ),
      );
    });

    test('uses a single default way when ways is omitted', () {
      const json = '''
{
  "app": "dev.gerak.shop",
  "steps": [{"tap": [0.5, 0.5], "wait": 500}]
}
''';
      final script = parsePhoneScript(json);
      expect(script.activity, '.MainActivity');
      expect(script.settleMs, 3000);
      expect(script.ways.keys, ['default']);
      expect(script.ways['default']!.properties, isEmpty);
      expect(script.ways['default']!.apk, isNull);
    });

    test('reports path for invalid tap coordinates', () {
      const json = '''
{
  "app": "dev.gerak.shop",
  "steps": [
    {"wait": 100},
    {"back": true, "wait": 100},
    {"tap": [0.5, 1.5], "wait": 500}
  ]
}
''';
      expect(
        () => parsePhoneScript(json),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'steps[2].tap must be two numbers from 0 to 1',
          ),
        ),
      );
    });

    test('reports path for invalid swipe coordinates', () {
      const json = '''
{
  "app": "dev.gerak.shop",
  "steps": [
    {"swipe": [0.5, 0.8, 0.5], "wait": 500}
  ]
}
''';
      expect(
        () => parsePhoneScript(json),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'steps[0].swipe must be four numbers from 0 to 1',
          ),
        ),
      );
    });

    test('reports missing app or empty steps', () {
      expect(
        () => parsePhoneScript('{"steps": [{"wait": 100}]}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('app'),
          ),
        ),
      );
      expect(
        () => parsePhoneScript('{"app": "dev.gerak.shop", "steps": []}'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('steps'),
          ),
        ),
      );
    });

    test('reports invalid way properties', () {
      const json = '''
{
  "app": "dev.gerak.shop",
  "ways": {"bad": {"properties": {"k": 123}}},
  "steps": [{"wait": 100}]
}
''';
      expect(
        () => parsePhoneScript(json),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('ways.bad.properties.k'),
          ),
        ),
      );
    });

    test(
      'rejects shell metacharacters in app, activity, and property names',
      () {
        expect(
          () => parsePhoneScript(
            '{"app": "dev.gerak; rm -rf /", "steps": [{"wait": 100}]}',
          ),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('app'),
            ),
          ),
        );
        expect(
          () => parsePhoneScript(
            '{"app": "dev.gerak.shop", "activity": ".Main\$(id)", "steps": [{"wait": 100}]}',
          ),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('activity'),
            ),
          ),
        );
        expect(
          () => parsePhoneScript(
            '{"app": "dev.gerak.shop", "ways": {"a": {"properties": {"bad key": "1"}}}, "steps": [{"wait": 100}]}',
          ),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'message',
              contains('ways.a.properties'),
            ),
          ),
        );
      },
    );

    test('parses optional fps and step names', () {
      const json = '''
{
  "app": "dev.gerak.shop",
  "fps": 60,
  "steps": [
    {"name": "open toy", "tap": [0.5, 0.92], "wait": 1500},
    {"swipe": [0.5, 0.8, 0.5, 0.3], "name": "scroll", "wait": 1200},
    {"back": true, "wait": 1200}
  ]
}
''';
      final script = parsePhoneScript(json);
      expect(script.fps, 60.0);
      expect(script.steps[0].name, 'open toy');
      expect(script.steps[0].describe(), startsWith('open toy: '));
      expect(script.steps[1].name, 'scroll');
      expect(script.steps[2].name, isNull);
    });

    test('rejects invalid fps and empty step names', () {
      expect(
        () => parsePhoneScript(
          '{"app": "dev.gerak.shop", "fps": 0, "steps": [{"wait": 100}]}',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('fps'),
          ),
        ),
      );
      expect(
        () => parsePhoneScript(
          '{"app": "dev.gerak.shop", "fps": "60", "steps": [{"wait": 100}]}',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('fps'),
          ),
        ),
      );
      expect(
        () => parsePhoneScript(
          '{"app": "dev.gerak.shop", "steps": [{"name": "  ", "wait": 100}]}',
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('steps[0].name'),
          ),
        ),
      );
    });
  });
}
