# TravelTac Mobile

Aplicación turística Flutter para explorar atractivos publicados de Tacna.

## Conectar el catálogo público

1. Configura el proyecto de Supabase y ejecuta primero `../web-app/supabase/pois_setup.sql`.
2. Ejecuta `../web-app/supabase/public_catalog_read.sql` en Supabase SQL Editor. La política habilita solo lectura pública de POI publicados y sus categorías; mantiene las operaciones de categorías limitadas a administradores activos.
3. Ejecuta `../web-app/supabase/usage_stats_setup.sql` para habilitar el registro de vistas y reproducciones. El script requiere las tablas base y la función `traveltac_is_active_admin()` que crea `pois_setup.sql`.
3. Desde PowerShell, inicia la app con el lanzador que lee las variables ya configuradas en `web-app/.env`:

```powershell
.\run_with_supabase.ps1
```

El lanzador también acepta opciones de Flutter, por ejemplo `.\run_with_supabase.ps1 -d <device-id>`. Si prefieres ejecutar `flutter run` directamente, usa `--dart-define=SUPABASE_URL=...` y `--dart-define=SUPABASE_ANON_KEY=...`.

La clave anon/publishable es pública y visible en la app; las políticas RLS controlan el acceso. Nunca uses `service_role` ni claves secretas en `--dart-define`.

La sección **Explorar** obtiene categorías y puntos de `public.categorias` y `public.puntos_interes`. Solo presenta registros con `estado_publicacion = 'publicado'`; búsqueda por nombre, categoría y proximidad se aplican a ese catálogo. La proximidad usa las coordenadas guardadas en Supabase y solicita ubicación al dispositivo solo cuando se activa el filtro.

La pantalla **Inicio** obtiene sus categorías, recomendación y otros puntos del mismo catálogo publicado de Supabase. Si el catálogo está vacío o no se puede cargar, muestra ese estado sin sustituirlo por datos de muestra.

La sección **Mapa** muestra los puntos publicados de Supabase sobre un mapa interactivo de OpenStreetMap. Al abrirla, solicita permiso para seguir la ubicación del turista en tiempo real y muestra los atractivos dentro de 25 km; el botón de ubicación permite volver a centrar el mapa. Los mosaicos del mapa requieren conexión a internet.

## Preparar el contenido offline

Con conexión a internet y las variables de Supabase configuradas, abre **Offline** y selecciona **Descargar para usar sin conexión**. Se guarda el catálogo publicado, todas las imágenes y audioguías asociadas y un área de mapa alrededor del POI publicado cuyo nombre contiene «Miculla». La pantalla muestra el progreso de recursos y mosaicos, permite cancelar y puede reanudar una descarga incompleta; los archivos que ya existen se reutilizan.

El catálogo y los archivos multimedia se conservan en el almacenamiento privado de la app. Las fichas descargadas usan imágenes locales y la audioguía principal se reproduce desde el archivo local. La descarga necesita conexión y un POI de Miculla publicado en Supabase.

El mapa descargable usa mosaicos vectoriales de OpenFreeMap/OpenMapTiles, con datos de OpenStreetMap, en un radio de 3 km alrededor de Miculla y zoom 10–14. Se limita a 3.000 mosaicos y 50 MB por descarga y hace como máximo cuatro solicitudes en paralelo. Al completar el paquete, la pantalla **Mapa** usa los mosaicos locales y conserva la atribución visible. El resto del mapa continúa usando la capa online existente; la app no descarga masivamente mosaicos raster del servidor público de OpenStreetMap.

Para probar el mapa sin GPS, ejecútalo con `--dart-define=SIMULATE_LOCATION=true`. El mapa usará la posición `-17.8753113, -70.1041246` y un zoom de 17.5 (casi el máximo de 18). Combina esta opción con los `--dart-define` de Supabase si vas a usar el catálogo remoto.

Si faltan las variables de configuración, reinicia la app con los `--dart-define` indicados. Si Supabase no responde o las políticas RLS bloquean la lectura, Explorar muestra el error y permite reintentar; no sustituye el catálogo con datos de ejemplo.

Al abrir una ficha se registra una vista diaria del atractivo. Al iniciar la audioguía principal se registra una reproducción diaria para ese archivo multimedia y para su atractivo. Estos eventos requieren conexión a Supabase; las reproducciones individuales por archivo comienzan después de habilitar `usage_stats_setup.sql`.
