import 'package:express_restaurante/restaurant_courier_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final token = 'ab' * 32;
  Map<String, dynamic> row(String? trip) => {
        'id': 'r$trip',
        'ride_request_id': 'x',
        'customer_name': 'Camila',
        'customer_phone': '+56 912345678',
        'destination_address': 'Los Cóndores 100',
        'service_type': 'deliver_only',
        'delivery_fee': 1500,
        'currency': 'CLP',
        'created_at': '2026-12-23T12:00:00Z',
        'status': trip == null ? 'searching' : 'driver_selected',
        'expires_at': '2099-01-01T00:00:00Z',
        'trip_status': trip,
        'driver_name': 'Pedro',
      };

  test('mensaje y WhatsApp', () {
    final text = courierShareText(row('in_progress'), token);
    expect(text, contains('https://expressviajes.online/?trip_share=$token'));
    expect(text, contains('Descarga la app: $expressPlayStoreUrl'));
    expect(text.indexOf('trip_share'), lessThan(text.indexOf('play.google')));
    final uri = courierShareWhatsApp(row('in_progress'), text);
    expect(uri.path, '/56912345678');
    expect(uri.queryParameters['text'], text);
    // Sin código de país no se adivina: WhatsApp pide elegir el contacto.
    expect(courierShareWhatsApp({'customer_phone': '912345678'}, 'x').path, '/');
  });

  Future<void> phone(WidgetTester tester, Widget child,
      {double width = 360}) async {
    tester.view.physicalSize = Size(width, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: child));
    await tester.pump();
  }

  for (final (trip, shows) in [
    (null, false),
    ('driver_assigned', true),
    ('driver_waiting', true),
    ('in_progress', true),
  ]) {
    testWidgets('botón con viaje $trip: $shows', (tester) async {
      await phone(
        tester,
        Scaffold(
          body: RestaurantCourierRequestsPage(
              merchantId: 'm', debugRows: [row(trip)]),
        ),
        // La fila de «Cancelar solicitud» no cabe con la letra cuadrada de las pruebas.
        width: trip == null ? 700 : 360,
      );
      expect(find.text('Compartir seguimiento'),
          shows ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('ventana: WhatsApp y copiar', (tester) async {
    await phone(tester,
        Scaffold(body: CourierShareDialog(row: row('in_progress'), token: token)));
    expect(find.text('Enviar por WhatsApp'), findsOneWidget);
    expect(find.text('Copiar mensaje'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
