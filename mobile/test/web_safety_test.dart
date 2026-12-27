import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// On the web, `-1 << 20` evaluates to 4293918720 (dart2js shifts are unsigned),
/// which once silently broke every board-game bot in the browser. Score bounds
/// must be plain literals.
void main() {
  test('no negative bit-shift constants in app code', () {
    final offenders = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'-\s*1\s*<<').hasMatch(lines[i])) offenders.add('${file.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });
}
