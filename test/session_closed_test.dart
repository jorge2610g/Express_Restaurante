import 'package:express_restaurante/core/session_closed_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// La sesión cerrada desde el servidor saca de la app y avisa, una sola vez.
void main() {
  testWidgets('session_closed cierra la sesión y vuelve al inicio', (
    tester,
  ) async {
    String? token = 't1';
    var signOuts = 0, stopped = 0;
    final guard = SessionClosedGuard(
      currentToken: () => token,
      localSignOut: () async {
        signOuts++;
        token = null;
      },
      ping: () async {},
      expired: () => const Stream<void>.empty(),
      replaced: () => const Stream<void>.empty(),
    );
    final nav = GlobalKey<NavigatorState>();
    final messenger = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        scaffoldMessengerKey: messenger,
        home: const Scaffold(body: Text('Ingreso')),
      ),
    );
    guard.attach(
      navigatorKey: nav,
      messengerKey: messenger,
      beforeSignOut: [() async => stopped++],
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Pedido')),
      ),
    );
    await tester.pumpAndSettle();

    var status = 500;
    final client = SessionClosedHttpClient(
      MockClient(
        (_) async => http.Response('{"message":"session_closed"}', status),
      ),
      guard: guard,
    );
    Future<void> ask() => client.get(
      Uri.parse('https://x.supabase.co/rest/v1/rpc/y'),
      headers: {'Authorization': 'Bearer t1'},
    );
    // Otro error del servidor no saca a nadie.
    await tester.runAsync(ask);
    expect(signOuts, 0);

    status = 401;
    final asked = ask();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await asked;
    expect(signOuts, 1);
    expect(stopped, 1);
    expect(find.text('Ingreso'), findsOneWidget);
    expect(find.text('Pedido'), findsNothing);
    expect(find.text(kSessionClosedNotice), findsOneWidget);
    guard.detach();
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });
}
