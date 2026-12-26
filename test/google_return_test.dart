import 'dart:io';

import 'package:express_restaurante/main.dart';
import 'package:flutter_test/flutter_test.dart';

/// Entrar con Google termina en Express Aliados, nunca en la web de pasajeros.
void main() {
  test('el regreso de Google se puede leer y lo recibe esta app', () {
    final link = Uri.parse('$aliadosLoginScheme://login-callback/?code=abc');
    expect(link.queryParameters['code'], 'abc');
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(
      manifest,
      contains(
        'android:scheme="$aliadosLoginScheme" android:host="login-callback"',
      ),
    );
    final source = File('lib/main.dart').readAsStringSync();
    expect(source, contains('redirectTo: aliadosGoogleReturnUrl'));
    expect(
      aliadosGoogleReturnUrl,
      'https://expressviajes.online/aliados/entrar/',
    );
  });
}
