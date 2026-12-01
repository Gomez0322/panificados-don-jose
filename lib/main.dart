import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kDebugMode, kIsWeb, TargetPlatform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/di/service_locator.dart';
import 'app/router/app_router.dart';
import 'data/seed/catalog_seeder.dart';
import 'firebase_options.dart';
import 'presentation/cubits/auth/auth_cubit.dart';
import 'presentation/cubits/auth/auth_state.dart';
import 'presentation/cubits/cart/cart_cubit.dart';
import 'presentation/services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  const useEmulators = bool.fromEnvironment('USE_EMULATORS');
  const useLocalFunctions = bool.fromEnvironment('USE_LOCAL_FUNCTIONS');
  const requireEmailVerification = bool.fromEnvironment(
    'REQUIRE_EMAIL_VERIFICATION',
    defaultValue: false,
  );
  if (useEmulators && useLocalFunctions) {
    throw StateError('Elegí USE_EMULATORS o USE_LOCAL_FUNCTIONS, no ambos.');
  }

  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
  );

  final emulatorHost = kIsWeb || defaultTargetPlatform != TargetPlatform.android
      ? '127.0.0.1'
      : '10.0.2.2';
  if (useEmulators) {
    await FirebaseAuth.instance.useAuthEmulator(emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(emulatorHost, 8085);
    FirebaseFunctions.instance.useFunctionsEmulator(emulatorHost, 5001);
  } else if (useLocalFunctions) {
    FirebaseFunctions.instance.useFunctionsEmulator(emulatorHost, 5001);
    if (kDebugMode) {
      debugPrint(
        'Firebase Functions emulator enabled at '
        'http://$emulatorHost:5001 (Auth/Firestore remain in the cloud).',
      );
    }
  }

  configureDependencies(
    allowUnavailableProfileFinalization: useEmulators || useLocalFunctions,
    requireEmailVerification: requireEmailVerification,
  );
  if (useEmulators) {
    await getIt<CatalogSeeder>().sembrarSiHaceFalta();
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => getIt<AuthCubit>()),
        BlocProvider(create: (_) => getIt<CartCubit>()),
      ],
      child: BlocListener<AuthCubit, AuthState>(
        // Mantiene el carrito remoto asociado a la sesión (y lo limpia al salir).
        listener: (context, state) =>
            context.read<CartCubit>().bindUser(getIt<AuthService>().currentUid),
        child: MaterialApp.router(
          title: 'Panificados Don José',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFB9573F),
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: const Color(0xFFF9F5EF),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color(0xFFF9F5EF),
              foregroundColor: Color(0xFF30251F),
              elevation: 0,
            ),
            fontFamily: 'Georgia',
            useMaterial3: true,
          ),
          routerConfig: appRouter,
        ),
      ),
    );
  }
}
