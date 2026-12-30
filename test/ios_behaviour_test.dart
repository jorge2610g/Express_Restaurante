import 'package:express_restaurante/auth_apple_nonce.dart';
import 'package:express_restaurante/main.dart';
import 'package:express_restaurante/restaurant_apple_login.dart';
import 'package:express_restaurante/restaurant_push.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> login(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: RestaurantPortalLogin()));
  }

  testWidgets(
    'en iPhone se entra también con Apple y Google vuelve al esquema de la app',
    (tester) async {
      await login(tester);
      expect(find.text('Ingresar con Google'), findsOneWidget);
      expect(find.byType(RestaurantAppleButton), findsOneWidget);
      expect(aliadosGoogleRedirect, 'com.expressdelivery.restaurante://login-callback/');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'en Android no cambia nada',
    (tester) async {
      await login(tester);
      expect(find.text('Ingresar con Google'), findsOneWidget);
      expect(find.byType(RestaurantAppleButton), findsNothing);
      expect(aliadosGoogleRedirect, aliadosGoogleReturnUrl);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  test('el nonce de Apple viaja con su huella', () {
    final raw = expressAppleRawNonce();
    expect(raw, hasLength(32));
    expect(expressAppleNonceHash('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });

  test('sin datos completos de Firebase no hay avisos en iPhone', () {
    expect(restaurantIosFirebaseOptions(), isNull);
    expect(restaurantIosFirebaseOptions(apiKey: 'a', appId: 'b', senderId: 'c'), isNull);
    final options = restaurantIosFirebaseOptions(apiKey: 'a', appId: 'b', senderId: 'c', projectId: 'd');
    expect(options?.iosBundleId, 'com.expressdelivery.restaurante');
  });

  test('tocar un aviso abre su pedido, menos el de pedido nuevo', () {
    addTearDown(() => restaurantPushOrder.value = null);
    restaurantPushTapped('new', 'a1');
    restaurantPushTapped('close', 'a1');
    restaurantPushTapped('chat', '');
    restaurantPushTapped(null, 'a1');
    expect(restaurantPushOrder.value, isNull);
    restaurantPushTapped('chat', 'a1');
    expect(restaurantPushOrder.value, 'a1');
  });
}
