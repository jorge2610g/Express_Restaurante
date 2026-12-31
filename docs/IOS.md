# Express Aliados en iPhone

El proyecto está en `ios/` (bundle `com.expressdelivery.restaurante`, solo iPhone, vertical, iOS 15 o
superior). A diferencia de Express, aquí no se regenera en CI: se edita en el repositorio.

## Qué hay

- Ingreso con correo, Google y Apple. Google vuelve por `com.expressdelivery.restaurante://login-callback/`.
- Alarma de pedido (`ios/Runner/OrderAlarm.swift`) y sonidos `.caf` en `ios/Runner/Sounds`
  (los genera `tool/sincronizar_portal.py` con ffmpeg).
- Avisos: el servidor manda el aviso ya armado; la app no arma otro en segundo plano. El sonido
  del pedido nuevo es `pedido_aviso.caf`, que la app copia en `Library/Sounds` según el elegido.

## Eliminar la cuenta (exigencia de Apple)

- Hecho: con la sesión abierta, menú → «Eliminar mi cuenta» borra la cuenta desde la app (Edge
  `merchant-account-delete`, en `jorge2610g/Expressdelivery`).
- Pendiente, cuando exista la cuenta de Apple: revocar el token de «Iniciar sesión con Apple» al
  borrar la cuenta.

## Cómo compilar

- Cada PR que toca `ios/`, `pubspec.*` o el workflow compila en macOS sin firma
  (`.github/workflows/build-ios.yml`).
- A mano: «Run workflow» firma y deja el IPA si están los secretos; `subir_testflight` solo con orden
  del propietario.
- La firma la prepara `tool/ios/preparar_firma.py` (igual al de Expressdelivery): crea el perfil de App
  Store en cada build y lo aplica solo a la app. Necesita además `IOS_DISTRIBUTION_CERT_BASE64` y
  `IOS_DISTRIBUTION_CERT_PASSWORD` (certificado en `.p12` 3DES/SHA1; vence el 2027-12-31).
- En un Mac: `flutter pub get && bash tool/firebase_config.sh ios && flutter build ios --release --dart-define-from-file=ios/Flutter/firebase_ios.json`.

## Pasos del propietario (con la cuenta de Apple activa)

1. Apple Developer: App ID `com.expressdelivery.restaurante` con «Sign in with Apple» y «Push Notifications»;
   crear una clave APNs (.p8).
2. Firebase: registrar la app iOS con ese bundle y subir la clave APNs.
3. Supabase Auth: añadir `com.expressdelivery.restaurante://login-callback/` a las Redirect URLs y
   `com.expressdelivery.restaurante` a los Client IDs del proveedor Apple.
4. App Store Connect: crear la app, una clave API y los secretos `APP_STORE_CONNECT_KEY_ID`,
   `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_PRIVATE_KEY` y `APPLE_TEAM_ID` en este repositorio.
5. Para la revisión de Apple: una cuenta de comercio de prueba con datos.

## Pendiente y límites

- Impresora: solo de red (Wi-Fi o cable); Bluetooth y USB son solo de Android.
- El aviso con la app cerrada suena una vez (unos 9 segundos), no se repite, y el silencio del iPhone lo
  calla. La alarma con la app abierta sí suena en silencio, pero al volumen que tenga el teléfono.
- Nada de esto se ha probado en un iPhone.
