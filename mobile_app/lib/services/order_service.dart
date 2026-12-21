// Servicio REST para gestionar órdenes de pedido, filtros diarios y abonos (/api/orders).
import '../models/order_model.dart';
import 'api_client.dart';

/// Agrupa la lista de órdenes devuelta junto con su resumen financiero.
class OrdersPageData {
  final List<OrderModel> orders;
  final OrdersSummary summary;

  const OrdersPageData({required this.orders, required this.summary});
}

class OrderService {
  final ApiClient _api;

  OrderService(this._api);

  Future<OrdersPageData> fetchOrders({
    String query = '',
    String status = 'Todos',
    String day = '',
  }) async {
    final params = <String, String>{};
    if (query.trim().isNotEmpty) params['q'] = query.trim();
    if (status.trim().isNotEmpty && status != 'Todos') params['status'] = status.trim();
    if (day.trim().isNotEmpty) params['day'] = day.trim();

    final data = await _api.get('/api/orders', queryParams: params.isEmpty ? null : params);
    final rawOrders = (data['orders'] as List?) ?? [];
    return OrdersPageData(
      orders: rawOrders.whereType<Map<String, dynamic>>().map(OrderModel.fromJson).toList(),
      summary: OrdersSummary.fromJson((data['summary'] as Map<String, dynamic>?) ?? const {}),
    );
  }

  Future<List<OrderDayCount>> fetchOrderDays() async {
    final data = await _api.get('/api/orders/days');
    final raw = (data['days'] as List?) ?? [];
    return raw.whereType<Map<String, dynamic>>().map(OrderDayCount.fromJson).toList();
  }

  Future<OrderModel> createOrder(Map<String, dynamic> payload) async {
    final data = await _api.post('/api/orders', body: payload);
    return OrderModel.fromJson((data['order'] as Map<String, dynamic>?) ?? const {});
  }

  Future<OrderModel> updateOrder(int id, Map<String, dynamic> payload) async {
    final data = await _api.put('/api/orders/$id', body: payload);
    return OrderModel.fromJson((data['order'] as Map<String, dynamic>?) ?? const {});
  }

  Future<OrderModel> registerPayment(int id, Map<String, dynamic> payload) async {
    final data = await _api.patch('/api/orders/$id/payment', body: payload);
    return OrderModel.fromJson((data['order'] as Map<String, dynamic>?) ?? const {});
  }

  Future<void> deleteOrder(int id) async {
    await _api.delete('/api/orders/$id');
  }
}
