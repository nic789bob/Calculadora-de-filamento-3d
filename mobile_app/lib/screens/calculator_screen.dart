// Pantalla principal del Cotizador 3D organizada en 2 pestañas:
// 1) Calculadora individual (PLA, tiempo, insumos, margen, escalas de mayoreo).
// 2) Carrito de cotización multi-referencia (mayoreo global, envío Bogotá, WhatsApp, guardar y pasar a orden).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../models/config_model.dart';
import '../models/product_model.dart';
import '../models/quote_item_model.dart';
import '../providers/auth_provider.dart';
import '../providers/calculator_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/config_provider.dart';
import '../providers/order_provider.dart';
import '../services/pricing_engine.dart';
import '../services/whatsapp_formatter.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/product_picker_sheet.dart';
import '../widgets/quantity_stepper.dart';
import '../widgets/section_card.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'quotes_history_screen.dart';

class CalculatorScreen extends StatefulWidget {
  final VoidCallback onOrderCreated;

  const CalculatorScreen({super.key, required this.onOrderCreated});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Campos de la calculadora individual
  int? _loadedProductId;
  final _refCtrl = TextEditingController();
  final _prodCtrl = TextEditingController(text: 'Pieza 3D Personalizada');
  final _gramosCtrl = TextEditingController(text: '15');
  final _horasCtrl = TextEditingController(text: '1');
  final _minutosCtrl = TextEditingController(text: '0');
  final _segundosCtrl = TextEditingController(text: '0');
  final _otrosCtrl = TextEditingController(text: '0');
  final _margenCtrl = TextEditingController(text: '150');
  final _extraCtrl = TextEditingController(text: '0');
  final _cantCtrl = TextEditingController(text: '1');

  bool _usaCadena = false;
  bool _usaBolsa = false;
  bool _llevaPintura = false;
  bool _llevaBarniz = false;
  String _modoVenta = 'Unidades';
  double? _descuentoManual;

  // Campos del carrito de cotización
  final _clienteCtrl = TextEditingController();
  final _notasCtrl = TextEditingController();
  final _envioMontoCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _refCtrl.dispose();
    _prodCtrl.dispose();
    _gramosCtrl.dispose();
    _horasCtrl.dispose();
    _minutosCtrl.dispose();
    _segundosCtrl.dispose();
    _otrosCtrl.dispose();
    _margenCtrl.dispose();
    _extraCtrl.dispose();
    _cantCtrl.dispose();
    _clienteCtrl.dispose();
    _notasCtrl.dispose();
    _envioMontoCtrl.dispose();
    super.dispose();
  }

  void _populateFromProduct(ProductModel p) {
    final t = splitHoras(p.horasTotales);
    setState(() {
      _loadedProductId = p.id;
      _refCtrl.text = p.referencia;
      _prodCtrl.text = p.producto;
      _gramosCtrl.text = fmtDecimal(p.gramos);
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
      _modoVenta = 'Unidades';
      _cantCtrl.text = '1';
      _descuentoManual = null;
    });
  }

  PieceCalculationResult _computeCurrent(AppConfigModel config) {
    final cant = parseIntSafe(_cantCtrl.text, 1).clamp(1, 999999);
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
      modoVenta: _modoVenta,
      cantidadLote: cant,
      descuentoManualPct: _descuentoManual,
      config: config,
    );
  }

  void _addCurrentToCart(AppConfigModel config) {
    final calc = _computeCurrent(config);
    final prodName = _prodCtrl.text.trim().isEmpty ? 'Pieza 3D' : _prodCtrl.text.trim();
    final ref = _refCtrl.text.trim();

    final item = QuoteItemModel(
      productId: _loadedProductId,
      referencia: ref,
      producto: prodName,
      gramos: calc.gramos,
      tiempoFormateado: calc.tiempoFormateado,
      horasTotales: calc.horasTotales,
      modoVenta: calc.modoVenta,
      costoProduccionUnit: calc.costoProduccionUnit,
      precioVentaUnit: calc.precioVentaUnit,
      cantidadLote: calc.cantidadLote,
      descuentoMayoreoPct: calc.descuentoMayoreoPct,
      precioUnitFinal: calc.precioUnitMayoreo,
      costoTotalLote: calc.costoTotalLote,
      gananciaTotalLote: calc.gananciaTotalLote,
      valorTotalExportar: calc.valorTotalExportar,
      escalas: calc.escalas,
    );

    context.read<CalculatorProvider>().addCustomItemToCart(item, config);
    _tabController.animateTo(1);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$prodName (x${calc.cantidadLote}) agregado a la cotización.'),
        backgroundColor: AppColors.secondary,
      ),
    );
  }

  Future<void> _saveCurrentAsProduct() async {
    final prodName = _prodCtrl.text.trim();
    if (prodName.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa un nombre de producto válido (mínimo 2 caracteres).'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }

    final catalog = context.read<CatalogProvider>();
    String ref = _refCtrl.text.trim();
    if (ref.isEmpty) {
      ref = await catalog.getNextReference();
    }

    final created = await catalog.createProduct({
      'referencia': ref,
      'producto': prodName,
      'cliente': _clienteCtrl.text.trim().isEmpty ? 'General' : _clienteCtrl.text.trim(),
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
      'modo_venta': _modoVenta,
      'cantidad_lote': parseIntSafe(_cantCtrl.text, 1),
    });

    if (!mounted) return;
    if (created != null) {
      setState(() {
        _loadedProductId = created.id;
        _refCtrl.text = created.referencia;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Producto ${created.referencia} guardado en el catálogo compartido.'),
          backgroundColor: AppColors.secondary,
        ),
      );
    } else if (catalog.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(catalog.errorMessage!),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _copyWhatsAppQuote(CalculatorProvider calc, AppConfigModel config) async {
    if (calc.cartItems.isEmpty) return;
    final text = WhatsAppFormatter.formatQuotation(
      cliente: _clienteCtrl.text,
      items: calc.cartItems,
      costoEnvio: calc.shippingCost(config),
      pasajesEnvio: calc.activeShippingFares(config),
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cotización copiada al portapapeles lista para WhatsApp.'),
        backgroundColor: AppColors.primaryDark,
      ),
    );
  }

  Future<void> _saveQuote(CalculatorProvider calc, AppConfigModel config) async {
    final saved = await calc.saveCurrentQuote(
      cliente: _clienteCtrl.text,
      notas: _notasCtrl.text,
      config: config,
    );
    if (!mounted) return;
    if (saved != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cotización ${saved.codigo} guardada en la base de datos.'),
          backgroundColor: AppColors.secondary,
        ),
      );
    } else if (calc.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(calc.errorMessage!),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  Future<void> _showConvertToOrderDialog(CalculatorProvider calc, AppConfigModel config) async {
    if (calc.cartItems.isEmpty) return;
    final auth = context.read<AuthProvider>();
    final total = calc.grandTotal(config);

    final cliCtrl = TextEditingController(
      text: _clienteCtrl.text.trim().isEmpty ? '' : _clienteCtrl.text.trim(),
    );
    final abonoCtrl = TextEditingController(text: '0');
    final notasCtrl = TextEditingController(text: _notasCtrl.text.trim());
    final formKey = GlobalKey<FormState>();

    final gens = {...config.generadoresOrden, if (auth.user != null) auth.user!.nombre}.toList();
    String selectedGen = auth.user?.nombre ?? (gens.isNotEmpty ? gens.first : 'Operador');
    String estadoPago = 'Pendiente';

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              backgroundColor: AppColors.card,
              title: const Row(
                children: [
                  Icon(Icons.receipt_long_rounded, color: AppColors.secondary),
                  SizedBox(width: 8),
                  Text('Generar Orden de Pedido'),
                ],
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.secondary.withValues(alpha: 0.4)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${calc.cartCount} referencia(s) · ${calc.totalUnits} unidades',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Total Orden: ${fmtCop(total)}',
                              style: const TextStyle(
                                color: AppColors.secondary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: cliCtrl,
                        textCapitalization: TextCapitalization.words,
                        validator: (v) => AppValidators.requiredText(v, label: 'El cliente', minLength: 2),
                        decoration: const InputDecoration(
                          labelText: 'Nombre del Cliente',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: gens.contains(selectedGen) ? selectedGen : gens.first,
                        decoration: const InputDecoration(
                          labelText: 'Generado por',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                        dropdownColor: AppColors.cardElevated,
                        items: gens.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                        onChanged: (v) => setDlgState(() => selectedGen = v ?? selectedGen),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: estadoPago,
                        decoration: const InputDecoration(
                          labelText: 'Estado inicial de pago',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                        dropdownColor: AppColors.cardElevated,
                        items: const [
                          DropdownMenuItem(value: 'Pendiente', child: Text('Pendiente (\$0 abonado)')),
                          DropdownMenuItem(value: 'Abono Parcial', child: Text('Abono Parcial')),
                          DropdownMenuItem(value: 'Pagado', child: Text('Pagado 100%')),
                        ],
                        onChanged: (v) {
                          setDlgState(() {
                            estadoPago = v ?? 'Pendiente';
                            if (estadoPago == 'Pagado') {
                              abonoCtrl.text = total.round().toString();
                            } else if (estadoPago == 'Pendiente') {
                              abonoCtrl.text = '0';
                            }
                          });
                        },
                      ),
                      if (estadoPago == 'Abono Parcial') ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: abonoCtrl,
                          keyboardType: TextInputType.number,
                          validator: (v) => AppValidators.positiveNumber(v, label: 'El abono'),
                          decoration: const InputDecoration(
                            labelText: 'Monto del abono inicial (COP)',
                            prefixIcon: Icon(Icons.attach_money_rounded),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notasCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notas del pedido (opcional)',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final orderProvider = context.read<OrderProvider>();
                    final order = await orderProvider.createOrder({
                      'cliente': cliCtrl.text.trim(),
                      'notas': notasCtrl.text.trim(),
                      'generado_por': selectedGen,
                      'estado_pago': estadoPago,
                      'monto_abono': estadoPago == 'Pagado'
                          ? total
                          : estadoPago == 'Abono Parcial'
                              ? parseDoubleSafe(abonoCtrl.text, 0)
                              : 0.0,
                      'costo_envio': calc.shippingCost(config),
                      'pasajes_envio': calc.activeShippingFares(config),
                      'items': calc.cartItems.map((e) => e.toJson()).toList(),
                    });
                    if (!ctx.mounted) return;
                    if (order != null) {
                      Navigator.of(ctx).pop(true);
                    } else {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(
                          content: Text(orderProvider.errorMessage ?? 'Error al crear la orden.'),
                          backgroundColor: AppColors.danger,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Confirmar Orden'),
                ),
              ],
            );
          },
        );
      },
    );

    if (created == true && mounted) {
      calc.clearCart();
      _notasCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Orden registrada correctamente en la base de datos compartida.'),
          backgroundColor: AppColors.secondary,
        ),
      );
      widget.onOrderCreated();
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<ConfigProvider>().config;
    final catalog = context.watch<CatalogProvider>();
    final calc = context.watch<CalculatorProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cotizador 3D'),
        actions: [
          IconButton(
            tooltip: 'Historial de cotizaciones',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => QuotesHistoryScreen(
                    onQuoteLoadedToCart: () => _tabController.animateTo(1),
                    onOrderCreated: widget.onOrderCreated,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.history_rounded),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          tabs: [
            const Tab(icon: Icon(Icons.calculate_rounded, size: 19), text: 'Calculadora'),
            Tab(
              icon: Badge(
                isLabelVisible: calc.cartCount > 0,
                label: Text('${calc.cartCount}'),
                backgroundColor: AppColors.secondary,
                child: const Icon(Icons.shopping_cart_checkout_rounded, size: 19),
              ),
              text: 'Cotización (${calc.cartCount})',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildCalculatorTab(config, catalog),
          _buildQuoteCartTab(config, catalog, calc),
        ],
      ),
    );
  }

  Widget _buildCalculatorTab(AppConfigModel config, CatalogProvider catalog) {
    final cb = config.costosBase;
    final result = _computeCurrent(config);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // Selector rápido de cualquier producto de la BD
        OutlinedButton.icon(
          onPressed: () async {
            final selected = await showProductPickerSheet(
              context,
              products: catalog.allProducts,
              title: 'Cargar Producto del Sistema',
            );
            if (selected != null) {
              _populateFromProduct(selected);
            }
          },
          icon: const Icon(Icons.search_rounded),
          label: Text('Cargar Referencia de la BD (${catalog.allProducts.length} productos)'),
        ),
        const SizedBox(height: 12),

        // Tarjeta de resumen en vivo (Navy institucional con contraste limpio)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.navy,
            borderRadius: BorderRadius.circular(16),
            boxShadow: AppColors.softShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.modoVenta == 'Mayoreo'
                              ? 'TOTAL LOTE (${result.cantidadLote} UNDS · -${fmtDecimal(result.descuentoMayoreoPct)}%)'
                              : 'TOTAL VENTA (${result.cantidadLote} UND)',
                          style: const TextStyle(
                            color: Color(0xFF5EEAD4),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          fmtCop(result.valorTotalExportar),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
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
                        'GANANCIA LIMPIA',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        fmtCopShort(result.gananciaTotalLote),
                        style: const TextStyle(
                          color: Color(0xFF34D399),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Divider(height: 18, color: Colors.white.withValues(alpha: 0.16)),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _miniStat('Material', fmtCopShort(result.costoMaterial), Colors.white.withValues(alpha: 0.85)),
                  _miniStat('Tiempo', fmtCopShort(result.costoTiempo), Colors.white.withValues(alpha: 0.85)),
                  _miniStat('Costo Base', fmtCopShort(result.costoProduccionUnit), const Color(0xFFFCA5A5)),
                  _miniStat('Unitario', fmtCopShort(result.precioUnitMayoreo), const Color(0xFF5EEAD4)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Identificación
        SectionCard(
          title: 'PRODUCTO / REFERENCIA',
          icon: Icons.extension_rounded,
          child: Row(
            children: [
              SizedBox(
                width: 115,
                child: TextField(
                  controller: _refCtrl,
                  decoration: const InputDecoration(labelText: 'Ref.', hintText: 'REF-019'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _prodCtrl,
                  decoration: const InputDecoration(labelText: 'Nombre del Producto'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 1. Filamento y Tiempo
        SectionCard(
          title: '1. PRODUCCIÓN (PLA Y TIEMPO)',
          icon: Icons.precision_manufacturing_rounded,
          child: Column(
            children: [
              TextField(
                controller: _gramosCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Gramos PLA (${fmtCopShort(cb.costoPorGramoPla)}/g)',
                  prefixIcon: const Icon(Icons.scale_rounded),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _horasCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Horas'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _minutosCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Min'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _segundosCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Seg'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2. Adicionales
        SectionCard(
          title: '2. ADICIONALES E INSUMOS',
          icon: Icons.add_box_outlined,
          child: Column(
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    selected: _usaCadena,
                    onSelected: (v) => setState(() => _usaCadena = v),
                    label: Text('Cadena (${fmtCopShort(cb.costoCadena)})'),
                  ),
                  FilterChip(
                    selected: _usaBolsa,
                    onSelected: (v) => setState(() => _usaBolsa = v),
                    label: Text('Bolsa (${fmtCopShort(cb.costoBolsa)})'),
                  ),
                  FilterChip(
                    selected: _llevaPintura,
                    onSelected: (v) => setState(() => _llevaPintura = v),
                    label: Text('Pintura (${fmtCopShort(cb.costoPintura)})'),
                  ),
                  FilterChip(
                    selected: _llevaBarniz,
                    onSelected: (v) => setState(() => _llevaBarniz = v),
                    label: Text('Barniz (${fmtCopShort(cb.costoBarniz)})'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _otrosCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Otros materiales (switches, imanes) COP',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Margen y Modalidad
        SectionCard(
          title: '3. MARGEN Y MODALIDAD DE VENTA',
          icon: Icons.sell_rounded,
          accentColor: AppColors.secondary,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _margenCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Margen (%)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _extraCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Extra fijo (COP)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Unidades', label: Text('Unidades (Detal)'), icon: Icon(Icons.shopping_bag_outlined, size: 17)),
                  ButtonSegment(value: 'Mayoreo', label: Text('Al Por Mayor'), icon: Icon(Icons.inventory_2_outlined, size: 17)),
                ],
                selected: {_modoVenta},
                onSelectionChanged: (sel) {
                  setState(() {
                    _modoVenta = sel.first;
                    _descuentoManual = null;
                    if (_modoVenta == 'Mayoreo' && parseIntSafe(_cantCtrl.text, 1) < 12) {
                      _cantCtrl.text = '${config.escalasMayoreo.first.cantidad}';
                    }
                  });
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Cantidad a cotizar:',
                      style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                    ),
                  ),
                  QuantityStepper(
                    value: parseIntSafe(_cantCtrl.text, 1).clamp(1, 999999),
                    onChanged: (v) {
                      setState(() {
                        _cantCtrl.text = '$v';
                        _descuentoManual = null;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Tabla Interactiva de Escalas de Mayoreo
        SectionCard(
          title: 'ESCALAS DE MAYOREO (TOCA PARA APLICAR)',
          icon: Icons.layers_rounded,
          accentColor: AppColors.warning,
          child: Column(
            children: result.escalas.map((esc) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _modoVenta = 'Mayoreo';
                      _cantCtrl.text = '${esc.cantidadMin}';
                      _descuentoManual = esc.descuentoPct;
                    });
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (_modoVenta == 'Mayoreo' && result.descuentoMayoreoPct == esc.descuentoPct)
                            ? AppColors.warning
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${esc.cantidadMin}+ unds',
                          style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '-${fmtDecimal(esc.descuentoPct)}%',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                        const Spacer(),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${fmtCopShort(esc.precioUnitDesc)} c/u',
                              style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
                            ),
                            Text(
                              'Lote: ${fmtCopShort(esc.totalLoteMin)}',
                              style: const TextStyle(color: AppColors.secondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _saveCurrentAsProduct,
                icon: const Icon(Icons.save_alt_rounded, size: 18),
                label: const Text('Guardar en BD'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => _addCurrentToCart(config),
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 19),
                label: const Text('Agregar a Cotización'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuoteCartTab(
    AppConfigModel config,
    CatalogProvider catalog,
    CalculatorProvider calc,
  ) {
    final tarifaPasaje = config.costosBase.costoPasajeBogota;
    final envioCost = calc.shippingCost(config);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        // Botón para agregar cualquier referencia del sistema directamente al carrito
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () async {
                  final selected = await showProductPickerSheet(
                    context,
                    products: catalog.allProducts,
                    title: 'Agregar Producto del Sistema',
                  );
                  if (selected != null) {
                    calc.addProductToCart(selected, config, quantity: 1, mode: 'Unidades');
                  }
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Añadir del Catálogo BD'),
              ),
            ),
            if (calc.cartItems.isNotEmpty) ...[
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Vaciar cotización',
                onPressed: calc.clearCart,
                icon: const Icon(Icons.delete_sweep_rounded, color: AppColors.danger),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        if (calc.cartItems.isEmpty)
          EmptyStateView(
            icon: Icons.shopping_cart_outlined,
            title: 'Cotización vacía',
            subtitle:
                'Agrega cualquier producto del catálogo de la base de datos o calcula una pieza en la pestaña Calculadora.',
            actionLabel: 'Explorar Catálogo BD',
            onAction: () async {
              final selected = await showProductPickerSheet(
                context,
                products: catalog.allProducts,
                title: 'Agregar Producto del Sistema',
              );
              if (selected != null) {
                calc.addProductToCart(selected, config);
              }
            },
          )
        else ...[
          // Toggle Mayoreo Global
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: calc.applyGlobalWholesale
                    ? AppColors.warning.withValues(alpha: 0.6)
                    : AppColors.border,
              ),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: calc.applyGlobalWholesale,
              onChanged: (v) => calc.setApplyGlobalWholesale(v, config),
              title: const Text(
                'Descuento Mayoreo Global por volumen',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Aplica escala según total de ${calc.totalUnits} unidades combinadas',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Lista de ítems en la cotización
          ...List.generate(calc.cartItems.length, (idx) {
            final item = calc.cartItems[idx];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (item.referencia.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.referencia,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            item.producto,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => calc.removeItem(idx, config),
                          icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.danger),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        InkWell(
                          onTap: () => calc.toggleItemMode(idx, config),
                          borderRadius: BorderRadius.circular(20),
                          child: StatusBadge.saleMode(item.modoVenta),
                        ),
                        if (item.descuentoMayoreoPct > 0) ...[
                          const SizedBox(width: 6),
                          Text(
                            '-${fmtDecimal(item.descuentoMayoreoPct)}%',
                            style: const TextStyle(
                              color: AppColors.warning,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                        const Spacer(),
                        Text(
                          '${fmtCopShort(item.precioUnitFinal)} c/u',
                          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        QuantityStepper(
                          compact: true,
                          value: item.cantidadLote,
                          onChanged: (v) => calc.updateItemQuantity(idx, v, config),
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          label: const Text('+10'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => calc.updateItemQuantity(idx, item.cantidadLote + 10, config),
                        ),
                        const Spacer(),
                        Text(
                          fmtCopShort(item.valorTotalExportar),
                          style: const TextStyle(
                            color: AppColors.secondary,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

          // Envío opcional (Pasaje Bogotá)
          SectionCard(
            title: 'ENVÍO OPCIONAL (PASAJE BOGOTÁ: ${fmtCopShort(tarifaPasaje)})',
            icon: Icons.local_shipping_outlined,
            accentColor: calc.includeShipping ? AppColors.primary : null,
            trailing: Switch(
              value: calc.includeShipping,
              onChanged: (v) {
                calc.setIncludeShipping(v, config);
                if (v) {
                  _envioMontoCtrl.text = calc.shippingCost(config).round().toString();
                }
              },
            ),
            child: calc.includeShipping
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          QuantityStepper(
                            compact: true,
                            value: calc.shippingFares,
                            onChanged: (f) {
                              calc.setShippingFares(f, config);
                              _envioMontoCtrl.text = calc.shippingCost(config).round().toString();
                            },
                          ),
                          const SizedBox(width: 8),
                          ActionChip(
                            label: const Text('1 pasaje'),
                            onPressed: () {
                              calc.setShippingFares(1, config);
                              _envioMontoCtrl.text = calc.shippingCost(config).round().toString();
                            },
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            label: const Text('2 Ida/Vta'),
                            onPressed: () {
                              calc.setShippingFares(2, config);
                              _envioMontoCtrl.text = calc.shippingCost(config).round().toString();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _envioMontoCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (v) => calc.setShippingCustomAmount(parseDoubleSafe(v, 0)),
                        decoration: const InputDecoration(
                          labelText: 'Valor a cobrar envío (COP)',
                          prefixIcon: Icon(Icons.attach_money_rounded),
                        ),
                      ),
                    ],
                  )
                : const Text(
                    'Desactivado (\$0 COP). Actívalo solo si el pedido incluye domicilio.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                  ),
          ),
          const SizedBox(height: 12),

          // Datos del Cliente y Notas
          SectionCard(
            title: 'DATOS DEL CLIENTE',
            icon: Icons.person_outline_rounded,
            child: Column(
              children: [
                TextField(
                  controller: _clienteCtrl,
                  textCapitalization: TextCapitalization.words,
                  onChanged: calc.setQuoteClient,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    hintText: 'Ej: MotoSafe Bogotá / Cliente General',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _notasCtrl,
                  onChanged: calc.setQuoteNotes,
                  decoration: const InputDecoration(
                    labelText: 'Notas (opcional)',
                    hintText: 'Color de filamento, fecha de entrega...',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Resumen Financiero Final
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.secondary.withValues(alpha: 0.5)),
            ),
            child: Column(
              children: [
                _summaryRow('Subtotal Productos (${calc.totalUnits} unds)', fmtCop(calc.subtotalProducts)),
                if (envioCost > 0) _summaryRow('Envío Bogotá', '+${fmtCop(envioCost)}', color: AppColors.primary),
                const Divider(height: 18),
                _summaryRow(
                  'VALOR TOTAL COTIZACIÓN',
                  fmtCop(calc.grandTotal(config)),
                  color: AppColors.textPrimary,
                  big: true,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Saldo Empresa: ${fmtCopShort(calc.totalEmpresaSaldo(config))}',
                      style: const TextStyle(color: AppColors.accent, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Ganancia Limpia: ${fmtCopShort(calc.totalCleanProfit())}',
                      style: const TextStyle(color: AppColors.secondary, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Botones de acción
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copyWhatsAppQuote(calc, config),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('WhatsApp'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: calc.isSavingQuote ? null : () => _saveQuote(calc, config),
                  icon: calc.isSavingQuote
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.bookmark_add_outlined, size: 18),
                  label: const Text('Guardar Cot.'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.secondary),
            onPressed: () => _showConvertToOrderDialog(calc, config),
            icon: const Icon(Icons.check_circle_outline_rounded),
            label: const Text('Convertir en Orden de Pedido'),
          ),
        ],
      ],
    );
  }

  Widget _miniStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
        Text(value, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _summaryRow(String label, String value, {Color? color, bool big = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: big ? AppColors.textPrimary : AppColors.textSecondary,
                fontSize: big ? 14 : 13,
                fontWeight: big ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color ?? AppColors.textPrimary,
              fontSize: big ? 18 : 13.5,
              fontWeight: big ? FontWeight.w900 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
