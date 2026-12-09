import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Datos públicos del proyecto de Firebase de la planta (no son secretos:
/// van dentro de toda app de Firebase; la seguridad está en las reglas y en
/// la cuenta de la planta). Se pueden cambiar al compilar con --dart-define.
class FirebaseConfig {
  static const apiKey = String.fromEnvironment('FB_API_KEY');
  static const projectId = String.fromEnvironment('FB_PROJECT_ID');
  static const senderId = String.fromEnvironment('FB_SENDER_ID');
  static const storageBucket = String.fromEnvironment('FB_STORAGE_BUCKET');
  static const appIdWeb = String.fromEnvironment('FB_APP_ID_WEB');
  static const appIdAndroid = String.fromEnvironment('FB_APP_ID_ANDROID');
  static const appIdApple = String.fromEnvironment('FB_APP_ID_APPLE');
  static const iosBundleId = String.fromEnvironment(
    'FB_IOS_BUNDLE',
    defaultValue: 'ec.lupita.plantaLupita',
  );

  /// Falso mientras no exista el proyecto: la app trabaja en modo local.
  static bool get configurado => apiKey.isNotEmpty && projectId.isNotEmpty;

  static FirebaseOptions get opciones {
    String appId;
    if (kIsWeb) {
      appId = appIdWeb;
    } else {
      appId = switch (defaultTargetPlatform) {
        TargetPlatform.android => appIdAndroid,
        TargetPlatform.iOS || TargetPlatform.macOS => appIdApple,
        _ => appIdWeb,
      };
    }
    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket: storageBucket.isEmpty ? null : storageBucket,
      authDomain: '$projectId.firebaseapp.com',
      iosBundleId: iosBundleId,
    );
  }
}
