import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/backup_service.dart';
import '../data/models.dart';
import '../data/shop_repository.dart';
import '../widgets/skeleton_loading.dart';

import '../widgets/button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({this.showBackButton = true, super.key});

  final bool showBackButton;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _receiptNote = TextEditingController();
  final _minStock = TextEditingController();

  AppSettings _settings = const AppSettings();
  String _uid = '';
  bool _loading = true;
  bool _busy = false;
  bool _catalogInitialStockAdjusted = false;
  String? _loadError;

  ShopRepository get _repo => context.read<ShopRepository>();
  BackupService get _backup => BackupService(_repo);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _receiptNote.dispose();
    _minStock.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait<Object>([
        _repo.getSettings(),
        _repo.getCurrentUid(),
        _repo.hasAdjustedCatalogInitialStock(),
      ]);
      if (!mounted) return;
      final settings = results[0] as AppSettings;
      setState(() {
        _settings = settings;
        _uid = results[1] as String;
        _catalogInitialStockAdjusted = results[2] as bool;
        _name.text = settings.storeName;
        _address.text = settings.storeAddress;
        _phone.text = settings.storePhone;
        _receiptNote.text = settings.receiptNote;
        _minStock.text = settings.defaultMinStock.toString();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Gagal memuat pengaturan';
      });
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final updated = AppSettings(
      storeName: _name.text.trim(),
      storeAddress: _address.text.trim(),
      storePhone: _phone.text.trim(),
      receiptNote: _receiptNote.text.trim(),
      openingCash: _settings.openingCash,
      defaultMinStock: int.parse(_minStock.text),
      zeroStockRule: _settings.zeroStockRule,
      barcodeEnabled: _settings.barcodeEnabled,
      printerEnabled: _settings.printerEnabled,
      recordStockExpense: _settings.recordStockExpense,
      trxSeq: _settings.trxSeq,
      lastBackupAt: _settings.lastBackupAt,
    );
    try {
      await _repo.saveSettings(updated);
      if (!mounted) return;
      setState(() => _settings = updated);
      _toast('Pengaturan disimpan');
    } catch (_) {
      if (mounted) _toast('Gagal menyimpan', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePreference(AppSettings next) async {
    setState(() {
      _settings = next;
      _busy = true;
    });
    try {
      await _repo.saveSettings(next);
    } catch (_) {
      if (mounted) _toast('Gagal menyimpan', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createBackup() async {
    setState(() => _busy = true);
    try {
      await _backup.createAndShare();
      final settings = await _repo.getSettings();
      if (!mounted) return;
      setState(() => _settings = settings);
      _toast('Cadangan siap dibagikan');
    } catch (_) {
      if (mounted) _toast('Gagal membuat cadangan', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadCatalog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Muat katalog contoh?'),
        content: const Text(
          'Barang contoh yang namanya belum ada akan ditambahkan. Harga dan stok bisa diedit.',
        ),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, false),
              ),
              child: const Text('Batal'),
            ),
          ),
          PressScale(
            child: FilledButton(
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, true),
              ),
              child: const Text('Muat'),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final count = await _repo.addMissingDefaultCatalogItems();
      if (mounted) {
        _toast(
          count == 0 ? 'Katalog sudah lengkap' : '$count barang ditambahkan',
        );
      }
    } catch (_) {
      if (mounted) _toast('Gagal memuat katalog', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _adjustInitialStock() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Atur stok awal?'),
        content: const Text(
          'Barang dengan stok di bawah 20 akan dinaikkan menjadi 20. Saldo kas tidak berubah.',
        ),
        actions: [
          PressScale(
            child: TextButton(
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, false),
              ),
              child: const Text('Batal'),
            ),
          ),
          PressScale(
            child: FilledButton(
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, true),
              ),
              child: const Text('Atur stok'),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final count = await _repo.adjustCatalogInitialStockToTwenty();
      if (!mounted) return;
      setState(() => _catalogInitialStockAdjusted = true);
      _toast(
        count == 0
            ? 'Stok awal sudah sesuai'
            : 'Stok $count barang diatur ke 20',
      );
    } catch (_) {
      if (mounted) _toast('Gagal mengatur stok awal', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    BackupDocument? backup;
    try {
      backup = await _backup.pickBackup();
    } on FormatException catch (error) {
      if (mounted) _toast(error.message, error: true);
      return;
    } catch (_) {
      if (mounted) _toast('Gagal membaca file', error: true);
      return;
    }
    if (backup == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pratinjau Cadangan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _previewRow('File', backup!.fileName),
            _previewRow(
              'Tanggal',
              backup.createdAt.isEmpty
                  ? 'Tidak tersedia'
                  : formatTanggalJamIsoIndonesia(backup.createdAt),
            ),
            _previewRow('Barang', '${backup.productCount}'),
            _previewRow('Transaksi', '${backup.transactionCount}'),
            _previewRow('Mutasi kas', '${backup.mutationCount}'),
            const SizedBox(height: 8),
            const Text('Cadangan darurat dibuat sebelum data diganti.'),
          ],
        ),
        actions: [
          PressScale(
            child: TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, false),
              ),
              child: const Text('Kembali'),
            ),
          ),
          PressScale(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 48),
                backgroundColor: AppColors.red,
                foregroundColor: AppColors.white,
              ),
              onPressed: ButtonFeedback.delayed(
                () => Navigator.pop(context, true),
              ),
              child: const Text('Pulihkan'),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final emergency = await _backup.restoreWithEmergencyBackup(backup);
      await _load();
      if (mounted) {
        _toast('Dipulihkan · darurat: ${emergency.uri.pathSegments.last}');
      }
    } catch (error) {
      if (mounted) {
        _toast(
          error is FormatException ? error.message : 'Gagal memulihkan data',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? AppColors.red : AppColors.forest,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = MediaQuery.sizeOf(context).width <= 360 ? 16.0 : 22.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
        automaticallyImplyLeading: widget.showBackButton,
      ),
      body: _loading
          ? const SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, 24, 18, 40),
              child: SkeletonSettingsForm(),
            )
          : _loadError != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_loadError!),
                  const SizedBox(height: 8),
                  PressScale(
                    child: OutlinedButton(
                      onPressed: ButtonFeedback.delayed(_load),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(120, 48),
                      ),
                      child: const Text('Coba lagi'),
                    ),
                  ),
                ],
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.fromLTRB(horizontal, 4, horizontal, 28),
                children: [
                  _sectionTitle('Identitas Toko'),
                  _textField(_name, 'Nama toko', required: true),
                  const SizedBox(height: 10),
                  _textField(_address, 'Alamat', maxLines: 2),
                  const SizedBox(height: 10),
                  _textField(_phone, 'No. HP', keyboard: TextInputType.phone),
                  const SizedBox(height: 10),
                  _textField(_receiptNote, 'Catatan struk', maxLines: 2),
                  const SizedBox(height: 10),
                  _sectionTitle('Preferensi Kasir'),
                  _textField(
                    _minStock,
                    'Batas stok menipis',
                    keyboard: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    required: true,
                    suffixText: 'barang',
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _settings.zeroStockRule,
                    decoration: _inputDecoration('Stok 0 di Kasir'),
                    items: const [
                      DropdownMenuItem(value: 'blokir', child: Text('Blokir')),
                      DropdownMenuItem(value: 'tanya', child: Text('Tanya')),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) {
                            if (value == null) return;
                            _savePreference(
                              _withSettings(zeroStockRule: value),
                            );
                          },
                  ),
                  const SizedBox(height: 8),
                  _switchRow(
                    icon: Icons.qr_code_scanner_rounded,
                    title: 'Scan Barcode Kamera',
                    value: _settings.barcodeEnabled,
                    onChanged: (value) =>
                        _savePreference(_withSettings(barcodeEnabled: value)),
                  ),
                  _switchRow(
                    icon: Icons.print_outlined,
                    title: 'Cetak Struk Bluetooth',
                    value: _settings.printerEnabled,
                    onChanged: (value) =>
                        _savePreference(_withSettings(printerEnabled: value)),
                  ),
                  const SizedBox(height: 4),
                  PressScale(
                    child: FilledButton.icon(
                      onPressed: ButtonFeedback.delayed(_busy ? null : _save),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Simpan Pengaturan'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppColors.forest,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  PressScale(
                    child: OutlinedButton.icon(
                      onPressed: ButtonFeedback.delayed(
                        _busy ? null : _loadCatalog,
                      ),
                      icon: const Icon(Icons.auto_awesome_outlined),
                      label: const Text('Muat Katalog Contoh'),
                      style: _outlineButtonStyle(),
                    ),
                  ),
                  if (!_catalogInitialStockAdjusted) ...[
                    const SizedBox(height: 8),
                    PressScale(
                      child: OutlinedButton.icon(
                        onPressed: ButtonFeedback.delayed(
                          _busy ? null : _adjustInitialStock,
                        ),
                        icon: const Icon(Icons.inventory_outlined),
                        label: const Text('Atur Stok Awal ke 20'),
                        style: _outlineButtonStyle(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  _sectionTitle('Cadangan Data'),
                  _lineRow(
                    'Cadangan terakhir',
                    _settings.lastBackupAt == null
                        ? 'Belum ada'
                        : formatTanggalJamIsoIndonesia(_settings.lastBackupAt!),
                  ),
                  const SizedBox(height: 10),
                  PressScale(
                    child: OutlinedButton.icon(
                      onPressed: ButtonFeedback.delayed(
                        _busy ? null : _createBackup,
                      ),
                      icon: const Icon(Icons.save_alt_rounded),
                      label: const Text('Buat Cadangan'),
                      style: _outlineButtonStyle(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  PressScale(
                    child: OutlinedButton.icon(
                      onPressed: ButtonFeedback.delayed(
                        _busy ? null : _restoreBackup,
                      ),
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('Pulihkan Data'),
                      style: _outlineButtonStyle(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _sectionTitle('Akun Perangkat'),
                  _lineRow('UID anonim', _compactUid(_uid)),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PressScale(
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: ButtonFeedback.delayed(
                          _uid.isEmpty
                              ? null
                              : () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: _uid),
                                  );
                                  if (mounted) _toast('UID disalin');
                                },
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Salin UID'),
                      ),
                    ),
                  ),
                  const Text(
                    'Data tersimpan online di akun perangkat ini.',
                    style: TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 14),
                    const Center(
                      child: SkeletonLoadingBlock(
                        width: 140,
                        height: 3,
                        label: '',
                        radius: 2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  AppSettings _withSettings({
    String? zeroStockRule,
    bool? barcodeEnabled,
    bool? printerEnabled,
  }) => AppSettings(
    storeName: _settings.storeName,
    storeAddress: _settings.storeAddress,
    storePhone: _settings.storePhone,
    receiptNote: _settings.receiptNote,
    openingCash: _settings.openingCash,
    defaultMinStock: _settings.defaultMinStock,
    zeroStockRule: zeroStockRule ?? _settings.zeroStockRule,
    barcodeEnabled: barcodeEnabled ?? _settings.barcodeEnabled,
    printerEnabled: printerEnabled ?? _settings.printerEnabled,
    recordStockExpense: _settings.recordStockExpense,
    trxSeq: _settings.trxSeq,
    lastBackupAt: _settings.lastBackupAt,
  );

  String _compactUid(String value) {
    if (value.length <= 18) return value;
    return '${value.substring(0, 8)}…${value.substring(value.length - 6)}';
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 10),
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  InputDecoration _inputDecoration(String label, {String? suffixText}) =>
      InputDecoration(
        labelText: label,
        suffixText: suffixText,
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      );

  Widget _textField(
    TextEditingController controller,
    String label, {
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboard,
    List<TextInputFormatter>? inputFormatters,
    String? suffixText,
  }) => TextFormField(
    controller: controller,
    maxLines: maxLines,
    keyboardType: keyboard,
    inputFormatters: inputFormatters,
    validator: required
        ? (value) =>
              value == null || value.trim().isEmpty ? 'Wajib diisi' : null
        : null,
    decoration: _inputDecoration(label, suffixText: suffixText),
  );

  Widget _lineRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: const TextStyle(color: Colors.black54)),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.deepForest,
              fontWeight: FontWeight.w700,
              fontFeatures: _tabular,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _switchRow({
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: Icon(icon, color: AppColors.forest),
    title: Text(title, style: const TextStyle(fontSize: 14)),
    value: value,
    onChanged: _busy ? null : onChanged,
    activeTrackColor: AppColors.forest,
    minTileHeight: 52,
  );

  ButtonStyle _outlineButtonStyle() => OutlinedButton.styleFrom(
    minimumSize: const Size.fromHeight(50),
    foregroundColor: AppColors.forest,
    side: const BorderSide(color: AppColors.border),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );

  Widget _previewRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(width: 88, child: Text(label)),
        Expanded(
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
