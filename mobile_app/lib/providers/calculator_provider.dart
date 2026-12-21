// Provider del cotizador multi-referencia: maneja el carrito, mayoreo global, envío Bogotá e historial.
import 'package:flutter/foundation.dart';
import '../models/config_model.dart';
import '../models/product_model.dart';
import '../models/quote_item_model.dart';
import '../models/quote_model.dart';
import '../services/api_client.dart';
import '../services/pricing_engine.dart';
import '../services/quote_service.dart';

/// Centraliza los cálculos de la cotización activa y la persistencia en GET/POST /api/quotes.
class CalculatorProvider extends ChangeNotifier {
  final QuoteService _quoteService;

  final List<QuoteItemModel> _cartItems = [];
  List<QuoteModel> _savedQuotes = [];

  bool _applyGlobalWholesale = false;
  bool _includeShipping = false;
  int _shippingFares = 2;
  bool _shippingManualAmount = false;
  double _shippingCustomAmount = 7100.0;

  String _quoteClient = '';
  String _quoteNotes = '';

  bool _isLoadingQuotes = false;
  bool _isSavingQuote = false;
  String? _errorMessage;

  CalculatorProvider({required ApiClient apiClient}) : _quoteService = QuoteService(apiClient);

  List<QuoteItemModel> get cartItems => List.unmodifiable(_cartItems);
  List<QuoteModel> get savedQuotes => List.unmodifiable(_savedQuotes);
  bool get applyGlobalWholesale => _applyGlobalWholesale;
  bool get includeShipping => _includeShipping;
  int get shippingFares => _shippingFares;
  bool get shippingManualAmount => _shippingManualAmount;
  String get quoteClient => _quoteClient;
  String get quoteNotes => _quoteNotes;
  bool get isLoadingQuotes => _isLoadingQuotes;
  bool get isSavingQuote => _isSavingQuote;
  String? get errorMessage => _errorMessage;

  int get cartCount => _cartItems.length;
  int get totalUnits => _cartItems.fold<int>(0, (acc, e) => acc + e.cantidadLote);
  double get subtotalProducts => _cartItems.fold<double>(0.0, (acc, e) => acc + e.valorTotalExportar);
  double get totalProductionCost => _cartItems.fold<double>(0.0, (acc, e) => acc + e.costoTotalLote);

  double shippingCost(AppConfigModel config) {
    if (!_includeShipping) return 0.0;
    if (_shippingManualAmount) return _shippingCustomAmount < 0 ? 0.0 : _shippingCustomAmount;
    return _shippingFares * config.costosBase.costoPasajeBogota;
  }

  int activeShippingFares(AppConfigModel config) {
    if (!_includeShipping) return 0;
    if (!_shippingManualAmount) return _shippingFares;
    final tarifa = config.costosBase.costoPasajeBogota;
    if (tarifa > 0 && _shippingFares > 0 && (_shippingCustomAmount - _shippingFares * tarifa).abs() < 1.0) {
      return _shippingFares;
    }
    return 0;
  }

  double totalEmpresaSaldo(AppConfigModel config) => totalProductionCost + shippingCost(config);
  double totalCleanProfit() => subtotalProducts - totalProductionCost;
  double grandTotal(AppConfigModel config) => subtotalProducts + shippingCost(config);

  void setQuoteClient(String value) {
    _quoteClient = value;
  }

  void setQuoteNotes(String value) {
    _quoteNotes = value;
  }

  void addProductToCart(
    ProductModel product,
    AppConfigModel config, {
    int quantity = 1,
    String mode = 'Unidades',
    double? discountPct,
  }) {
    final existingIdx = _cartItems.indexWhere(
      (it) =>
          (it.productId != null && it.productId == product.id) ||
          (it.referencia.isNotEmpty && it.referencia.toUpperCase() == product.referencia.toUpperCase()),
    );

    if (existingIdx >= 0) {
      final current = _cartItems[existingIdx];
      final newQty = current.cantidadLote + quantity;
      final newDesc = current.modoVenta == 'Mayoreo'
          ? PricingEngine.discountForQuantity(newQty, config.escalasMayoreo)
          : 0.0;
      _cartItems[existingIdx] = current.recalculated(cantidad: newQty, descuentoPct: newDesc);
    } else {
      final desc = mode == 'Mayoreo'
          ? (discountPct ?? PricingEngine.discountForQuantity(quantity, config.escalasMayoreo))
          : 0.0;
      _cartItems.add(
        QuoteItemModel.fromProduct(
          product,
          cantidad: quantity,
          modoVenta: mode,
          descuentoPct: desc,
        ),
      );
    }

    _recalculateGlobalIfNeeded(config);
    notifyListeners();
  }

  void addCustomItemToCart(QuoteItemModel item, AppConfigModel config) {
    final existingIdx = _cartItems.indexWhere(
      (it) =>
          item.referencia.isNotEmpty &&
          item.referencia.toUpperCase() != 'SIN-REF' &&
          it.referencia.toUpperCase() == item.referencia.toUpperCase(),
    );

    if (existingIdx >= 0) {
      _cartItems[existingIdx] = item;
    } else {
      _cartItems.add(item);
    }

    _recalculateGlobalIfNeeded(config);
    notifyListeners();
  }

  void updateItemQuantity(int index, int newQuantity, AppConfigModel config) {
    if (index < 0 || index >= _cartItems.length) return;
    final safeQty = newQuantity.clamp(1, 999999);
    final it = _cartItems[index];
    final desc = it.modoVenta == 'Mayoreo'
        ? PricingEngine.discountForQuantity(safeQty, config.escalasMayoreo)
        : 0.0;
    _cartItems[index] = it.recalculated(cantidad: safeQty, descuentoPct: desc);
    _recalculateGlobalIfNeeded(config);
    notifyListeners();
  }

  void toggleItemMode(int index, AppConfigModel config) {
    if (index < 0 || index >= _cartItems.length) return;
    _applyGlobalWholesale = false;
    final it = _cartItems[index];
    final nextMode = it.modoVenta == 'Mayoreo' ? 'Unidades' : 'Mayoreo';
    final nextDesc = nextMode == 'Mayoreo'
        ? PricingEngine.discountForQuantity(it.cantidadLote, config.escalasMayoreo)
        : 0.0;
    _cartItems[index] = it.recalculated(modo: nextMode, descuentoPct: nextDesc);
    notifyListeners();
  }

  void removeItem(int index, AppConfigModel config) {
    if (index < 0 || index >= _cartItems.length) return;
    _cartItems.removeAt(index);
    _recalculateGlobalIfNeeded(config);
    notifyListeners();
  }

  void setApplyGlobalWholesale(bool value, AppConfigModel config) {
    _applyGlobalWholesale = value;
    if (value) {
      _recalculateGlobalIfNeeded(config);
    } else {
      for (int i = 0; i < _cartItems.length; i++) {
        final it = _cartItems[i];
        final desc = it.modoVenta == 'Mayoreo'
            ? PricingEngine.discountForQuantity(it.cantidadLote, config.escalasMayoreo)
            : 0.0;
        _cartItems[i] = it.recalculated(descuentoPct: desc);
      }
    }
    notifyListeners();
  }

  void _recalculateGlobalIfNeeded(AppConfigModel config) {
    if (!_applyGlobalWholesale || _cartItems.isEmpty) return;
    final total = totalUnits;
    final descGlobal = PricingEngine.discountForQuantity(total, config.escalasMayoreo);
    for (int i = 0; i < _cartItems.length; i++) {
      _cartItems[i] = _cartItems[i].recalculated(modo: 'Mayoreo', descuentoPct: descGlobal);
    }
  }

  void setIncludeShipping(bool enabled, AppConfigModel config) {
    _includeShipping = enabled;
    if (enabled && !_shippingManualAmount) {
      _shippingCustomAmount = _shippingFares * config.costosBase.costoPasajeBogota;
    }
    notifyListeners();
  }

  void setShippingFares(int fares, AppConfigModel config) {
    _shippingFares = fares.clamp(1, 50);
    _shippingManualAmount = false;
    _shippingCustomAmount = _shippingFares * config.costosBase.costoPasajeBogota;
    _includeShipping = true;
    notifyListeners();
  }

  void setShippingCustomAmount(double amount) {
    _shippingManualAmount = true;
    _shippingCustomAmount = amount < 0 ? 0.0 : amount;
    _includeShipping = true;
    notifyListeners();
  }

  void clearCart() {
    _cartItems.clear();
    _applyGlobalWholesale = false;
    _includeShipping = false;
    _shippingManualAmount = false;
    _shippingFares = 2;
    _quoteNotes = '';
    notifyListeners();
  }

  void loadQuoteIntoCart(QuoteModel quote, AppConfigModel config) {
    _cartItems
      ..clear()
      ..addAll(quote.items);
    _applyGlobalWholesale = quote.aplicarMayoreoGlobal;
    _quoteClient = quote.cliente;
    _quoteNotes = quote.notas;
    _includeShipping = quote.costoEnvio > 0;
    if (quote.costoEnvio > 0) {
      if (quote.pasajesEnvio > 0) {
        _shippingFares = quote.pasajesEnvio;
        _shippingManualAmount = false;
        _shippingCustomAmount = quote.costoEnvio;
      } else {
        _shippingManualAmount = true;
        _shippingCustomAmount = quote.costoEnvio;
      }
    }
    _recalculateGlobalIfNeeded(config);
    notifyListeners();
  }

  Future<void> loadSavedQuotes({String query = ''}) async {
    _isLoadingQuotes = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _savedQuotes = await _quoteService.fetchQuotes(query: query);
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'No se pudo cargar el historial de cotizaciones.';
    } finally {
      _isLoadingQuotes = false;
      notifyListeners();
    }
  }

  /// Guarda la cotización actual en la base de datos a través de POST /api/quotes.
  Future<QuoteModel?> saveCurrentQuote({
    required String cliente,
    required String notas,
    required AppConfigModel config,
  }) async {
    if (_cartItems.isEmpty) {
      _errorMessage = 'Agrega al menos un producto antes de guardar la cotización.';
      notifyListeners();
      return null;
    }

    _isSavingQuote = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final saved = await _quoteService.createQuote(
        cliente: cliente,
        notas: notas,
        aplicarMayoreoGlobal: _applyGlobalWholesale,
        costoEnvio: shippingCost(config),
        pasajesEnvio: activeShippingFares(config),
        items: _cartItems,
      );
      _savedQuotes = [saved, ..._savedQuotes];
      return saved;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'No se pudo guardar la cotización en la base de datos.';
      return null;
    } finally {
      _isSavingQuote = false;
      notifyListeners();
    }
  }

  Future<bool> deleteSavedQuote(int id) async {
    try {
      await _quoteService.deleteQuote(id);
      _savedQuotes = _savedQuotes.where((q) => q.id != id).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }
}
