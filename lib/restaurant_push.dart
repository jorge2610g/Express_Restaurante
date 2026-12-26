import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/supabase_client.dart';
import 'restaurant_alarm_player.dart';
import 'restaurant_order_alarm.dart';

// Avisos con la app cerrada. El servidor manda solo datos (función merchant-push) y aquí se arma el
// aviso con el sonido elegido por el local; el de pedido nuevo se repite hasta atenderlo.

final _notifications = FlutterLocalNotificationsPlugin();
String? _token;
StreamSubscription<String>? _refresh;
bool _ready = false;

/// Pedido que se tocó en un aviso y todavía no se abrió.
final ValueNotifier<String?> restaurantPushOrder = ValueNotifier(null);

/// Un aviso por pedido y tipo. El mismo número con la app abierta o cerrada (hashCode cambia).
@visibleForTesting
int restaurantPushId(String orderId, String kind) {
  var hash = 17;
  for (final unit in '$orderId/$kind'.codeUnits) {
    hash = (hash * 31 + unit) & 0x7fffffff;
  }
  return hash;
}

@pragma('vm:entry-point')
Future<void> restaurantPushBackground(RemoteMessage message) async {
  await _initNotifications();
  await _show(message.data);
}

Future<void> _initNotifications({void Function(NotificationResponse)? onTap}) =>
    _notifications.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_aviso')),
      onDidReceiveNotificationResponse: onTap,
    );

Future<void> _show(Map<String, dynamic> data) async {
  final kind = data['kind']?.toString() ?? '', order = data['order_id']?.toString() ?? '';
  if (order.isEmpty) return;
  if (kind == 'close' || kind == 'cancelled') {
    await _notifications.cancel(id: restaurantPushId(order, 'new'));
    if (kind == 'close') return;
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  final rings = kind == 'new' && (prefs.getBool('restaurant_sound') ?? true);
  final saved = prefs.getString('restaurant_sound_kind');
  final sound = restaurantAlarmSounds.firstWhere((s) => s.$1 == saved, orElse: () => restaurantAlarmSounds.first);
  final details = rings
      ? AndroidNotificationDetails(
          // Android fija el sonido al crear el canal: uno por sonido.
          'pedidos_${sound.$1}',
          'Pedidos nuevos · ${sound.$2}',
          channelDescription: 'Suena fuerte hasta que atiendas el pedido.',
          importance: Importance.max,
          priority: Priority.max,
          sound: RawResourceAndroidNotificationSound('pedido_${sound.$1}'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          additionalFlags: Int32List.fromList([4]), // FLAG_INSISTENT: repite el sonido.
          vibrationPattern: Int64List.fromList([0, 600, 300, 600]),
        )
      : const AndroidNotificationDetails(
          'avisos',
          'Mensajes, comprobantes y cancelaciones',
          importance: Importance.max,
          priority: Priority.high,
          visibility: NotificationVisibility.public,
        );
  await _notifications.show(
    id: restaurantPushId(order, kind),
    title: data['title']?.toString(),
    body: data['body']?.toString(),
    notificationDetails: NotificationDetails(android: details),
    payload: '$kind:$order',
  );
}

void _tapped(String? payload) {
  final parts = (payload ?? '').split(':');
  // El pedido nuevo ya tapa el portal con «¡Pedido nuevo!»; lo demás abre su pedido.
  if (parts.length == 2 && parts[0] != 'new') restaurantPushOrder.value = parts[1];
}

/// Se llama con la cuenta del local ya validada. Nunca impide usar la app.
Future<void> restaurantPushStart() async {
  try {
    if (!_ready) {
      await Firebase.initializeApp();
      await _initNotifications(onTap: (r) => _tapped(r.payload));
      final launch = await _notifications.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _tapped(launch!.notificationResponse?.payload);
      FirebaseMessaging.onBackgroundMessage(restaurantPushBackground);
      // Con la app a la vista, el pedido nuevo ya sale en pantalla y suena desde ahí.
      FirebaseMessaging.onMessage.listen((m) {
        if (m.data['kind'] != 'new') unawaited(_show(m.data));
      });
      AppLifecycleListener(onResume: () => unawaited(_notifications.cancelAll()));
      _ready = true;
    }
    await _notifications.cancelAll();
    final allowed = await _notifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;
    await _register(token);
    restaurantAlarmByNotification = allowed ?? false;
    _refresh ??= FirebaseMessaging.instance.onTokenRefresh.listen((t) => unawaited(_register(t).catchError((_) {})));
  } catch (e) {
    debugPrint('Avisos no disponibles: $e');
  }
}

Future<void> _register(String token) async {
  await supabase.rpc('merchant_push_register_v1', params: {'p_token': token});
  _token = token;
}

/// Antes de cerrar sesión: este teléfono deja de recibir avisos del local.
Future<void> restaurantPushStop() async {
  restaurantAlarmStop();
  restaurantAlarmByNotification = false;
  await _refresh?.cancel();
  _refresh = null;
  final token = _token;
  _token = null;
  if (token == null) return;
  try {
    await supabase.rpc('merchant_push_unregister_v1', params: {'p_token': token}).timeout(const Duration(seconds: 5));
    await _notifications.cancelAll();
  } catch (_) {}
}

/// Con la sesión ya cerrada en el servidor no se puede dar de baja el aviso allá:
/// se borra el token en el teléfono para que no sigan llegando pedidos del local.
Future<void> restaurantPushForget() async {
  if (!_ready) return;
  await _notifications.cancelAll();
  await FirebaseMessaging.instance.deleteToken();
}
