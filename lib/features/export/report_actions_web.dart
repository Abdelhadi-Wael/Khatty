import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import 'drawing_exporter.dart';

const bool isWebExport = true;

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSAny> parts, _BlobOptions options);
}

extension type _BlobOptions._(JSObject _) implements JSObject {
  external factory _BlobOptions({String type});
}

@JS('URL.createObjectURL')
external String _createObjectUrl(_JsBlob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('document.createElement')
external _HtmlAnchorElement _createElement(String tag);

@JS('document.body.appendChild')
external void _appendToBody(_HtmlAnchorElement el);

@JS('window.open')
external JSAny? _windowOpen(String url, String target);

extension type _HtmlAnchorElement._(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
  external void remove();
}

void _triggerDownload(Uint8List bytes, String mimeType, String filename) {
  final blob = _JsBlob(<JSAny>[bytes.toJS].toJS, _BlobOptions(type: mimeType));
  final url = _createObjectUrl(blob);
  final anchor = _createElement('a')
    ..href = url
    ..download = filename;
  _appendToBody(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
    const Duration(seconds: 10),
    () => _revokeObjectUrl(url),
  );
}

Future<String> exportReportText({
  required String stem,
  required String content,
  DrawingExporter? exporter,
}) async {
  final filename = '$stem.txt';
  final bytes = Uint8List.fromList(utf8.encode(content));
  _triggerDownload(bytes, 'text/plain;charset=utf-8', filename);
  return filename;
}

Future<String> exportReportPdf({
  required String stem,
  required Uint8List bytes,
  DrawingExporter? exporter,
}) async {
  final filename = '$stem.pdf';
  _triggerDownload(bytes, 'application/pdf', filename);
  return filename;
}

Future<void> openPdfForPrint(Uint8List bytes, {required String stem}) async {
  final blob = _JsBlob(
    <JSAny>[bytes.toJS].toJS,
    _BlobOptions(type: 'application/pdf'),
  );
  final url = _createObjectUrl(blob);
  final opened = _windowOpen(url, '_blank');
  if (opened == null) {
    _triggerDownload(bytes, 'application/pdf', '$stem.pdf');
  }
  Future<void>.delayed(
    const Duration(seconds: 30),
    () => _revokeObjectUrl(url),
  );
}

Future<bool> shareReportPdf({
  required String stem,
  required Uint8List bytes,
  required String subject,
  required String text,
  DrawingExporter? exporter,
}) async {
  final filename = '$stem.pdf';
  try {
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, mimeType: 'application/pdf', name: filename),
        ],
        subject: subject,
        text: text,
      ),
    );
    if (result.status == ShareResultStatus.unavailable) {
      _triggerDownload(bytes, 'application/pdf', filename);
      return false;
    }
    return true;
  } catch (_) {
    _triggerDownload(bytes, 'application/pdf', filename);
    return false;
  }
}
