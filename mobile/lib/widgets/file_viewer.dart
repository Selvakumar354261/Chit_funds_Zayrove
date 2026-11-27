import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../api.dart';
import 'common.dart';

/// Fetch a member's uploaded file (needs the auth header) and show it full screen.
Future<void> openMemberFile(BuildContext context, int memberId, String kind, String title) async {
  try {
    final (bytes, type) = await api.getBytes('/members/$memberId/files/$kind');
    if (!context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 18)),
        ),
        body: type.contains('pdf')
            ? PdfPreview(
                build: (_) async => bytes,
                canChangeOrientation: false,
                canChangePageFormat: false,
                canDebug: false,
                pdfFileName: '$title.pdf',
              )
            : InteractiveViewer(maxScale: 6, child: Center(child: Image.memory(bytes))),
      ),
    ));
  } catch (e) {
    if (context.mounted) toast(context, e.toString(), error: true);
  }
}
