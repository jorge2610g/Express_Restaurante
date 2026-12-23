# Express Restaurante

Aplicación Android independiente para que los restaurantes gestionen pedidos de Express. Comparte el backend Supabase y las pantallas de comercio del portal existente en `https://expressviajes.online/restaurantes/`.

## Funciones

- Ingreso con correo y contraseña, y «¿Olvidaste tu contraseña?». Igual que en la web, también se entra con Google. No hay registro propio (`lib/restaurant_portal_flags.dart`): las cuentas las crea Express desde el panel de administración, y una cuenta sin acceso ve «Esta cuenta no tiene acceso de restaurante.»
- **Impresión directa de la boleta** por Bluetooth, Wi-Fi o cable de red (puerto 9100) y cable USB: automática, preguntando o solo desde el pedido, en papel de 80 o 58 mm. Se configura en el botón de la impresora, arriba.
- Selección entre los restaurantes vinculados a una cuenta aprobada.
- Portal completo del restaurante (mismo diseño y reglas que `https://expressviajes.online/restaurantes/`): inicio con resumen, pedidos, productos con opciones y descuentos, categorías, horarios, balance, pagos, reportes, reseñas, perfil y soporte.
- Locales que solo piden repartidor: **Solicitar repartidor** (dirección con sugerencias, ruta y delivery calculados por el sistema, cobro pedido + delivery con vuelto, o solo entregar sin cobro al cliente), **Mis solicitudes** con filtros por estado (en proceso, completadas, canceladas, sin repartidor) y un perfil simple (nombre, correo, costo del delivery y ubicación del local).
- Avisos dentro de la app (mensaje y sonido del sistema) cuando llega un pedido o cambia el estado de una solicitud de repartidor, mientras la app está abierta.
- Catálogo con fotos desde la galería, disponibilidad de productos y estado de apertura.
- Liquidaciones semanales y envío de comprobantes.

El Android application ID es `online.expressviajes.express_restaurante`, separado de `com.express.usuario1`. Las operaciones usan los RPC existentes; Supabase conserva la autorización por cuenta, comercio y entorno. No se copian secretos ni se crea otro backend.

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

La versión Release requiere un keystore propio configurado fuera del repositorio. El acceso por enlace/OAuth usa `online.expressviajes.express_restaurante://login-callback/`; ese callback debe estar permitido en Auth de Supabase antes de lanzar, porque el ingreso con Google está encendido.

## Estado

El análisis, las pruebas y la compilación de Android se ejecutan en GitHub Actions para cada cambio. No se ha probado en un teléfono ni con una impresora real. Las notificaciones push con la app cerrada no están configuradas (los avisos funcionan con la app abierta). Por lo mismo, la impresión automática necesita la app abierta. En el teléfono el reporte se copia al portapapeles. La impresión nativa está en `ReceiptPrinter.kt` (canal `express/printer`); la de red, en `restaurant_print_link_io.dart`. No se publicó en Play Store.

Los conductores de restaurantes usan la app Express existente y sus pantallas actuales, con permiso `market`; no necesitan una aplicación de repartidor separada.
