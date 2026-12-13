import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app/app.dart';
import 'core/error_log.dart';
import 'data/pos_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  configureFonts();
  await ErrorLog.init();
  try {
    final store = await PosStore.open();
    runApp(PiolinApp(store: store));
  } catch (e, s) {
    ErrorLog.record(e, s, context: 'Arranque');
    runApp(_StartupError(error: e));
  }
}

/// Las fuentes vienen en `assets/google_fonts/`: nunca se descargan (la app debe funcionar sin
/// internet desde el primer arranque).
void configureFonts() {
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    for (final family in ['Archivo', 'ArchivoNarrow']) {
      final text = await rootBundle.loadString('assets/google_fonts/OFL-$family.txt');
      yield LicenseEntryWithLineBreaks([family], text);
    }
  });
}

/// Pantalla mínima si la base de datos no se pudo abrir.
class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 56, color: Colors.red),
                const SizedBox(height: 16),
                const Text(
                  'No se pudo abrir la base de datos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('$error', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                const Text('Cierra y vuelve a abrir la app. Si continúa, contacta a soporte.', textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
