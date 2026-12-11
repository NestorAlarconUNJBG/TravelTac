# TravelTac
Un aplicativo que permite que alguien, que visita un lugar turístico, proporcione información clara y de interés, a través de una audioguía 

## Módulo de puntos de interés

El panel `/admin/pois` permite registrar, consultar, editar y eliminar puntos de interés, incluidos su código, nombre, descripción, historia, coordenadas, radio de activación y estado de publicación. El mapa utiliza Leaflet con mosaicos de OpenStreetMap; se puede elegir una ubicación haciendo clic en el mapa o arrastrando el marcador.

Para habilitar el CRUD en Supabase, ejecuta `supabase/pois_setup.sql` en el SQL Editor después de crear la tabla `public.puntos_interes` y el perfil de administradores `public.usuarios_admin`. El script concede permisos solo a usuarios autenticados con perfil de administrador activo.

## Administración de usuarios

La sección `/admin/usuarios` está disponible solo para perfiles activos con `rol = 'superadmin'`. Ejecuta `supabase/users_setup.sql` en el SQL Editor y promueve manualmente al menos una cuenta de confianza a `superadmin`.

Despliega la función con `supabase functions deploy manage-admin-users` y mantén habilitada la verificación JWT. La función usa `SUPABASE_SERVICE_ROLE_KEY` solo en el entorno servidor; nunca configures esa clave en variables `VITE_*` ni en el cliente. La creación de usuarios también crea su cuenta de Supabase Auth; actualizar una contraseña es opcional al editar.

## Reportes de uso

La sección `/admin/reportes-uso` muestra los atractivos más consultados y las audioguías más reproducidas durante los últimos 7, 30 o 90 días. Ejecuta `supabase/usage_stats_setup.sql` después de crear las tablas base y la función `traveltac_is_active_admin()`. El script crea el registro diario por archivo de audio y RPC seguras para incrementar vistas y reproducciones; solo administradores activos pueden consultar los reportes.

La app móvil registra una vista al abrir una ficha y una reproducción al iniciar una audioguía. El detalle individual por audioguía empieza a acumularse después de habilitar este script; los contadores históricos de audio guardados solo por atractivo no permiten atribuir reproducciones a un archivo específico.
