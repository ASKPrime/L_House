import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:maison/net/mjpeg.dart';

void main() {
  test('découpage du flux MJPEG, même en morceaux', () {
    List<int> part(List<int> jpeg) => [
      ...ascii.encode(
        '--frame\r\nContent-Type: image/jpeg\r\nContent-Length: ${jpeg.length}\r\n\r\n',
      ),
      ...jpeg,
      ...ascii.encode('\r\n'),
    ];
    final a = List<int>.generate(1000, (i) => i % 251);
    final b = List<int>.generate(37, (i) => 255 - i);
    final all = [...part(a), ...part(b)];
    final p = MjpegParser();
    final frames = [];
    for (var i = 0; i < all.length; i += 7) {
      frames.addAll(
        p.add(all.sublist(i, i + 7 > all.length ? all.length : i + 7)),
      );
    }
    expect(frames.length, 2);
    expect(frames[0], a);
    expect(frames[1], b);
  });
}
