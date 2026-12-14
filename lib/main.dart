import 'package:flutter/material.dart';

import 'app/actualizacion.dart';
import 'app/aviso_sin_enviar.dart';
import 'app/store.dart';
import 'app/tema.dart';
import 'features/auth/cambiar_pin_page.dart';
import 'features/auth/conectar_page.dart';
import 'features/auth/login_page.dart';
import 'features/inicio/inicio_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppStore store;
  try {
    store = await AppStore.cargar();
  } catch (e) {
    // No se pudieron abrir los datos del equipo: se avisa sin tocar nada.
    runApp(_ErrorAlAbrir('$e'));
    return;
  }
  runApp(StoreScope(store: store, child: const PlantaLupitaApp()));
}

class PlantaLupitaApp extends StatelessWidget {
  const PlantaLupitaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Planta Lupita',
      debugShowCheckedModeBanner: false,
      theme: temaFacil(),
      home: const _Raiz(),
      builder: (context, child) {
        // La app ya usa letra grande. Si el teléfono tiene la letra
        // agrandada se respeta, pero con tope: con letra enorme los textos
        // se saldrían de la pantalla.
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(maxScaleFactor: letraMaxima),
          ),
          child: AvisoSinEnviar(
            child: AvisoActualizacion(child: child ?? const SizedBox()),
          ),
        );
      },
    );
  }
}

/// Muestra el inicio de sesión o el inicio según haya usuario activo.
class _Raiz extends StatelessWidget {
  const _Raiz();

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (store.debeConectarse) return const ConectarPage();
    final u = store.actual;
    if (u != null && !store.sesionValida) {
      // Desactivado o con otro rol desde otro equipo: se cierra la sesión.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (store.actual == u && !store.sesionValida) store.salir();
      });
    }
    if (u == null || !store.sesionValida || store.debeCambiarPin) {
      // Cierra pantallas y diálogos abiertos encima (p. ej. Entregas) para
      // que nadie siga trabajando sin sesión o sin su PIN propio.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          Navigator.of(context).popUntil((r) => r.isFirst);
        }
      });
      return u == null || !store.sesionValida
          ? const LoginPage()
          : const CambiarPinPage();
    }
    return const InicioPage();
  }
}

class _ErrorAlAbrir extends StatelessWidget {
  const _ErrorAlAbrir(this.mensaje);

  final String mensaje;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            mensaje.replaceFirst('Bad state: ', ''),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ),
    ),
  );
}
