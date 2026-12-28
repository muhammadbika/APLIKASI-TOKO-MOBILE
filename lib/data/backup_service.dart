import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'shop_repository.dart';

class BackupDocument {
  const BackupDocument({
    required this.fileName,
    required this.data,
    required this.createdAt,
    required this.productCount,
    required this.transactionCount,
    required this.mutationCount,
  });

  final String fileName;
  final Map<String, Object?> data;
  final String createdAt;
  final int productCount;
  final int transactionCount;
  final int mutationCount;

  static BackupDocument parse(String fileName, Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'toko_andien_backup' ||
        decoded['version'] != 1 ||
        decoded['collections'] is! Map) {
      throw const FormatException('Format cadangan tidak dikenali.');
    }
    final collections = decoded['collections'] as Map;
    List rows(String name) {
      final value = collections[name];
      if (value is! List) throw FormatException('Data $name tidak lengkap.');
      return value;
    }

    return BackupDocument(
      fileName: fileName,
      data: Map<String, Object?>.from(decoded),
      createdAt: decoded['created_at']?.toString() ?? '',
      productCount: rows('products').length,
      transactionCount: rows('transactions').length,
      mutationCount: rows('cash_mutations').length,
    );
  }
}

class BackupService {
  const BackupService(this.repository);

  final ShopRepository repository;

  Future<File> _writeLocal(String fileName, Map<String, Object?> data) async {
    final directory = await getApplicationDocumentsDirectory();
    final backupDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}cadangan',
    );
    await backupDirectory.create(recursive: true);
    final file = File(
      '${backupDirectory.path}${Platform.pathSeparator}$fileName',
    );
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    return file;
  }

  Future<void> createAndShare() async {
    final data = await repository.createBackupData();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = await _writeLocal('toko-andien-$timestamp.json', data);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        title: 'Cadangan Toko Andien',
      ),
    );
  }

  Future<BackupDocument?> pickBackup() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result.isEmpty) return null;
    final picked = result.single;
    final bytes = await picked.readAsBytes();
    return BackupDocument.parse(picked.name, bytes);
  }

  Future<File> restoreWithEmergencyBackup(BackupDocument backup) async {
    final emergency = await repository.createBackupData(
      updateLastBackup: false,
    );
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final emergencyFile = await _writeLocal(
      'darurat-sebelum-pulih-$timestamp.json',
      emergency,
    );
    await repository.restoreBackupData(backup.data);
    return emergencyFile;
  }
}
