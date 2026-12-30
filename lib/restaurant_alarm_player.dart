import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// Sonido de pedido nuevo en Android y iPhone (en la web lo toca el navegador). Los archivos están
// en android/app/src/main/res/raw y en ios/Runner/Sounds; los trae tool/sincronizar_portal.py.

/// Solo el navegador puede bloquear el sonido; en el teléfono siempre se puede.
final ValueNotifier<bool> restaurantAlarmBlocked = ValueNotifier(false);

/// Con los avisos activos y la app en segundo plano suena el aviso, no la app: así no suenan los dos.
bool restaurantAlarmByNotification = false;

const _channel = MethodChannel('express_restaurante/alarma');
(String, bool)? _waiting;
AppLifecycleListener? _lifecycle;

void restaurantAlarmPlay(String sound, {bool loop = false}) {
  _lifecycle ??= AppLifecycleListener(onResume: () {
    final next = _waiting;
    _waiting = null;
    if (next != null) _call('play', {'sound': next.$1, 'loop': next.$2});
  });
  final state = WidgetsBinding.instance.lifecycleState;
  if (restaurantAlarmByNotification && state != null && state != AppLifecycleState.resumed) {
    _waiting = (sound, loop);
    return;
  }
  _call('play', {'sound': sound, 'loop': loop});
}

void restaurantAlarmStop() {
  _waiting = null;
  _call('stop');
}

/// Solo iPhone: deja listo el sonido del aviso de pedido nuevo con la app cerrada.
/// Con `null` el aviso suena como cualquier otro.
void restaurantAlarmNotificationSound(String? sound) =>
    _call('avisoSonido', {'sound': ?sound});

void _call(String method, [Map<String, Object>? args]) {
  _channel.invokeMethod<void>(method, args).catchError((_) {});
}
