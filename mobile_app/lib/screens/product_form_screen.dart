// Formulario para crear o editar un producto del catálogo con vista previa de costos en tiempo real.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../models/product_model.dart';
import '../providers/catalog_provider.dart';
import '../providers/config_provider.dart';
import '../services/pricing_engine.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/section_card.dart';

class ProductFormScreen extends StatefulWidget {
  final ProductModel? editingProduct;

  const ProductFormScreen({super.key, this.editingProduct});

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _refCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _gramosCtrl = TextEditingController(text: '10');
  final _horasCtrl = TextEditingController(text: '0');
  final _minutosCtrl = TextEditingController(text: '30');
  final _segundosCtrl = TextEditingController(text: '0');
  final _otrosCtrl = TextEditingController(text: '0');
  final _margenCtrl = TextEditingController(text: '150');
  final _extraCtrl = TextEditingController(text: '0');

  bool _usaCadena = false;
  bool _usaBolsa = false;
  bool _llevaPintura = false;
  bool _llevaBarniz = false;

  bool get _isEditing => widget.editingProduct != null;

  @override
  void initState() {
    super.initState();
    final p = widget.editingProduct;
    if (p != null) {
      _refCtrl.text = p.referencia;
      _nameCtrl.text = p.producto;
      _gramosCtrl.text = fmtDecimal(p.gramos);
      final t = splitHoras(p.horasTotales);
      _horasCtrl.text = '${t.horas}';
      _minutosCtrl.text = '${t.minutos}';
      _segundosCtrl.text = '${t.segundos}';
      _usaCadena = p.adicionales.usaCadena;
      _usaBolsa = p.adicionales.usaBolsa;
      _llevaPintura = p.adicionales.llevaPintura;
      _llevaBarniz = p.adicionales.llevaBarniz;
      _otrosCtrl.text = fmtDecimal(p.adicionales.costoOtrosMateriales);
      _margenCtrl.text = fmtDecimal(p.margenPct);
      _extraCtrl.text = fmtDecimal(p.montoExtra);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final nextRef = await context.read<CatalogProvider>().getNextReference();
        if (mounted && _refCtrl.text.isEmpty) {
          setState(() => _refCtrl.text = nextRef);
        }
      });
    }
  }

  @override
  void dispose() {
    _refCtrl.dispose();
    _nameCtrl.dispose();
    _gramosCtrl.dispose();
    _horasCtrl.dispose();
    _minutosCtrl.dispose();
    _segundosCtrl.dispose();
    _otrosCtrl.dispose();
    _margenCtrl.dispose();
    _extraCtrl.dispose();
    super.dispose();
  }

  PieceCalculationResult _previewCalc() {
    final config = context.read<ConfigProvider>().config;
    return PricingEngine.calculate(
      gramos: parseDoubleSafe(_gramosCtrl.text, 0),
      horas: parseDoubleSafe(_horasCtrl.text, 0),
      minutos: parseDoubleSafe(_minutosCtrl.text, 0),
      segundos: parseDoubleSafe(_segundosCtrl.text, 0),
      usaCadena: _usaCadena,
      usaBolsa: _usaBolsa,
      llevaPintura: _llevaPintura,
      llevaBarniz: _llevaBarniz,
      costoOtros: parseDoubleSafe(_otrosCtrl.text, 0),
      margenPct: parseDoubleSafe(_margenCtrl.text, 100),
      montoExtra: parseDoubleSafe(_extraCtrl.text, 0),
      modoVenta: 'Unidades',
      cantidadLote: 1,
      config: config,
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final payload = {
      'referencia': _refCtrl.text.trim(),
      'producto': _nameCtrl.text.trim(),
      'cliente': 'General',
      'gramos': parseDoubleSafe(_gramosCtrl.text, 0),
      'horas': parseDoubleSafe(_horasCtrl.text, 0),
      'minutos': parseDoubleSafe(_minutosCtrl.text, 0),
      'segundos': parseDoubleSafe(_segundosCtrl.text, 0),
      'adicionales': {
        'usa_cadena': _usaCadena,
        'usa_bolsa': _usaBolsa,
        'lleva_pintura': _llevaPintura,
        'lleva_barniz': _llevaBarniz,
        'costo_otros_materiales': parseDoubleSafe(_otrosCtrl.text, 0),
      },
      'margen_pct': parseDoubleSafe(_margenCtrl.text, 100),
      'monto_extra': parseDoubleSafe(_extraCtrl.text, 0),
      'modo_venta': 'Unidades',
      'cantidad_lote': 1,
    };

    final catalog = context.read<CatalogProvider>();
    final result = _isEditing
        ? await catalog.updateProduct(widget.editingProduct!.id, payload)
        : await catalog.createProduct(payload);

    if (!mounted) return;
    if (result != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Producto ${result.referencia} actualizado.'
                : 'Producto ${result.referencia} guardado en el catálogo.',
          ),
          backgroundColor: AppColors.secondary,
        ),
      );
      Navigator.of(context).pop(result);
    } else if (catalog.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(catalog.errorMessage!),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final cb = context.watch<ConfigProvider>().config.costosBase;
    final calc = _previewCalc();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar ${widget.editingProduct!.referencia}' : 'Nuevo Producto 3D'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Vista previa en tiempo real
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.secondary.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'COSTO BASE',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          fmtCopShort(calc.costoProduccionUnit),
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PRECIO DETAL',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          fmtCopShort(calc.precioVentaUnit),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'GANANCIA',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          fmtCopShort(calc.gananciaUnitNormal),
                          style: const TextStyle(
                            color: AppColors.secondary,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            SectionCard(
              title: 'IDENTIFICACIÓN',
              icon: Icons.label_important_outline_rounded,
              child: Column(
                children: [
                  TextFormField(
                    controller: _refCtrl,
                    validator: (v) => AppValidators.requiredText(v, label: 'La referencia', minLength: 2),
                    decoration: const InputDecoration(
                      labelText: 'Código de Referencia',
                      hintText: 'REF-019',
                      prefixIcon: Icon(Icons.tag_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) => AppValidators.requiredText(v, label: 'El nombre', minLength: 2),
                    decoration: const InputDecoration(
                      labelText: 'Nombre del Producto',
                      hintText: 'Ej: Llavero Casco Moto GP',
                      prefixIcon: Icon(Icons.extension_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            SectionCard(
              title: '1. PRODUCCIÓN (PLA Y TIEMPO)',
              icon: Icons.precision_manufacturing_rounded,
              child: Column(
                children: [
                  TextFormField(
                    controller: _gramosCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Gramos'),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Gramos de filamento PLA (${fmtCopShort(cb.costoPorGramoPla)}/g)',
                      prefixIcon: const Icon(Icons.scale_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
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
                          decoration: const InputDecoration(labelText: 'Minutos'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _segundosCtrl,
                          keyboardType: TextInputType.number,
                          validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Seg'),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Segundos'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            SectionCard(
              title: '2. ADICIONALES E INSUMOS',
              icon: Icons.add_circle_outline_rounded,
              child: Column(
                children: [
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _usaCadena,
                    onChanged: (v) => setState(() => _usaCadena = v ?? false),
                    title: Text('Cadena llavero (${fmtCopShort(cb.costoCadena)})'),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _usaBolsa,
                    onChanged: (v) => setState(() => _usaBolsa = v ?? false),
                    title: Text('Empaque / Bolsa (${fmtCopShort(cb.costoBolsa)})'),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _llevaPintura,
                    onChanged: (v) => setState(() => _llevaPintura = v ?? false),
                    title: Text('Trabajo Pintura (${fmtCopShort(cb.costoPintura)})'),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _llevaBarniz,
                    onChanged: (v) => setState(() => _llevaBarniz = v ?? false),
                    title: Text('Barniz protector (${fmtCopShort(cb.costoBarniz)})'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _otrosCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Otros materiales'),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Otros materiales (switches, imanes) COP',
                      prefixIcon: Icon(Icons.hardware_rounded),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            SectionCard(
              title: '3. MARGEN DE GANANCIA',
              icon: Icons.monetization_on_outlined,
              child: Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _margenCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Margen'),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Margen (%)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _extraCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => AppValidators.nonNegativeNumber(v, label: 'Extra'),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Extra fijo (COP)'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            FilledButton.icon(
              onPressed: catalog.isSubmitting ? null : _submit,
              icon: catalog.isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(_isEditing ? 'Actualizar Producto en BD' : 'Guardar Producto en BD'),
            ),
          ],
        ),
      ),
    );
  }
}
