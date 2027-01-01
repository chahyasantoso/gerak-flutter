import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/src/phone/screen_times.dart';

void main() {
  group('parseAppLayers', () {
    test('parses RequestedLayerState and plain layer lines for the app', () {
      const output =
          'RequestedLayerState{StatusBar#10 parentId=1 z=0}\r\n'
          'RequestedLayerState{SurfaceView[dev.gerak.shop/dev.gerak.shop.MainActivity](BLAST)#123 parentId=120 z=0 relativeParentId=-1}\r\n'
          'dev.gerak.shop/dev.gerak.shop.MainActivity#120\r\n'
          'RequestedLayerState{dev.gerak.shop/dev.gerak.shop.MainActivity#121}\r\n'
          'dev.gerak.shop.other/dev.gerak.shop.other.MainActivity#200\r\n';

      expect(parseAppLayers(output, 'dev.gerak.shop'), [
        'SurfaceView[dev.gerak.shop/dev.gerak.shop.MainActivity](BLAST)#123',
        'dev.gerak.shop/dev.gerak.shop.MainActivity#120',
        'dev.gerak.shop/dev.gerak.shop.MainActivity#121',
      ]);
    });
  });

  group('parseLatency', () {
    test('parses refresh period and valid sorted actual present times', () {
      const output =
          '8333333\r\n'
          '1000000000\t1000016667\t1000010000\r\n'
          '0\t0\t0\r\n'
          '1000033333\t9223372036854775807\t1000025000\r\n'
          '1000050000\t1000033333\t1000028000\r\n'
          '1000016667\t1000016667\t1000010000\r\n';

      final shown = parseLatency(output);
      expect(shown.refresh, const Duration(microseconds: 8333));
      expect(shown.times, const [
        Duration(microseconds: 1000017),
        Duration(microseconds: 1000033),
      ]);
    });

    test('returns empty ShownPictures on empty or invalid output', () {
      final shown = parseLatency('');
      expect(shown.refresh, Duration.zero);
      expect(shown.times, isEmpty);
    });
  });

  group('mergeShownTimes', () {
    test(
      'joins multiple reads without duplicates and starts from shownBefore',
      () {
        final merged = mergeShownTimes(const [
          [
            Duration(milliseconds: 10),
            Duration(milliseconds: 20),
            Duration(milliseconds: 30),
          ],
          [
            Duration(milliseconds: 20),
            Duration(milliseconds: 30),
            Duration(milliseconds: 40),
          ],
        ], from: const Duration(milliseconds: 20));

        expect(merged, const [
          Duration(milliseconds: 20),
          Duration(milliseconds: 30),
          Duration(milliseconds: 40),
        ]);
      },
    );
  });
}
