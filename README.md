# control_ventas_app

App Flutter (Android-first) que reutiliza la **misma fuente de datos Supabase** que la
web Angular `control-ventas`. Misma tabla `ventas`, misma RPC `listar_anios_dataset`,
mismas reglas de negocio. Pensada para insertar y consultar contra el mismo backend.

## Vistas implementadas

- **Equipo** — rendimiento por vendedor.
  - *Admin*: resumen del equipo (Excelente/Bueno/Regular/Bajo) + tarjetas por vendedor
    con ranking, ventas, margen, barra "vs Top" y clientes. Tocar abre el detalle con
    el gráfico de ventas por mes.
  - *Vendedor*: entra directo a **su propio detalle** (ventas, margen, cartera, líneas
    y gráfico mensual).
- **Ventas** — KPIs (total, transacciones, promedio/doc) + buscador y filtros
  (vendedor, sucursal, mes, tipo) + listado paginado. El vendedor solo ve sus líneas.
- **Clientes** — KPIs (clientes, facturación, ticket, top 10%) + buscador + tarjetas de
  cartera con detalle (contacto, resumen e historial de compras). El vendedor solo ve
  su cartera.

## Roles e identidad

Mientras no hay login, la identidad se elige con el selector "Ver como" del AppBar:
**Administrador** (ve todo) o un **vendedor** (ve solo lo suyo). Cuando se agregue auth,
ese mapeo vendrá del email del usuario → nombre del vendedor (ver `IdentidadState`).

## Estructura

```
lib/
  config/supabase_config.dart   URL + publishable key (misma que la web)
  models/registro_venta.dart    Modelo de fila `ventas` + mapeo snake<->camel
  state/dataset_state.dart      Carga años (RPC) y un año completo paginando; insertar
  state/identidad_state.dart    Rol activo (admin / vendedor)
  services/analitica.dart       Agregaciones por vendedor y por cliente
  utils/                        Color/iniciales por nombre, formato CLP
  widgets/                      Avatar, tarjetas, KPI, badge, estado vacío
  screens/                      home_shell + equipo / ventas / clientes
```

## Correr

```bash
flutter pub get
flutter run -d <android>     # o: flutter run -d chrome
```

## Pendiente (decidido en conversación)

- **Login**: aún no hay; siguiente paso sugerido **Supabase Auth** para unificar con el
  dato y endurecer RLS por usuario.
- **Tabla de usuarios** email → vendedor + rol (admin/vendedor) para que la identidad
  deje de elegirse a mano.
- **Carga/insert desde la app**: `DatasetState.insertarVentas` ya existe; falta UI.
