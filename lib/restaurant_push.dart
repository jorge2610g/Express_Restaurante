import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/supabase_client.dart';
import 'restaurant_alarm_player.dart';
import 'restaurant_apple_login.dart' show restaurantOnIos;
import 'restaurant_order_alarm.dart';

// Avisos con la app cerrada. En Android el servidor manda solo datos (función merchant-push) y aquí
// se arma el aviso con el sonido elegido por el local; el de pedido nuevo se repite hasta atenderlo.
// En iPhone el aviso llega visible y armado desde el servidor: aquí no se arma otro.

final _notifications = FlutterLocalNotificationsPlugin();
String? _token;
StreamSubscription<String>? _refresh;
bool _ready = false;
// Solo iPhone: el token de Apple puede tardar; se reintenta al volver a la app.
bool _wanted = false, _starting = false;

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

/// Datos públicos de Firebase para iPhone. Los pone tool/firebase_config.sh al compilar;
/// sin ellos la app funciona sin avisos.
@visibleForTesting
FirebaseOptions? restaurantIosFirebaseOptions({
  String apiKey = const String.fromEnvironment('IOS_FIREBASE_API_KEY'),
  String appId = const String.fromEnvironment('IOS_FIREBASE_APP_ID'),
  String senderId = const String.fromEnvironment('IOS_FIREBASE_MESSAGING_SENDER_ID'),
  String projectId = const String.fromEnvironment('IOS_FIREBASE_PROJECT_ID'),
}) {
  if (apiKey.isEmpty || appId.isEmpty || senderId.isEmpty || projectId.isEmpty) return null;
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: senderId,
    projectId: projectId,
    iosBundleId: 'com.expressdelivery.restaurante',
  );
}

@pragma('vm:entry-point')
Future<void> restaurantPushBackground(RemoteMessage message) async {
  await _initNotifications();
  await _show(message.data);
}

Future<void> _initNotifications({void Function(NotificationResponse)? onTap}) =>
    _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_aviso'),
        // El permiso se pide después, con la cuenta del local ya validada.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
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
    notificationDetails: NotificationDetails(android: details, iOS: const DarwinNotificationDetails()),
    payload: '$kind:$order',
  );
}

void _tapped(String? payload) {
  final parts = (payload ?? '').split(':');
  if (parts.length == 2) restaurantPushTapped(parts[0], parts[1]);
}

/// Tocaron un aviso. El pedido nuevo ya tapa el portal con «¡Pedido nuevo!»; lo demás abre su pedido.
@visibleForTesting
void restaurantPushTapped(Object? kind, Object? order) {
  final id = order?.toString() ?? '';
  if (id.isEmpty || kind == null || kind == 'new' || kind == 'close') return;
  restaurantPushOrder.value = id;
}

void _opened(RemoteMessage message) => restaurantPushTapped(message.data['kind'], message.data['order_id']);

/// Solo iPhone: el aviso lo arma el servidor con un nombre de sonido fijo; aquí se le pone
/// detrás el que eligió el local.
Future<void> _syncPushSound() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('restaurant_sound_kind');
  final sound = restaurantAlarmSounds.firstWhere((s) => s.$1 == saved, orElse: () => restaurantAlarmSounds.first);
  restaurantAlarmNotificationSound((prefs.getBool('restaurant_sound') ?? true) ? sound.$1 : null);
}

/// Se llama con la cuenta del local ya validada. Nunca impide usar la app.
Future<void> restaurantPushStart() async {
  if (_starting) return;
  _starting = true;
  try {
    final ios = restaurantOnIos;
    if (!_ready) {
      final options = ios ? restaurantIosFirebaseOptions() : null;
      if (ios && options == null) return;
      await Firebase.initializeApp(options: options);
      await _initNotifications(onTap: (r) => _tapped(r.payload));
      final launch = await _notifications.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _tapped(launch!.notificationResponse?.payload);
      if (ios) {
        // El aviso del servidor se toca con la app en segundo plano o cerrada.
        FirebaseMessaging.onMessageOpenedApp.listen(_opened);
        final initial = await FirebaseMessaging.instance.getInitialMessage();
        if (initial != null) _opened(initial);
      } else {
        FirebaseMessaging.onBackgroundMessage(restaurantPushBackground);
      }
      // Con la app a la vista, el pedido nuevo ya sale en pantalla y suena desde ahí.
      FirebaseMessaging.onMessage.listen((m) {
        if (m.data['kind'] != 'new') unawaited(_show(m.data));
      });
      AppLifecycleListener(
        onInactive: ios ? () => unawaited(_syncPushSound()) : null,
        onResume: () {
          unawaited(_notifications.cancelAll());
          if (ios && _wanted && _token == null) unawaited(restaurantPushStart());
        },
      );
      _ready = true;
    }
    _wanted = true;
    await _notifications.cancelAll();
    final bool allowed;
    if (ios) {
      await _syncPushSound();
      final status = (await FirebaseMessaging.instance.requestPermission()).authorizationStatus;
      allowed = status == AuthorizationStatus.authorized || status == AuthorizationStatus.provisional;
      // Sin el token de Apple, Firebase no puede dar el suyo.
      var apns = await FirebaseMessaging.instance.getAPNSToken();
      for (var i = 0; apns == null && i < 10; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        apns = await FirebaseMessaging.instance.getAPNSToken();
      }
      if (apns == null) return;
    } else {
      allowed = await _notifications
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    }
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return;
    await _register(token);
    restaurantAlarmByNotification = allowed;
    _refresh ??= FirebaseMessaging.instance.onTokenRefresh.listen((t) => unawaited(_register(t).catchError((_) {})));
  } catch (e) {
    debugPrint('Avisos no disponibles: $e');
  } finally {
    _starting = false;
  }
}

Future<void> _register(String token) async {
  await supabase.rpc('merchant_push_register_v1', params: {'p_token': token});
  _token = token;
}

/// Antes de cerrar sesión: este teléfono deja de recibir avisos del local.
Future<void> restaurantPushStop() async {
  _wanted = false;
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
  _wanted = false;
  if (!_ready) return;
  await _notifications.cancelAll();
  await FirebaseMessaging.instance.deleteToken();
}
