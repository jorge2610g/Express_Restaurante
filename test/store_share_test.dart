import 'package:express_restaurante/restaurant_store_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Compartir mi menú: enlace propio, sin descarga en el teléfono',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: StoreShareButton(merchantId: 'm1', debugLink: {
          'slug': 'pizza-tattu',
          'name': 'Pizza Tattu',
          'open': true,
        }),
      ),
    ));
    await tester.tap(find.text('Compartir mi menú'));
    await tester.pumpAndSettle();
    expect(find.text('expressviajes.online/local/pizza-tattu'), findsOneWidget);
    expect(find.text('Enviar por WhatsApp'), findsOneWidget);
    expect(find.text('Descargar QR'), findsNothing);
    expect(storeShareText('Pizza Tattu', 'pizza-tattu'),
        contains('https://expressviajes.online/local/pizza-tattu'));
  });
}
