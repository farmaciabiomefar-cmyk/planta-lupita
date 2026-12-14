import 'package:flutter/material.dart';

import '../../app/ayudas.dart';
import '../../app/graficos.dart';
import '../../app/formato.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class HistorialPage extends StatelessWidget {
  const HistorialPage({super.key});

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final lista = n.historial.reversed.take(500).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de cambios'),
        actions: const [BotonAyuda('Historial', ayudaHistorial)],
      ),
      body: lista.isEmpty
          ? const Vacio('Sin cambios registrados')
          : ListView.separated(
              itemCount: lista.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final c = lista[i];
                final (icono, color) = aspectoDeCambio(c.que);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color,
                    child: Icon(icono, color: Colors.white),
                  ),
                  title: Text(c.que),
                  subtitle: Text(
                    [
                      '${fechaCorta(fechaDe(c.cuando))} ${hora(c.cuando)} · ${n.nombreUsuario(c.usuarioId)}',
                      if (c.antes.isNotEmpty || c.despues.isNotEmpty)
                        'Antes: ${c.antes}\nAhora: ${c.despues}',
                    ].join('\n'),
                  ),
                );
              },
            ),
    );
  }
}
