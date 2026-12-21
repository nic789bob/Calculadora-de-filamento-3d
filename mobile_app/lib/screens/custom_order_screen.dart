// Pantalla para registrar órdenes personalizadas (sin referencia de catálogo),
// calculando por gramos/tiempo/margen o con precio manual, envío Bogotá y abono inicial.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/config_provider.dart';
import '../providers/order_provider.dart';
import '../services/pricing_engine.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/section_card.dart';

class CustomOrderScreen extends StatefulWidget {
  const CustomOrderScreen({super.key});

  @override
  State<CustomOrderScreen> createState() => _CustomOrderScreenState();
}

class _CustomOrderScreenState extends State<CustomOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _clienteCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _cantCtrl = TextEditingController(text: '1');
  final _gramosCtrl = TextEditingController(text: '25');
  final _horasCtrl = TextEditingController(text: '1');
  final _minutosCtrl = TextEditingController(text: '30');
  final _margenCtrl = TextEditingController(text: '150');
  final _precioManualCtrl = TextEditingController(text: '0');
  final _costoManualCtrl = TextEditingController(text: '0');
  final _abonoCtrl = TextEditingController(text: '0');
  final _notasCtrl = TextEditingController();

  bool _usarCalculoManual = false;
  bool _incluirEnvio = false;
  int _pasajesEnvio = 2;
  String _estadoPago = 'Pendiente';
  String _generadoPor = '';

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    final config = context.read<ConfigProvider>().config;
    _generadoPor = user?.nombre ??
        (config.generadoresOrden.isNotEmpty ? config.generadoresOrden.first : 'Operador');
  }

  @override
  void dispose() {
    _clienteCtrl.dispose();
    _descCtrl.dispose();
    _cantCtrl.dispose();
    _gramosCtrl.dispose();
    _horasCtrl.dispose();
    _minutosCtrl.dispose();
    _margenCtrl.dispose();
    _precioManualCtrl.dispose();
    _costoManualCtrl.dispose();
    _abonoCtrl.dispose();
    _notasCtrl.dispose();
    super.dispose();
  }

  ({double subtotal, double costoProd, double envio, double total, double ganancia}) _preview() {
    final config = context.read<ConfigProvider>().config;
    final cant = parseIntSafe(_cantCtrl.text, 1).clamp(1, 999999);
    final envio = _incluirEnvio ? _pasajesEnvio * config.costosBase.costoPasajeBogota : 0.0;

    if (_usarCalculoManual) {
      final pUnit = parseDoubleSafe(_precioManualCtrl.text, 0);
      final cUnit = parseDoubleSafe(_costoManualCtrl.text, 0);
      final sub = pUnit * cant;
      final cProd = cUnit * cant;
      return (
        subtotal: sub,
        costoProd: cProd,
        envio: envio,
        total: sub + envio,
        ganancia: sub - cProd,
      );
    }

    final calc = PricingEngine.calculate(
      gramos: parseDoubleSafe(_gramosCtrl.text, 0),
      horas: parseDoubleSafe(_horasCtrl.text, 0),
      minutos: parseDoubleSafe(_minutosCtrl.text, 0),
      segundos: 0,
      usaCadena: false,
      usaBolsa: false,
      llevaPintura: false,
      llevaBarniz: false,
      costoOtros: 0,
      margenPct: parseDoubleSafe(_margenCtrl.text, 150),
      montoExtra: 0,
      modoVenta: 'Unidades',
      cantidadLote: cant,
      config: config,
    );
    return (
      subtotal: calc.valorTotalExportar,
      costoProd: calc.costoTotalLote,
      envio: envio,
      total: calc.valorTotalExportar + envio,
      ganancia: calc.gananciaTotalLote,
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final prev = _preview();
    if (prev.total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El valor total de la orden debe ser mayor a \$0 COP.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final cant = parseIntSafe(_cantCtrl.text, 1).clamp(1, 999999);
    final desc = _descCtrl.text.trim();
    final item = {
      'referencia': '',
      'producto': desc,
      'modo_venta': 'Personalizado',
      'es_personalizada': true,
      'gramos': _usarCalculoManual ? 0.0 : parseDoubleSafe(_gramosCtrl.text, 0),
      'cantidad_lote': cant,
      'costo_produccion_unit': prev.costoProd / cant,
      'precio_venta_unit': prev.subtotal / cant,
      'precio_unit_mayoreo': prev.subtotal / cant,
      'costo_total_lote': prev.costoProd,
      'ganancia_total_lote': prev.ganancia,
      'valor_total_exportar': prev.subtotal,
    };

    final orderProv = context.read<OrderProvider>();
    final created = await orderProv.createOrder({
      'cliente': _clienteCtrl.text.trim(),
      'resumen_items': '$desc (x$cant)',
      'cantidad_total': cant,
      'generado_por': _generadoPor,
      'notas': _notasCtrl.text.trim(),
      'costo_envio': prev.envio,
      'pasajes_envio': _incluirEnvio ? _pasajesEnvio : 0,
      'estado_pago': _estadoPago,
      'monto_abono': _estadoPago == 'Pagado'
          ? prev.total
          : _estadoPago == 'Abono Parcial'
              ? parseDoubleSafe(_abonoCtrl.text, 0)
              : 0.0,
      'items': [item],
    });

    if (!mounted) return;
    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Orden personalizada ${created.numeroOrden} creada.'),
          backgroundColor: AppColors.secondary,
        ),
      );
      Navigator.of(context).pop(created);
    } else if (orderProv.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(orderProv.errorMessage!),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<ConfigProvider>().config;
    final orderProv = context.watch<OrderProvider>();
    final prev = _preview();
    final gens = {...config.generadoresOrden, if (_generadoPor.isNotEmpty) _generadoPor}.toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Orden Personalizada')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Resumen en vivo
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.accent.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TOTAL ORDEN',
                          style: TextStyle(color: AppColors.accent, fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                        Text(
                          fmtCop(prev.total),
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Empresa: ${fmtCopShort(prev.costoProd + prev.envio)}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                      Text(
                        'Ganancia: ${fmtCopShort(prev.ganancia)}',
                        style: const TextStyle(
                          color: AppColors.secondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            SectionCard(
              title: 'DATOS DEL PEDIDO',
              icon: Icons.auto_awesome_rounded,
              accentColor: AppColors.accent,
              child: Column(
                children: [
                  TextFormField(
                    controller: _clienteCtrl,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => AppValidators.requiredText(v, label: 'El cliente', minLength: 2),
                    decoration: const InputDecoration(
                      labelText: 'Cliente',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) => AppValidators.requiredText(v, label: 'La descripción', minLength: 3),
                    decoration: const InputDecoration(
                      labelText: 'Descripción de la pieza / servicio 3D',
                      hintText: 'Ej: Diseño y prototipo soporte cámara',
                      prefixIcon: Icon(Icons.description_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _cantCtrl,
                          keyboardType: TextInputType.number,
                          validator: (v) => AppValidators.minInt(v, 1),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Cantidad'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: gens.contains(_generadoPor) ? _generadoPor : gens.first,
                          dropdownColor: AppColors.cardElevated,
                          decoration: const InputDecoration(labelText: 'Generado por'),
                          items: gens.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                          onChanged: (v) => setState(() => _generadoPor = v ?? _generadoPor),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            SectionCard(
              title: 'CÁLCULO DE COSTO Y PRECIO',
              icon: Icons.calculate_outlined,
              trailing: Switch(
                value: _usarCalculoManual,
                onChanged: (v) => setState(() => _usarCalculoManual = v),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _usarCalculoManual
                        ? 'Modo manual: ingresa precio y costo unitario directamente.'
                        : 'Modo automático: calcula según gramos PLA, tiempo y margen.',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  if (_usarCalculoManual) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _costoManualCtrl,
                            keyboardType: TextInputType.number,
                            validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Costo'),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Costo unit. (COP)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _precioManualCtrl,
                            keyboardType: TextInputType.number,
                            validator: (v) => AppValidators.positiveNumber(v, label: 'Precio'),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Precio unit. (COP)'),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _gramosCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Gramos'),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Gramos PLA'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _horasCtrl,
                            keyboardType: TextInputType.number,
                            validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Horas'),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Horas'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            controller: _minutosCtrl,
                            keyboardType: TextInputType.number,
                            validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Min'),
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(labelText: 'Min'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _margenCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Margen'),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Margen de ganancia (%)'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            SectionCard(
              title: 'ENVÍO BOGOTÁ Y PAGO INICIAL',
              icon: Icons.local_shipping_outlined,
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _incluirEnvio,
                    onChanged: (v) => setState(() => _incluirEnvio = v),
                    title: Text(
                      'Incluir pasajes Bogotá (${fmtCopShort(config.costosBase.costoPasajeBogota)} c/u)',
                    ),
                  ),
                  if (_incluirEnvio) ...[
                    Row(
                      children: [
                        ChoiceChip(
                          label: const Text('1 Pasaje'),
                          selected: _pasajesEnvio == 1,
                          onSelected: (_) => setState(() => _pasajesEnvio = 1),
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: const Text('2 (Ida/Vta)'),
                          selected: _pasajesEnvio == 2,
                          onSelected: (_) => setState(() => _pasajesEnvio = 2),
                        ),
                        const Spacer(),
                        Text(
                          '+${fmtCopShort(prev.envio)}',
                          style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  DropdownButtonFormField<String>(
                    initialValue: _estadoPago,
                    dropdownColor: AppColors.cardElevated,
                    decoration: const InputDecoration(labelText: 'Estado de pago'),
                    items: const [
                      DropdownMenuItem(value: 'Pendiente', child: Text('Pendiente (\$0 abonado)')),
                      DropdownMenuItem(value: 'Abono Parcial', child: Text('Abono Parcial')),
                      DropdownMenuItem(value: 'Pagado', child: Text('Pagado 100%')),
                    ],
                    onChanged: (v) => setState(() => _estadoPago = v ?? 'Pendiente'),
                  ),
                  if (_estadoPago == 'Abono Parcial') ...[
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _abonoCtrl,
                      keyboardType: TextInputType.number,
                      validator: (v) => AppValidators.positiveNumber(v, label: 'El abono'),
                      decoration: const InputDecoration(labelText: 'Monto abono inicial (COP)'),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _notasCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Notas (opcional)'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            FilledButton.icon(
              onPressed: orderProv.isSubmitting ? null : _submit,
              icon: orderProv.isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.check_rounded),
              label: const Text('Registrar Orden Personalizada'),
            ),
          ],
        ),
      ),
    );
  }
}
