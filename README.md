# Express Aliados

Aplicación Android independiente para que los restaurantes gestionen pedidos de Express. Comparte el backend Supabase y las pantallas de comercio del portal existente en `https://expressviajes.online/restaurantes/`. Hasta el 2026-12-25 se llamó Express Restaurante; el identificador, la firma y el repositorio no cambian.

## Funciones

- Ingreso con correo y contraseña, y «¿Olvidaste tu contraseña?». Igual que en la web, también se entra con Google. No hay registro propio (`lib/restaurant_portal_flags.dart`): las cuentas las crea Express desde el panel de administración, y una cuenta sin acceso ve «Este correo no está registrado como restaurante. Entra con otra cuenta o pide a Express que registre tu local.»
- **Impresión directa de la boleta** por Bluetooth, Wi-Fi o cable de red (puerto 9100) y cable USB: automática, preguntando o solo desde el pedido, en papel de 80 o 58 mm. Se configura en el botón de la impresora, arriba.
- Selección entre los restaurantes vinculados a una cuenta aprobada.
- Portal completo del restaurante (mismo diseño y reglas que `https://expressviajes.online/restaurantes/`): inicio con resumen, pedidos, productos con opciones y descuentos, categorías, horarios, balance, pagos, reportes, reseñas, perfil y soporte.
- Locales que solo piden repartidor: **Solicitar repartidor** (dirección con sugerencias, ruta y delivery calculados por el sistema, cobro pedido + delivery con vuelto, o solo entregar sin cobro al cliente), **Mis solicitudes** con filtros por estado (en proceso, completadas, canceladas, sin repartidor) y un perfil simple (nombre, correo, costo del delivery y ubicación del local).
- Al terminar una solicitud o un pedido, su detalle muestra la foto de la entrega que tomó el repartidor.
- Empresas de envíos (categoría «Empresas de envíos»): tablero, **Nuevo envío**, **Mis envíos** con seguimiento, fotos al recoger y al entregar, enlace para el destinatario, direcciones de recogida y reportes.
- Pedido nuevo: tapa la pantalla y suena en bucle hasta aceptarlo, con seis sonidos para elegir. Con la app cerrada avisa por Firebase de pedidos, comprobantes, cancelaciones y mensajes del cliente.
- «Política de privacidad» y «Eliminar mi cuenta» en el ingreso y al pie del menú. La app no borra nada: explica qué se elimina y abre la página donde se pide.
- Asignación de repartidor automática o manual, cancelar con motivo, y datos y chat del cliente en cada pedido.
- Al cancelar un pedido pagado por Mercado Pago muestra si la devolución es automática; con repartidor el local elige si reembolsa.
- Catálogo con fotos desde la galería, disponibilidad de productos y estado de apertura.
- Balance según el país: en Chile el local paga a la cuenta de Express y sube su comprobante; en Bolivia sube su QR y Express le paga en cada corte (el día lo elige Express).

El Android application ID es `com.expressdelivery.restaurante` (el de la ficha de Google Play), separado de `com.express.usuario1`. Las operaciones usan los RPC existentes; Supabase conserva la autorización por cuenta, comercio y entorno. No se copian secretos ni se crea otro backend.

## Misma interfaz que la web

Las pantallas son las del portal web. Se cambian en `jorge2610g/Expressdelivery` y se traen con:

```sh
python3 -I tool/sincronizar_portal.py /ruta/a/Expressdelivery            # copia
python3 -I tool/sincronizar_portal.py /ruta/a/Expressdelivery --revisar  # dice qué difiere
```

No se editan aquí a mano. Los archivos propios de esta app están listados al inicio del script. La maqueta de las dos vistas está en `docs/maquetas/flujo-restaurante/` de Expressdelivery.

## Compilar y revisar

```sh
flutter pub get
flutter analyze --no-pub --no-fatal-infos
flutter test --no-pub
flutter build apk --debug --target-platform android-arm64
```

La versión firmada la compila `.github/workflows/android-release.yml` al cambiar `.github/release-request.json` en `main` con `accion: "aab"` y `notas` (texto para Google Play, hasta 500 caracteres). Genera el AAB y el APK (extra para instalar a mano). Después, el paso normal para subirlo a la prueba interna es cambiar `.github/play-restaurante-subir.json` en `jorge2610g/Expressdelivery`. La revisión programada de ese repositorio es solo un respaldo, que GitHub atrasa horas. Producción exige una orden aparte. Cada versión nueva lleva un número que no se haya usado en Play, en `pubspec.yaml`. La firma se guarda fuera del repositorio (`merchant-build-worker` de Supabase). El acceso por enlace/OAuth usa `online.expressviajes.express_restaurante://login-callback/`; ese callback debe estar permitido en Auth de Supabase antes de lanzar, porque el ingreso con Google está encendido.

## iPhone

Programada en `ios/`, sin publicar y sin probar en un teléfono. Cómo compilar, pasos pendientes y límites en [`docs/IOS.md`](docs/IOS.md).

## Estado

El análisis, las pruebas y la compilación de Android se ejecutan en GitHub Actions para cada cambio. Versión de este código: **2.0.14 (2014)**, 31 de diciembre de 2026, para la prueba interna de Google Play. «Eliminar mi cuenta» borra la cuenta dentro de la app. «Nuevo producto» abre el editor completo (foto, descuento, variantes y extras) y los horarios pueden cerrar a las 00:00 o de madrugada; falta probarlo en teléfono. Falta probar en teléfono los avisos con la app cerrada (`restaurant_push.dart`) y la impresión con una impresora real. La impresión automática necesita la app abierta. En el teléfono el reporte se copia al portapapeles. La impresión nativa está en `ReceiptPrinter.kt` (canal `express/printer`); la de red, en `restaurant_print_link_io.dart`.

Los conductores de restaurantes usan la app Express existente y sus pantallas actuales, con permiso `market`; no necesitan una aplicación de repartidor separada.
