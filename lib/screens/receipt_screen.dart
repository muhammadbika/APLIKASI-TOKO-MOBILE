import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../widgets/app_lottie.dart';

import '../widgets/button_micro_interaction.dart';

const _tabular = [FontFeature.tabularFigures()];

String buildReceiptText(CheckoutResult result) {
  final settings = result.settings;
  final buffer = StringBuffer();
  buffer.writeln(settings.storeName.toUpperCase());
  if (settings.storeAddress.trim().isNotEmpty) {
    buffer.writeln(settings.storeAddress.trim());
  }
  if (settings.storePhone.trim().isNotEmpty) {
    buffer.writeln('Telp: ${settings.storePhone.trim()}');
  }
  buffer.writeln('--------------------------------');
  buffer.writeln('Kode   : ${result.trxCode}');
  buffer.writeln('Waktu  : ${formatTanggalJamIsoIndonesia(result.createdAt)}');
  buffer.writeln(
    'Bayar  : ${result.paymentMethod == 'non_tunai' ? 'Non-tunai' : 'Tunai'}',
  );
  buffer.writeln('--------------------------------');
  for (final item in result.items) {
    buffer.writeln(item.productName);
    buffer.writeln(
      '  ${item.quantity} x ${formatRupiah(item.unitPrice)} = ${formatRupiah(item.subtotal)}',
    );
  }
  buffer.writeln('--------------------------------');
  buffer.writeln('TOTAL     : ${formatRupiah(result.totalAmount)}');
  if (result.paymentMethod == 'tunai') {
    buffer.writeln('Diterima  : ${formatRupiah(result.amountReceived)}');
    buffer.writeln('Kembalian : ${formatRupiah(result.changeAmount)}');
  } else {
    buffer.writeln('Status    : Lunas (Non-tunai)');
  }
  buffer.writeln('--------------------------------');
  if (settings.receiptNote.trim().isNotEmpty) {
    buffer.writeln(settings.receiptNote.trim());
  }
  return buffer.toString().trimRight();
}

class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({required this.result, super.key});

  final CheckoutResult result;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final horizontalPad = narrow ? 14.0 : 20.0;
    final isCash = result.paymentMethod == 'tunai';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Struk'),
        automaticallyImplyLeading: false,
        actions: [
          PressScale(
            child: IconButton(
              tooltip: 'Selesai',
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              onPressed: ButtonFeedback.delayed(() => Navigator.pop(context)),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(horizontalPad, 8, horizontalPad, 24),
          children: [
            const Center(
              child: AppLottie(
                asset: 'assets/lottie/gopay_successful_payment.json',
                fallbackIcon: Icons.check_circle_outline_rounded,
                fallbackColor: AppColors.forest,
                size: 96,
                repeat: false,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Transaksi berhasil',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.forest.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.forest.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    isCash ? 'Kembalian' : 'Non-tunai · Lunas',
                    style: const TextStyle(
                      color: AppColors.forest,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isCash
                          ? formatRupiah(result.changeAmount)
                          : formatRupiah(result.totalAmount),
                      style: const TextStyle(
                        color: AppColors.deepForest,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        fontFeatures: _tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (result.hasNegativeStockWarning) ...[
              const SizedBox(height: 10),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 16,
                        color: AppColors.orange,
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Perlu koreksi stok',
                          style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            _ThermalReceiptCard(result: result),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: PressScale(
                    child: OutlinedButton.icon(
                      onPressed: ButtonFeedback.delayed(
                        () => _copyReceipt(context),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 19),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Salin Struk'),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        foregroundColor: AppColors.forest,
                        side: const BorderSide(color: AppColors.forest),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ),
                if (result.settings.printerEnabled) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: PressScale(
                      child: OutlinedButton.icon(
                        onPressed: ButtonFeedback.delayed(
                          () => _showPrinterStatus(context),
                        ),
                        icon: const Icon(Icons.print_outlined, size: 19),
                        label: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Printer'),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          foregroundColor: AppColors.forest,
                          side: const BorderSide(color: AppColors.border),
                          backgroundColor: AppColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            PressScale(
              child: FilledButton.icon(
                onPressed: ButtonFeedback.delayed(() => Navigator.pop(context)),
                icon: const Icon(Icons.add_shopping_cart_rounded),
                label: const Text('Transaksi Baru'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: AppColors.forest,
                  foregroundColor: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyReceipt(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: buildReceiptText(result)));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Struk disalin'),
          backgroundColor: AppColors.forest,
        ),
      );
  }

  void _showPrinterStatus(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Printer Bluetooth'),
      content: const Row(
        children: [
          Icon(Icons.bluetooth_searching_rounded, color: AppColors.forest),
          SizedBox(width: 12),
          Expanded(child: Text('Printer belum terhubung')),
        ],
      ),
      actions: [
        PressScale(
          child: TextButton(
            onPressed: ButtonFeedback.delayed(() => Navigator.pop(context)),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: const Text('Tutup'),
          ),
        ),
      ],
    ),
  );
}

class _ThermalReceiptCard extends StatelessWidget {
  const _ThermalReceiptCard({required this.result});

  final CheckoutResult result;

  @override
  Widget build(BuildContext context) {
    final settings = result.settings;
    final isCash = result.paymentMethod == 'tunai';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            settings.storeName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.deepForest,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
          if (settings.storeAddress.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              settings.storeAddress.trim(),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
          if (settings.storePhone.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              settings.storePhone.trim(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
                fontFeatures: _tabular,
              ),
            ),
          ],
          const _DashedDivider(),
          _kvRow('Kode', result.trxCode, boldRight: true),
          const SizedBox(height: 4),
          _kvRow('Waktu', formatTanggalJamIsoIndonesia(result.createdAt)),
          const SizedBox(height: 4),
          _kvRow('Metode', isCash ? 'Tunai' : 'Non-tunai'),
          const _DashedDivider(),
          for (final item in result.items) ...[
            Text(
              item.productName,
              style: const TextStyle(
                color: AppColors.deepForest,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            _kvRow(
              '${item.quantity} × ${formatRupiah(item.unitPrice)}',
              formatRupiah(item.subtotal),
              mutedLeft: true,
              boldRight: true,
            ),
            const SizedBox(height: 8),
          ],
          const _DashedDivider(),
          _kvRow(
            'Total',
            formatRupiah(result.totalAmount),
            boldLeft: true,
            boldRight: true,
            fontSize: 15,
          ),
          if (isCash) ...[
            const SizedBox(height: 6),
            _kvRow('Diterima', formatRupiah(result.amountReceived)),
            const SizedBox(height: 4),
            _kvRow(
              'Kembalian',
              formatRupiah(result.changeAmount),
              boldRight: true,
              rightColor: AppColors.forest,
            ),
          ] else ...[
            const SizedBox(height: 6),
            _kvRow('Status', 'Lunas', rightColor: AppColors.forest),
          ],
          if (settings.receiptNote.trim().isNotEmpty) ...[
            const _DashedDivider(),
            Text(
              settings.receiptNote.trim(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _kvRow(
    String left,
    String right, {
    bool mutedLeft = false,
    bool boldLeft = false,
    bool boldRight = false,
    Color? rightColor,
    double fontSize = 13,
  }) => Row(
    children: [
      Expanded(
        child: Text(
          left,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: mutedLeft ? Colors.black54 : AppColors.deepForest,
            fontSize: fontSize,
            fontWeight: boldLeft ? FontWeight.w700 : FontWeight.w500,
            fontFeatures: _tabular,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            right,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: rightColor ?? AppColors.deepForest,
              fontSize: fontSize,
              fontWeight: boldRight ? FontWeight.w800 : FontWeight.w500,
              fontFeatures: _tabular,
            ),
          ),
        ),
      ),
    ],
  );
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 8).floor().clamp(8, 80);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => const SizedBox(
              width: 4,
              height: 1.2,
              child: DecoratedBox(
                decoration: BoxDecoration(color: AppColors.border),
              ),
            ),
          ),
        );
      },
    ),
  );
}
