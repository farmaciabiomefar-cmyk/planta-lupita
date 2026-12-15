import 'package:flutter/material.dart';

import '../../app/selector_dia.dart';
import '../../app/ayudas.dart';
import '../../app/sellos.dart';
import '../../app/graficos.dart';
import '../../app/store.dart';
import '../../app/widgets.dart';
import '../../data/modelos.dart';

class CargaPage extends StatefulWidget {
  const CargaPage({super.key});

  @override
  State<CargaPage> createState() => _CargaPageState();
}

class _CargaPageState extends State<CargaPage> {
  int _cuenta = 0;
  int _carretillas = 0;

  void _sumar(int q, {bool carretilla = false}) => setState(() {
    _cuenta = (_cuenta + q).clamp(0, 100000);
    if (carretilla) _carretillas++;
  });

  Future<void> _guardar() async {
    if (_cuenta <= 0) {
      aviso(context, 'Suma los pollos cargados primero');
      return;
    }
    // Lo cargado es lo faenado: sale de los vivos del camal.
    final vivos = StoreScope.read(context).negocio.stockVivoActual;
    if (!await confirmar(
      context,
      'Guardar carga',
      _cuenta > vivos
          ? 'Revisa: en el camal hay $vivos pollos vivos registrados y vas '
                'a cargar $_cuenta. ¿Registrar igual?'
          : '¿Registrar $_cuenta pollos cargados al camión?\n'
                'Se cuentan como faenados.',
    )) {
      return;
    }
    if (!mounted) return;
    final store = StoreScope.read(context);
    store.hacer(
      (n) => n.registrarMovimiento(store.uid, TipoMovimiento.carga, _cuenta),
    );
    setState(() {
      _cuenta = 0;
      _carretillas = 0;
    });
    aviso(context, 'Carga registrada');
  }

  /// Día que se está viendo (se puede mirar otro día; se carga solo hoy).
  String _fecha = hoy();

  @override
  Widget build(BuildContext context) {
    final n = StoreScope.of(context).negocio;
    final f = _fecha;
    final esHoy = f == hoy();
    final cargas = n.movimientos
        .where((m) => m.tipo == TipoMovimiento.carga && m.fecha == f)
        .toList();
    final t = Theme.of(context).textTheme;
    return CuidarAlSalir(
      hayCambios: () => _cuenta > 0,
      campos: const [],
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Carga al camión'),
          actions: const [BotonAyuda('Cómo contar la carga', ayudaCarga)],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SelectorDia(
              fecha: _fecha,
              alCambiar: (d) => setState(() => _fecha = d),
            ),
            if (esHoy) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF5D4037).withValues(alpha: 0.10),
                  border: Border.all(color: const Color(0xFF5D4037), width: 2),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.local_shipping,
                      size: 48,
                      color: Color(0xFF5D4037),
                    ),
                    Text(
                      '$_cuenta',
                      style: t.displayLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'pollos en esta carga',
                      style: TextStyle(fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    // Una carretilla dibujada por cada una que se sumó.
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        for (var i = 0; i < _carretillas.clamp(0, 30); i++)
                          const Icon(
                            Icons.shopping_cart,
                            size: 28,
                            color: Color(0xFF5D4037),
                          ),
                      ],
                    ),
                    Text(
                      _carretillas == 1
                          ? '1 carretilla'
                          : '$_carretillas carretillas',
                      style: const TextStyle(fontSize: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 64,
                child: FilledButton.icon(
                  onPressed: () => _sumar(15, carretilla: true),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF5D4037),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text(
                    'Carretilla (+15)',
                    style: TextStyle(fontSize: 20),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final q in [5, 1, -1, -5])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: OutlinedButton(
                          onPressed: () => _sumar(q),
                          child: Text(q > 0 ? '+$q' : '$q'),
                        ),
                      ),
                    ),
                ],
              ),
              TextButton(
                onPressed: () => setState(() {
                  _cuenta = 0;
                  _carretillas = 0;
                }),
                child: const Text('Empezar de cero'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _guardar,
                style: botonDeColor(verde),
                icon: const Icon(Icons.save),
                label: const Text('Guardar carga'),
              ),
            ],
            Titulo(esHoy ? 'Cargas de hoy' : 'Cargas del día'),
            if (cargas.isEmpty)
              Vacio(
                esHoy ? 'Todavía no hay cargas hoy' : 'No hubo cargas ese día',
              ),
            for (final m in cargas)
              Fila(
                icono: Icons.local_shipping,
                color: const Color(0xFF5D4037),
                titulo: 'Carga de ${m.cantidad} pollos',
                detalle:
                    '${fechaHora(m.creado)} · ${n.nombreUsuario(m.usuarioId)}',
              ),
            if (cargas.isNotEmpty)
              Fila(
                icono: Icons.inventory,
                color: verde,
                titulo: esHoy
                    ? 'Faenados y cargados hoy'
                    : 'Faenados y cargados ese día',
                derecha: '${n.stockDelDia(f)} pollos',
                colorDerecha: verde,
              ),
          ],
        ),
      ),
    );
  }
}
