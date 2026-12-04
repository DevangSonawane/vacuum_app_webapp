import 'dart:io';

import 'package:dio/dio.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

/// Downloads an `.xlsx` from [path] and opens it. Errors from the server
/// still come back as JSON; [friendlyErrorMessage] decodes them from bytes.
Future<File> downloadAndOpenExcel(
  Dio dio,
  String path, {
  Map<String, dynamic> query = const {},
  required String fallbackFileName,
}) async {
  final res = await dio.get<List<int>>(
    path,
    queryParameters: {
      for (final e in query.entries)
        if (e.value != null && e.value.toString().isNotEmpty) e.key: e.value,
    },
    options: Options(responseType: ResponseType.bytes),
  );
  final bytes = res.data;
  if (bytes == null || bytes.isEmpty) {
    throw Exception('The server returned an empty file.');
  }

  final fileName = _fileNameFrom(res.headers) ?? fallbackFileName;
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);

  final opened = await OpenFile.open(file.path);
  if (opened.type != ResultType.done && opened.type != ResultType.noAppToOpen) {
    throw Exception(opened.message);
  }
  if (opened.type == ResultType.noAppToOpen) {
    throw Exception(
      'Saved ${file.path}, but no app is installed to open Excel files.',
    );
  }
  return file;
}

String? _fileNameFrom(Headers headers) {
  final cd = headers.value('content-disposition');
  if (cd == null) return null;
  final star = RegExp(
    r"filename\*=(?:UTF-8'')?([^;]+)",
    caseSensitive: false,
  ).firstMatch(cd);
  final plain = RegExp(
    r'filename="?([^";]+)"?',
    caseSensitive: false,
  ).firstMatch(cd);
  var name = star != null
      ? Uri.decodeComponent(star.group(1)!)
      : plain?.group(1);
  name = name?.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  if (name == null || name.isEmpty) return null;
  return name;
}
