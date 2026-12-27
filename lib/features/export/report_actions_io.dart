import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import 'drawing_exporter.dart';

const bool isWebExport = false;

Future<String> exportReportText({
  required String stem,
  required String content,
  DrawingExporter? exporter,
}) async {
  final file = await (exporter ?? DrawingExporter()).saveText(stem, content);
  return file.path;
}

Future<String> exportReportPdf({
  required String stem,
  required Uint8List bytes,
  DrawingExporter? exporter,
}) async {
  final file = await (exporter ?? DrawingExporter()).saveBytes(
    stem,
    'pdf',
    bytes,
  );
  return file.path;
}

Future<void> openPdfForPrint(Uint8List bytes, {required String stem}) async {
  // Handled by browser on Web; desktop/mobile users save or share the PDF.
}

Future<bool> shareReportPdf({
  required String stem,
  required Uint8List bytes,
  required String subject,
  required String text,
  DrawingExporter? exporter,
}) async {
  final path = await exportReportPdf(
    stem: stem,
    bytes: bytes,
    exporter: exporter,
  );
  await SharePlus.instance.share(
    ShareParams(files: [XFile(path)], subject: subject, text: text),
  );
  return true;
}
