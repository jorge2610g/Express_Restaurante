import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:express_restaurante/main.dart';
import 'package:express_restaurante/restaurant_order_alarm.dart';
import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

/// El proyecto de iPhone está en el repositorio: aquí se cuida lo que en Linux no se compila.
void main() {
  final plist = _read('ios/Runner/Info.plist');
  final project = _read('ios/Runner.xcodeproj/project.pbxproj');

  test('nombre, identificador y solo iPhone en vertical', () {
    expect(plist, contains('<string>Express Aliados</string>'));
    expect(project, contains('PRODUCT_BUNDLE_IDENTIFIER = com.expressdelivery.restaurante;'));
    expect(project, isNot(contains('expressRestaurante')));
    expect(project, isNot(contains('TARGETED_DEVICE_FAMILY = "1,2"')));
    expect(project, contains('TARGETED_DEVICE_FAMILY = 1;'));
    expect(plist, isNot(contains('UIInterfaceOrientationLandscape')));
  });

  test('el esquema de regreso es el mismo de Android', () {
    expect(plist, contains('<string>$aliadosLoginScheme</string>'));
    expect(plist, contains('<key>FlutterDeepLinkingEnabled</key>\n\t<false/>'));
  });

  test('entitlements y privacidad quedan dentro del proyecto', () {
    final entitlements = _read('ios/Runner/Runner.entitlements');
    expect(entitlements, contains('com.apple.developer.applesignin'));
    expect(entitlements, contains('aps-environment'));
    expect('CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'.allMatches(project), hasLength(3));
    expect(project, contains('PrivacyInfo.xcprivacy in Resources'));
    expect(project, contains('OrderAlarm.swift in Sources'));
  });

  test('cada sonido de pedido está en el iPhone y al día con el de Android', () {
    final origin = _read('ios/Runner/Sounds/origen.sha256');
    for (final (key, _, _) in restaurantAlarmSounds) {
      expect(File('ios/Runner/Sounds/pedido_$key.caf').existsSync(), isTrue, reason: key);
      expect(project, contains('pedido_$key.caf in Resources'));
      final mp3 = File('android/app/src/main/res/raw/pedido_$key.mp3').readAsBytesSync();
      expect(origin, contains('${sha256.convert(mp3)}  pedido_$key.mp3'), reason: key);
    }
  });

  test('el icono de la tienda no tiene transparencia', () {
    final png = File(
      'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png',
    ).readAsBytesSync();
    expect(ascii.decode(png.sublist(12, 16)), 'IHDR');
    expect(png[25], 2, reason: 'RGB sin canal alfa');
  });
}
