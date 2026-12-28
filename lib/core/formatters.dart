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

const _monthsShortId = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String formatTanggalPendekIndonesia(DateTime date) =>
    '${date.day} ${_monthsShortId[date.month - 1]} ${date.year}';

String formatBulanTahunIndonesia(DateTime date) =>
    '${_monthsId[date.month - 1]} ${date.year}';

String formatJamIndonesia(DateTime date) {
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String formatTanggalJamIndonesia(DateTime date) =>
    '${formatTanggalIndonesia(date)}, ${formatJamIndonesia(date)}';

String formatTanggalJamIsoIndonesia(String isoDate) =>
    formatTanggalJamIndonesia(DateTime.parse(isoDate).toLocal());
