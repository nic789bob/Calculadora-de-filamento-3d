// Provider de órdenes de pedido y saldos pendientes: filtros por día/estado, KPIs y registro de abonos.
import 'package:flutter/foundation.dart';
import '../models/order_model.dart';
import '../services/api_client.dart';
import '../services/order_service.dart';

/// Administra el ciclo completo de las órdenes sincronizadas con la base de datos compartida.
class OrderProvider extends ChangeNotifier {
  final OrderService _service;

  List<OrderModel> _orders = [];
  OrdersSummary _summary = const OrdersSummary();
  List<OrderDayCount> _availableDays = [];

  String _selectedDay = ''; // '' = Todos los días
  String _selectedStatus = 'Todos'; // 'Todos' | 'Pendientes' | 'Pagados'
  String _searchQuery = '';

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  OrderProvider({required ApiClient apiClient}) : _service = OrderService(apiClient);

  List<OrderModel> get orders => List.unmodifiable(_orders);
  OrdersSummary get summary => _summary;
  List<OrderDayCount> get availableDays => List.unmodifiable(_availableDays);
  String get selectedDay => _selectedDay;
  String get selectedStatus => _selectedStatus;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  Future<void> loadOrders({bool refreshDays = true}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _service.fetchOrders(
          query: _searchQuery,
          status: _selectedStatus,
          day: _selectedDay,
        ),
        if (refreshDays) _service.fetchOrderDays(),
      ]);

      final page = results[0] as OrdersPageData;
      _orders = page.orders;
      _summary = page.summary;
      if (refreshDays && results.length > 1) {
        _availableDays = results[1] as List<OrderDayCount>;
      }
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'No se pudieron consultar las órdenes.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setDayFilter(String day) async {
    _selectedDay = day;
    await loadOrders(refreshDays: false);
  }

  Future<void> setStatusFilter(String status) async {
    _selectedStatus = status;
    await loadOrders(refreshDays: false);
  }

  Future<void> setSearchQuery(String query) async {
    _searchQuery = query;
    await loadOrders(refreshDays: false);
  }

  Future<OrderModel?> createOrder(Map<String, dynamic> payload) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _service.createOrder(payload);
      await loadOrders(refreshDays: true);
      return created;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'No se pudo registrar la orden.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<OrderModel?> updateOrder(int id, Map<String, dynamic> payload) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _service.updateOrder(id, payload);
      await loadOrders(refreshDays: true);
      return updated;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'No se pudo actualizar la orden.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Registra un abono parcial o liquida al 100% una orden vía PATCH /api/orders/:id/payment.
  Future<OrderModel?> registerPayment(
    int id, {
    double? abonoAdicional,
    double? montoAbonoFijo,
    bool marcarPagado = false,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final body = <String, dynamic>{};
      if (marcarPagado) {
        body['marcar_pagado'] = true;
      } else if (abonoAdicional != null) {
        body['abono_adicional'] = abonoAdicional;
      } else if (montoAbonoFijo != null) {
        body['monto_abono'] = montoAbonoFijo;
      }
      final updated = await _service.registerPayment(id, body);
      await loadOrders(refreshDays: false);
      return updated;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'No se pudo registrar el abono.';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> deleteOrder(int id) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteOrder(id);
      await loadOrders(refreshDays: true);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo eliminar la orden.';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
