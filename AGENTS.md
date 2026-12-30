# AGENTS.md — Express Aliados (antes Express Restaurante)

## DIRECTIVA PRIORITARIA DEL PROPIETARIO (2026-10-26): MISMO BACKEND, CONTEXTO POR CUENTA
- Esta aplicación sigue siendo el producto Android del comercio; no es la app del repartidor ni reemplaza los flujos de Express.
- Restaurante, Express y Admin consumen la misma configuración canónica de ciudades, zonas, cobertura y servicios. No crear catálogos o zonas duplicados para QA.
- El contexto Preview/Producción se asigna por la cuenta autenticada en el backend. Pedidos, pagos, liquidaciones y trazabilidad mantienen el contexto de esa cuenta y no se cruzan con cuentas del otro entorno.
- Mantener la seguridad en RLS/RPC/Edge Functions además de la interfaz. No introducir una selección local de entorno que pueda falsificar la identidad asignada.
- No activar servicios comerciales por zona ni cambiar pagos reales debido a una versión o build.
- Antes de alterar el modelo, leer `docs/UNIFIED_ACCOUNT_ENVIRONMENT_HANDOFF_20261026.md` y el mismo archivo en `jorge2610g/Expressdelivery` y `jorge2610g/Adminexpress`.
- No editar migraciones aplicadas ni eliminar historial. Usar migraciones nuevas y conservar compatibilidad hasta verificar clientes y backend.

## Regla del propietario: toda versión va a la prueba interna (2026-12-27)
- Toda versión que se genere se sube a la prueba interna de Google Play. El APK para instalar a mano es solo un extra.
- «Genera APK» es un solo paso: subir la versión en `pubspec.yaml` y cambiar `.github/release-request.json` en `main` con `accion: "aab"` y `notas` (1 a 500 caracteres, texto simple para Google Play). Se compilan el AAB y el APK; después, el paso normal para subirlo a la prueba interna es cambiar `.github/play-restaurante-subir.json` en `jorge2610g/Expressdelivery`. La revisión programada de ese repositorio es solo un respaldo, que GitHub atrasa horas.
- La revisión programada solo toma lo lanzado por push a `main` (no con «Run workflow»). Si la subida falla, se ve en «Subir Express Aliados a prueba interna» de Expressdelivery.
- Nunca Producción sin una orden aparte del propietario.

## «Genera APK» es un solo paso (propietario, 2026-12-27)
Se genera el APK de cada app que toca el cambio, sin que tenga que nombrarlas, y cada una llega sola a su destino:
- Express (pasajeros y conductores) y Express Aliados (restaurantes): Prueba interna de Google Play.
- Express Admin (Adminexpress): se ofrece como actualización dentro de la propia app, con `accion: "apk"` y novedades; no va a Google Play.
- Producción, actualización crítica y avisos siguen exigiendo una orden aparte.

## Pantallas compartidas con la web
- iPhone: el proyecto `ios/` se edita aquí (no se regenera); ver `docs/IOS.md`.
- Las pantallas se cambian en `jorge2610g/Expressdelivery` y se traen con `tool/sincronizar_portal.py`; no se editan aquí a mano.

## Mapa del código y skills (propietario, 2026-12-27)
- **Consultar el mapa del código antes de cambiar algo.** Toda sesión usa la skill `mapa-codigo` (`python3 scripts/mapa_codigo/mapa.py buscar|ver|impacto …`) para ir al archivo concreto y ver qué puede dañarse, sin leer archivos enteros. Con `--todos` une Expressdelivery, Adminexpress y Express_Restaurante: usarlo al tocar la base de datos o una Edge Function. Es una guía: se confirma en el código. Graphify se instala solo al abrir una sesión en la nube (`.claude/hooks/session-start.sh`).
- **Mantener el mapa al día en cada cambio (propietario, 2026-12-27).** Todo lo que se agregue, mejore o quite, sea de pasajero, conductor, restaurante o admin, queda reflejado en el mapa en el mismo PR. Las pantallas y servicios se leen solos: al terminar, comprobar con `mapa.py buscar` que lo nuevo sale y lo quitado no. Con una migración nueva: `mapa.py actualizar`, incluir `base_datos.json` y comprobar con `mapa.py revisar`; si es de Expressdelivery, repetirlo en los otros dos repositorios. Antes de consultar, traer lo último de `main`. Pasos en la skill `mapa-codigo`.
- **Las skills del proyecto van en el repositorio**, en `.claude/skills/<nombre>/SKILL.md`: así las tienen todas las sesiones. Las de la cuenta del propietario ya llegan solas y no se copian aquí.
