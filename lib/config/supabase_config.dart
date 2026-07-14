/// Misma fuente de datos que la app Angular `control-ventas`.
/// La RLS está abierta a la publishable key (rol anon).
class SupabaseConfig {
  static const String url = 'https://azwwuwwvvkqsvafqqkuq.supabase.co';
  static const String anonKey = 'sb_publishable_XP3WvEsyfzdQLF_s2G_2jw_IPg3bXo0';

  static const String tablaVentas = 'ventas';
  static const String tablaClientes = 'clientes';
  static const String tablaTareas = 'tareas';
  static const String tablaVisitas = 'visitas';
  static const String tablaDiasLaborales = 'dias_laborales';
  static const String rpcListarAnios = 'listar_anios_dataset';
}
