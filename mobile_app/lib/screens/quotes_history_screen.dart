// Pantalla de historial de cotizaciones guardadas en la base de datos.
// Permite recargar una cotización al carrito, copiar su texto de WhatsApp o eliminarla.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../models/quote_model.dart';
import '../providers/calculator_provider.dart';
import '../providers/config_provider.dart';
import '../services/whatsapp_formatter.dart';
import '../utils/formatters.dart';
import '../widgets/state_views.dart';

class QuotesHistoryScreen extends StatefulWidget {
  final VoidCallback onQuoteLoadedToCart;
  final VoidCallback onOrderCreated;

  const QuotesHistoryScreen({
    super.key,
    required this.onQuoteLoadedToCart,
    required this.onOrderCreated,
  });

  @override
  State<QuotesHistoryScreen> createState() => _QuotesHistoryScreenState();
}

class _QuotesHistoryScreenState extends State<QuotesHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CalculatorProvider>().loadSavedQuotes();
      }
    });
  }

  Future<void> _copyWhatsApp(QuoteModel quote) async {
    final text = WhatsAppFormatter.formatQuotation(
      cliente: quote.cliente,
      items: quote.items,
      costoEnvio: quote.costoEnvio,
      pasajesEnvio: quote.pasajesEnvio,
      fecha: quote.fecha,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cotización ${quote.codigo} copiada para WhatsApp.'),
        backgroundColor: AppColors.primaryDark,
      ),
    );
  }

  Future<void> _deleteQuote(QuoteModel quote) async {
    final ok = await context.read<CalculatorProvider>().deleteSavedQuote(quote.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Cotización ${quote.codigo} eliminada.' : 'No se pudo eliminar.'),
        backgroundColor: ok ? AppColors.secondary : AppColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final calc = context.watch<CalculatorProvider>();
    final config = context.watch<ConfigProvider>().config;

    return Scaffold(
      appBar: AppBar(
        title: Text('Cotizaciones Guardadas (${calc.savedQuotes.length})'),
        actions: [
          IconButton(
            onPressed: calc.loadSavedQuotes,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Builder(
        builder: (_) {
          if (calc.isLoadingQuotes && calc.savedQuotes.isEmpty) {
            return const LoadingView(message: 'Cargando cotizaciones...');
          }
          if (calc.errorMessage != null && calc.savedQuotes.isEmpty) {
            return ErrorStateView(
              message: calc.errorMessage!,
              onRetry: calc.loadSavedQuotes,
            );
          }
          if (calc.savedQuotes.isEmpty) {
            return const EmptyStateView(
              icon: Icons.description_outlined,
              title: 'Sin cotizaciones guardadas',
              subtitle: 'Cuando guardes una cotización desde el Cotizador 3D, aparecerá aquí con su desglose completo.',
            );
          }

          return RefreshIndicator(
            onRefresh: calc.loadSavedQuotes,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: calc.savedQuotes.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final q = calc.savedQuotes[idx];
                return Container(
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
                              color: AppColors.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              q.codigo,
                              style: const TextStyle(
                                color: AppColors.accent,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              q.cliente,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Text(
                            fmtCopShort(q.valorTotal),
                            style: const TextStyle(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${q.fecha} · ${q.items.length} ref(s) · ${q.cantidadTotal} unds'
                        '${q.costoEnvio > 0 ? ' · Envío ${fmtCopShort(q.costoEnvio)}' : ''}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      ...q.items.take(3).map(
                        (it) => Text(
                          '• ${it.referencia.isNotEmpty ? '[${it.referencia}] ' : ''}${it.producto} (x${it.cantidadLote}) — ${fmtCopShort(it.valorTotalExportar)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.textPrimary, fontSize: 12.5),
                        ),
                      ),
                      if (q.items.length > 3)
                        Text(
                          '+ ${q.items.length - 3} referencia(s) más...',
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _copyWhatsApp(q),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('WhatsApp'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonalIcon(
                            onPressed: () {
                              calc.loadQuoteIntoCart(q, config);
                              Navigator.of(context).pop();
                              widget.onQuoteLoadedToCart();
                            },
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            icon: const Icon(Icons.edit_note_rounded, size: 17),
                            label: const Text('Cargar'),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () => _deleteQuote(q),
                            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 20),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
