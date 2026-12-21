// Pantalla de Costos Base y Ajustes: permite editar y restaurar costos compartidos (PLA, luz, pasaje),
// ajustar las escalas de mayoreo, cambiar la URL del servidor API y cerrar sesión.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../models/config_model.dart';
import '../providers/auth_provider.dart';
import '../providers/config_provider.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import '../widgets/section_card.dart';
import '../widgets/server_config_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _plaCtrl = TextEditingController();
  final _luzCtrl = TextEditingController();
  final _cadenaCtrl = TextEditingController();
  final _bolsaCtrl = TextEditingController();
  final _pinturaCtrl = TextEditingController();
  final _barnizCtrl = TextEditingController();
  final _pasajeCtrl = TextEditingController();

  final List<TextEditingController> _scaleQtyCtrls = [];
  final List<TextEditingController> _scalePctCtrls = [];
  bool _initialized = false;

  void _syncControllers(AppConfigModel config) {
    final cb = config.costosBase;
    _plaCtrl.text = fmtDecimal(cb.costoPorGramoPla);
    _luzCtrl.text = fmtDecimal(cb.costoPorHoraLuz);
    _cadenaCtrl.text = fmtDecimal(cb.costoCadena);
    _bolsaCtrl.text = fmtDecimal(cb.costoBolsa);
    _pinturaCtrl.text = fmtDecimal(cb.costoPintura);
    _barnizCtrl.text = fmtDecimal(cb.costoBarniz);
    _pasajeCtrl.text = fmtDecimal(cb.costoPasajeBogota);

    for (final c in _scaleQtyCtrls) {
      c.dispose();
    }
    for (final c in _scalePctCtrls) {
      c.dispose();
    }
    _scaleQtyCtrls.clear();
    _scalePctCtrls.clear();

    for (final s in config.escalasMayoreo) {
      _scaleQtyCtrls.add(TextEditingController(text: '${s.cantidad}'));
      _scalePctCtrls.add(TextEditingController(text: fmtDecimal(s.descuentoPct)));
    }
    _initialized = true;
  }

  @override
  void dispose() {
    _plaCtrl.dispose();
    _luzCtrl.dispose();
    _cadenaCtrl.dispose();
    _bolsaCtrl.dispose();
    _pinturaCtrl.dispose();
    _barnizCtrl.dispose();
    _pasajeCtrl.dispose();
    for (final c in _scaleQtyCtrls) {
      c.dispose();
    }
    for (final c in _scalePctCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveCosts() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final configProv = context.read<ConfigProvider>();
    final scales = <WholesaleScaleModel>[];
    for (int i = 0; i < _scaleQtyCtrls.length; i++) {
      scales.add(
        WholesaleScaleModel(
          cantidad: parseIntSafe(_scaleQtyCtrls[i].text, 10),
          descuentoPct: parseDoubleSafe(_scalePctCtrls[i].text, 5),
        ),
      );
    }

    final updated = AppConfigModel(
      costosBase: BaseCostsModel(
        costoPorGramoPla: parseDoubleSafe(_plaCtrl.text, 55),
        costoPorHoraLuz: parseDoubleSafe(_luzCtrl.text, 500),
        costoCadena: parseDoubleSafe(_cadenaCtrl.text, 200),
        costoBolsa: parseDoubleSafe(_bolsaCtrl.text, 300),
        costoPintura: parseDoubleSafe(_pinturaCtrl.text, 2087),
        costoBarniz: parseDoubleSafe(_barnizCtrl.text, 3750),
        costoPasajeBogota: parseDoubleSafe(_pasajeCtrl.text, 3550),
      ),
      escalasMayoreo: scales,
      generadoresOrden: configProv.config.generadoresOrden,
    );

    final ok = await configProv.saveConfig(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Costos base guardados y sincronizados con el sistema.'
              : (configProv.errorMessage ?? 'Error al guardar costos.'),
        ),
        backgroundColor: ok ? AppColors.secondary : AppColors.danger,
      ),
    );
  }

  Future<void> _resetDefaults() async {
    final configProv = context.read<ConfigProvider>();
    final ok = await configProv.resetToDefaults();
    if (!mounted) return;
    if (ok) {
      setState(() => _syncControllers(configProv.config));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'Costos restaurados a los valores oficiales.' : 'Error al restaurar.'),
        backgroundColor: ok ? AppColors.primaryDark : AppColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final configProv = context.watch<ConfigProvider>();

    if (!_initialized && !configProv.isLoading) {
      _syncControllers(configProv.config);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Costos Base y Ajustes'),
        actions: [
          IconButton(
            tooltip: 'Recargar costos del servidor',
            onPressed: () async {
              await configProv.loadConfig();
              if (mounted) {
                setState(() => _syncControllers(configProv.config));
              }
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            // Perfil de usuario y sesión
            SectionCard(
              title: 'SESIÓN ACTIVA Y CONEXIÓN',
              icon: Icons.account_circle_outlined,
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.18),
                        child: Text(
                          (auth.user?.nombre ?? 'U').substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.user?.nombre ?? 'Usuario',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '${auth.user?.email ?? ''} · ${(auth.user?.rol ?? 'operador').toUpperCase()}',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      auth.isUsingRemoteHttps ? Icons.public_rounded : Icons.dns_rounded,
                      color: AppColors.primary,
                    ),
                    title: Text(auth.healthInfo?.databaseLabel ?? 'Servidor API REST'),
                    subtitle: Text(
                      auth.isUsingRemoteHttps
                          ? 'Internet HTTPS · ${auth.serverUrl}'
                          : auth.serverUrl,
                    ),
                    trailing: TextButton(
                      onPressed: () => showServerConfigDialog(context),
                      child: const Text('Cambiar'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Costos Base Compartidos
            SectionCard(
              title: 'COSTOS BASE DE PRODUCCIÓN (COP)',
              icon: Icons.precision_manufacturing_outlined,
              child: Column(
                children: [
                  _costField(_plaCtrl, 'Costo por gramo filamento PLA (COP/g)'),
                  const SizedBox(height: 10),
                  _costField(_luzCtrl, 'Electricidad y desgaste por hora (COP/h)'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _costField(_cadenaCtrl, 'Cadena llavero')),
                      const SizedBox(width: 10),
                      Expanded(child: _costField(_bolsaCtrl, 'Empaque / Bolsa')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _costField(_pinturaCtrl, 'Pintura')),
                      const SizedBox(width: 10),
                      Expanded(child: _costField(_barnizCtrl, 'Barniz protector')),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _costField(_pasajeCtrl, 'Valor pasaje transporte Bogotá — Envío (COP)'),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Escalas de mayoreo
            SectionCard(
              title: 'ESCALAS DE MAYOREO',
              icon: Icons.layers_outlined,
              accentColor: AppColors.warning,
              child: Column(
                children: List.generate(_scaleQtyCtrls.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 68,
                          child: Text(
                            'Nivel ${i + 1}',
                            style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Expanded(
                          child: TextFormField(
                            controller: _scaleQtyCtrls[i],
                            keyboardType: TextInputType.number,
                            validator: (v) => AppValidators.minInt(v, 1, label: 'Mín.'),
                            decoration: const InputDecoration(labelText: 'Cant. Mín.'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _scalePctCtrls[i],
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            validator: AppValidators.discountPct,
                            decoration: const InputDecoration(labelText: '% Desc.'),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: configProv.isSaving ? null : _resetDefaults,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: const Text('Restaurar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: configProv.isSaving ? null : _saveCosts,
                    icon: configProv.isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save_rounded),
                    label: const Text('Guardar Costos'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: BorderSide(color: AppColors.danger.withValues(alpha: 0.5)),
              ),
              onPressed: () async {
                await auth.logout();
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Cerrar Sesión'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _costField(TextEditingController ctrl, String label) {
    return TextFormField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: (v) => AppValidators.nonNegativeNumber(v, label: label),
      decoration: InputDecoration(labelText: label),
    );
  }
}
