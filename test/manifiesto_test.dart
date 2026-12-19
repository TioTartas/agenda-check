import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el manifiesto principal declara el permiso INTERNET', () {
    final texto = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      texto,
      contains('<uses-permission android:name="android.permission.INTERNET"'),
    );
  });
}
