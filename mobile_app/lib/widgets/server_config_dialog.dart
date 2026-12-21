// Diálogo reutilizable para cambiar y probar la URL del backend Node.js (Internet remoto, emulador o Wi-Fi LAN).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../utils/validators.dart';

Future<void> showServerConfigDialog(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final urlCtrl = TextEditingController(text: auth.serverUrl);
  final keyCtrl = TextEditingController(text: auth.remoteLinkKey);
  final formKey = GlobalKey<FormState>();

  bool autoRemote = auth.autoRemoteEnabled;
  String? statusMsg;
  bool isSuccess = false;
  bool busy = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: AppColors.card,
            title: const Row(
              children: [
                Icon(Icons.public_rounded, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(child: Text('Conexión al PC Principal')),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Bloque 1: Acceso desde cualquier red (4G/5G u otro Wi-Fi)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: autoRemote,
                            onChanged: busy
                                ? null
                                : (v) => setState(() => autoRemote = v),
                            title: const Text(
                              'Auto-conexión por Internet',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                            subtitle: const Text(
                              'Funciona en 4G/5G y cualquier Wi-Fi mientras el PC Principal esté prendido.',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: keyCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Clave de enlace remoto',
                              hintText: 'Misma clave REMOTE_DISCOVERY_KEY del PC',
                              prefixIcon: Icon(Icons.vpn_key_outlined, size: 19),
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: busy
                                  ? null
                                  : () async {
                                      setState(() {
                                        busy = true;
                                        statusMsg = null;
                                      });
                                      try {
                                        final info = await auth.discoverRemotePcNow(
                                          overrideKey: keyCtrl.text,
                                        );
                                        urlCtrl.text = auth.serverUrl;
                                        setState(() {
                                          autoRemote = true;
                                          isSuccess = true;
                                          statusMsg =
                                              'Conectado por Internet (${auth.serverUrl})\n${info.databaseLabel} · ${info.productos} productos · ${info.ordenes} órdenes.';
                                        });
                                      } catch (e) {
                                        setState(() {
                                          isSuccess = false;
                                          statusMsg = e.toString();
                                        });
                                      } finally {
                                        setState(() => busy = false);
                                      }
                                    },
                              icon: busy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.radar_rounded, size: 18),
                              label: const Text('Detectar PC por Internet'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Bloque 2: URL manual (Emulador / Wi-Fi local)
                    const Text(
                      'URL actual / conexión manual:',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: urlCtrl,
                      validator: AppValidators.serverUrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'URL del Servidor',
                        hintText: 'https://xxxx.trycloudflare.com',
                        prefixIcon: Icon(Icons.link_rounded),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('Emulador Android'),
                          onPressed: () => urlCtrl.text = 'http://10.0.2.2:3000',
                        ),
                        ActionChip(
                          label: const Text('Localhost'),
                          onPressed: () => urlCtrl.text = 'http://localhost:3000',
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Por defecto: ${ApiConfig.defaultBaseUrl}',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                    ),
                    if (statusMsg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (isSuccess ? AppColors.secondary : AppColors.danger)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSuccess ? AppColors.secondary : AppColors.danger,
                          ),
                        ),
                        child: Text(
                          statusMsg!,
                          style: TextStyle(
                            color: isSuccess ? AppColors.secondary : AppColors.danger,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cerrar'),
              ),
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setState(() {
                          busy = true;
                          statusMsg = null;
                        });
                        try {
                          await auth.setAutoRemoteConfig(
                            enabled: autoRemote,
                            key: keyCtrl.text,
                          );
                          final info = await auth.updateServerUrl(urlCtrl.text);
                          setState(() {
                            isSuccess = true;
                            statusMsg =
                                'Conectado a ${info.databaseLabel} (${info.productos} productos, ${info.ordenes} órdenes).';
                          });
                        } catch (e) {
                          setState(() {
                            isSuccess = false;
                            statusMsg = e.toString();
                          });
                        } finally {
                          setState(() => busy = false);
                        }
                      },
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Guardar URL'),
              ),
            ],
          );
        },
      );
    },
  );
}
