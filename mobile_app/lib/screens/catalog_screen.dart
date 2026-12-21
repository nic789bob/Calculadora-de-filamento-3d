// Pantalla del Catálogo 3D: consulta todos los productos de la base de datos compartida,
// permite buscar, ver detalle de costos/escalas, enviar a cotizar, editar o eliminar.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../models/product_model.dart';
import '../providers/calculator_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/config_provider.dart';
import '../utils/formatters.dart';
import '../widgets/state_views.dart';
import 'product_form_screen.dart';

class CatalogScreen extends StatefulWidget {
  final VoidCallback onGoToCalculator;

  const CatalogScreen({super.key, required this.onGoToCalculator});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _addToQuote(ProductModel product) {
    final calc = context.read<CalculatorProvider>();
    final config = context.read<ConfigProvider>().config;
    calc.addProductToCart(product, config, quantity: 1, mode: 'Unidades');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('[${product.referencia}] ${product.producto} añadido al cotizador.'),
        action: SnackBarAction(
          label: 'Ir a Cotizar',
          textColor: AppColors.primary,
          onPressed: widget.onGoToCalculator,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(ProductModel product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Eliminar Producto'),
        content: Text(
          '¿Deseas eliminar [${product.referencia}] ${product.producto} del catálogo compartido?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final catalog = context.read<CatalogProvider>();
    final ok = await catalog.deleteProduct(product.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Producto ${product.referencia} eliminado.'
              : (catalog.errorMessage ?? 'Error al eliminar producto.'),
        ),
        backgroundColor: ok ? AppColors.secondary : AppColors.danger,
      ),
    );
  }

  void _showProductDetail(ProductModel product) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        product.referencia,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        product.producto,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _detailRow('Filamento PLA', '${fmtDecimal(product.gramos)} g (${fmtCop(product.costoMaterial)})'),
                _detailRow('Tiempo de impresión', '${product.tiempoFormateado} (${fmtCop(product.costoTiempo)})'),
                _detailRow('Adicionales', fmtCop(product.costoAdicionales)),
                _detailRow('Costo base unitario', fmtCop(product.costoProduccionUnit), color: AppColors.danger),
                _detailRow('Margen aplicado', '${fmtDecimal(product.margenPct)}% (+${fmtCopShort(product.montoExtra)} extra)'),
                const Divider(height: 22),
                _detailRow('Precio Venta Detal (1 und)', fmtCop(product.precioVentaUnit), color: AppColors.primary, bold: true),
                _detailRow('Ganancia limpia unitaria', fmtCop(product.gananciaUnitNormal), color: AppColors.secondary, bold: true),
                if (product.escalas.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Escalas de Mayoreo',
                    style: TextStyle(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...product.escalas.map(
                    (e) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Text(
                            '${e.cantidadMin}+ unds (-${fmtDecimal(e.descuentoPct)}%)',
                            style: const TextStyle(
                              color: AppColors.warning,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${fmtCopShort(e.precioUnitDesc)} c/u',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProductFormScreen(editingProduct: product),
                            ),
                          );
                        },
                        icon: const Icon(Icons.edit_rounded, size: 18),
                        label: const Text('Editar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _addToQuote(product);
                        },
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                        label: const Text('Cotizar'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _detailRow(String label, String value, {Color? color, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ),
          Text(
            value,
            style: TextStyle(
              color: color ?? AppColors.textPrimary,
              fontSize: 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final products = catalog.filteredProducts;

    return Scaffold(
      appBar: AppBar(
        title: Text('Catálogo 3D (${catalog.allProducts.length})'),
        actions: [
          IconButton(
            tooltip: 'Recargar catálogo',
            onPressed: catalog.loadProducts,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ProductFormScreen()),
          );
        },
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo Producto'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: catalog.setSearchQuery,
              decoration: InputDecoration(
                hintText: 'Buscar por REF-XXX o nombre del producto...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: catalog.searchQuery.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          catalog.setSearchQuery('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: Builder(
              builder: (_) {
                if (catalog.isLoading && catalog.allProducts.isEmpty) {
                  return const LoadingView(message: 'Consultando catálogo en la base de datos...');
                }
                if (catalog.errorMessage != null && catalog.allProducts.isEmpty) {
                  return ErrorStateView(
                    message: catalog.errorMessage!,
                    onRetry: catalog.loadProducts,
                  );
                }
                if (products.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.inventory_2_outlined,
                    title: catalog.searchQuery.isNotEmpty
                        ? 'Sin resultados'
                        : 'Catálogo vacío',
                    subtitle: catalog.searchQuery.isNotEmpty
                        ? 'Prueba con otra referencia o nombre.'
                        : 'Registra tu primera pieza 3D para cotizarla en segundos.',
                    actionLabel: catalog.searchQuery.isEmpty ? 'Crear Producto' : null,
                    onAction: catalog.searchQuery.isEmpty
                        ? () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const ProductFormScreen()),
                            )
                        : null,
                  );
                }

                return RefreshIndicator(
                  onRefresh: catalog.loadProducts,
                  color: AppColors.primary,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 92),
                    itemCount: products.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final p = products[idx];
                      return InkWell(
                        onTap: () => _showProductDetail(p),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(14),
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Text(
                                      p.referencia.isNotEmpty ? p.referencia : '#${p.id}',
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      p.producto,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    color: AppColors.cardElevated,
                                    onSelected: (value) {
                                      if (value == 'edit') {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => ProductFormScreen(editingProduct: p),
                                          ),
                                        );
                                      } else if (value == 'delete') {
                                        _confirmDelete(p);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Row(
                                          children: [
                                            Icon(Icons.edit_rounded, size: 18),
                                            SizedBox(width: 8),
                                            Text('Editar producto'),
                                          ],
                                        ),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.danger),
                                            SizedBox(width: 8),
                                            Text('Eliminar', style: TextStyle(color: AppColors.danger)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  _specChip(Icons.scale_rounded, '${fmtDecimal(p.gramos)}g PLA'),
                                  _specChip(Icons.timer_outlined, p.tiempoFormateado),
                                  _specChip(Icons.percent_rounded, 'Margen ${fmtDecimal(p.margenPct)}%'),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Costo: ${fmtCopShort(p.costoProduccionUnit)}  ·  Ganancia: ${fmtCopShort(p.gananciaUnitNormal)}',
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Detal: ${fmtCop(p.precioVentaUnit)}',
                                          style: const TextStyle(
                                            color: AppColors.secondary,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed: () => _addToQuote(p),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.primary.withValues(alpha: 0.16),
                                      foregroundColor: AppColors.primary,
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                    ),
                                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 17),
                                    label: const Text('Cotizar'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _specChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
      ],
    );
  }
}
