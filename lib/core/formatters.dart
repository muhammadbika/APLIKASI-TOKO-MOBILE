const _monthsId = <String>[
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String formatRupiah(int amount) {
  final digits = amount.abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'Rp ${amount < 0 ? '-' : ''}$grouped';
}

String formatTanggalIndonesia(DateTime date) =>
    '${date.day} ${_monthsId[date.month - 1]} ${date.year}';

String formatTanggalIsoIndonesia(String isoDate) =>
    formatTanggalIndonesia(DateTime.parse(isoDate).toLocal());
