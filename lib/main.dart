import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import 'config/supabase_config.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'state/auth_state.dart';
import 'state/chat_ia_state.dart';
import 'state/clientes_local_state.dart';
import 'state/dataset_state.dart';
import 'state/identidad_state.dart';
import 'state/dias_laborales_state.dart';
import 'state/metas_state.dart';
import 'state/tareas_state.dart';
import 'state/visitas_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );
  runApp(const ControlVentasApp());
}

class ControlVentasApp extends StatelessWidget {
  const ControlVentasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthState()),
        ChangeNotifierProvider(create: (_) => DatasetState()..inicializar()),
        ChangeNotifierProvider(create: (_) => IdentidadState()),
        ChangeNotifierProvider(create: (_) => MetasState()),
        ChangeNotifierProvider(create: (_) => TareasState()..cargar()),
        ChangeNotifierProvider(create: (_) => ClientesLocalState()..cargar()),
        ChangeNotifierProvider(create: (_) => VisitasState()..cargar()),
        ChangeNotifierProvider(create: (_) => DiasLaboralesState()),
        ChangeNotifierProvider(create: (_) => ChatIaState()),
      ],
      child: MaterialApp(
        title: 'Control de Ventas',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFFF8FAFC),
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF2563EB),
            primary: const Color(0xFF2563EB),
          ),
        ),
        home: const _RootGate(),
      ),
    );
  }
}

/// Muestra el login si no hay sesión; si la hay, la app con tabs.
class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    return auth.autenticado ? const HomeShell() : const LoginScreen();
  }
}
