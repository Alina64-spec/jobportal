import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PortfolioPdf {
  static Future<Uint8List> build({
    required Map<String, dynamic> main,
    required List<Map<String, dynamic>> education,
    required List<Map<String, dynamic>> experience,
    required List<Map<String, dynamic>> projects,
    required List<Map<String, dynamic>> skills,
    required String motherTongue,
    required List<Map<String, dynamic>> languages,
  }) async {
    final doc = pw.Document();

    String s(dynamic v) => (v ?? '').toString().trim();

    final name = s(main['name']);
    final email = s(main['email']);
    final phone = s(main['phone']);
    final whatsapp = s(main['whatsapp']);
    final linkedin = s(main['linkedin']);
    final address = s(main['address']);
    final about = s(main['aboutMe']);

    pw.Widget hSpace(double v) => pw.SizedBox(height: v);

    pw.Widget sectionTitle(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 10, bottom: 6),
      child: pw.Text(
        t.toUpperCase(),
        style: pw.TextStyle(
          fontSize: 10.5,
          fontWeight: pw.FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
    );

    pw.Widget divider() => pw.Container(
      height: 1,
      color: PdfColors.grey300,
      margin: const pw.EdgeInsets.only(bottom: 8),
    );

    pw.Widget kv(String k, String v) {
      if (v.trim().isEmpty) return pw.SizedBox();
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 62,
              child: pw.Text(
                '$k:',
                style: pw.TextStyle(
                  fontSize: 9.5,
                  color: PdfColors.grey700,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                v,
                style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800),
              ),
            ),
          ],
        ),
      );
    }

    pw.Widget bullets(String text) {
      final lines = text
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (lines.isEmpty) return pw.SizedBox();

      // If user wrote paragraph, keep as paragraph
      final looksLikeBullets = lines.any((l) => l.startsWith('-') || l.startsWith('•'));
      if (!looksLikeBullets && lines.length <= 2) {
        return pw.Text(text.trim(), style: const pw.TextStyle(fontSize: 10));
      }

      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: lines.map((l) {
          final clean = l.replaceFirst(RegExp(r'^[-•]\s*'), '');
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('•  ', style: const pw.TextStyle(fontSize: 10)),
                pw.Expanded(child: pw.Text(clean, style: const pw.TextStyle(fontSize: 10))),
              ],
            ),
          );
        }).toList(),
      );
    }

    pw.Widget itemTitle(String title, {String? right}) => pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
          child: pw.Text(
            title,
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
        ),
        if (right != null && right.trim().isNotEmpty)
          pw.Text(
            right,
            style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
          ),
      ],
    );

    pw.Widget itemSub(String sub) {
      if (sub.trim().isEmpty) return pw.SizedBox();
      return pw.Padding(
        padding: const pw.EdgeInsets.only(top: 2, bottom: 4),
        child: pw.Text(
          sub,
          style: pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
        ),
      );
    }

    pw.Widget pill(String text) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400),
        borderRadius: pw.BorderRadius.circular(14),
      ),
      child: pw.Text(text, style: const pw.TextStyle(fontSize: 9.5)),
    );

    List<pw.Widget> resumeSections() {
      final widgets = <pw.Widget>[
        sectionTitle('Contact'),
        divider(),
        kv('Email', email),
        kv('Phone', phone),
        kv('WhatsApp', whatsapp),
        kv('Address', address),
        if (linkedin.isNotEmpty) kv('LinkedIn', linkedin),
        hSpace(6),
      ];

      if (about.isNotEmpty) {
        widgets.addAll([
          sectionTitle('Profile'),
          divider(),
          pw.Text(about, style: const pw.TextStyle(fontSize: 10.5)),
          hSpace(6),
        ]);
      }

      widgets.addAll([
        sectionTitle('Skills'),
        divider(),
        if (skills.isEmpty)
          pw.Text('—', style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
        else
          pw.Wrap(
            spacing: 6,
            runSpacing: 6,
            children: skills
                .map((m) => s(m['name']))
                .where((t) => t.isNotEmpty)
                .map(pill)
                .toList(),
          ),
        hSpace(6),
      ]);

      if (experience.isNotEmpty) {
        widgets.addAll([
          sectionTitle('Experience'),
          divider(),
          ...experience.map((x) {
            final des = s(x['designation']);
            final emp = s(x['employer']);
            final from = s(x['from']);
            final to = s(x['to']);
            final resp = s(x['responsibilities']);

            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  itemTitle(
                    [des, emp].where((e) => e.isNotEmpty).join(' • '),
                    right: [from, to].where((e) => e.isNotEmpty).join(' - '),
                  ),
                  if (resp.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 4),
                      child: bullets(resp),
                    ),
                ],
              ),
            );
          }),
          hSpace(2),
        ]);
      }

      if (projects.isNotEmpty) {
        widgets.addAll([
          sectionTitle('Projects'),
          divider(),
          ...projects.map((p) {
            final pn = s(p['projectName']);
            final from = s(p['from']);
            final to = s(p['to']);
            final link = s(p['link']);
            final desc = s(p['description']);

            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  itemTitle(
                    pn.isEmpty ? 'Project' : pn,
                    right: [from, to].where((e) => e.isNotEmpty).join(' - '),
                  ),
                  if (link.isNotEmpty) itemSub(link),
                  if (desc.isNotEmpty) bullets(desc),
                ],
              ),
            );
          }),
          hSpace(2),
        ]);
      }

      if (education.isNotEmpty) {
        widgets.addAll([
          sectionTitle('Education'),
          divider(),
          ...education.map((e) {
            final deg = s(e['degree']);
            final ins = s(e['institute']);
            final from = s(e['from']);
            final to = s(e['to']);
            final city = s(e['city']);
            final country = s(e['country']);

            final where = [city, country].where((x) => x.isNotEmpty).join(', ');

            return pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  itemTitle(
                    [deg, ins].where((x) => x.isNotEmpty).join(' • '),
                    right: [from, to].where((x) => x.isNotEmpty).join(' - '),
                  ),
                  if (where.isNotEmpty) itemSub(where),
                ],
              ),
            );
          }),
          hSpace(2),
        ]);
      }

      widgets.addAll([
        sectionTitle('Languages'),
        divider(),
        if (motherTongue.isNotEmpty) kv('Mother', motherTongue),
        if (languages.isEmpty)
          pw.Text('—', style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700))
        else
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: languages.map((l) {
              final ln = s(l['name']);
              final lv = s(l['level']);
              if (ln.isEmpty) return pw.SizedBox();
              return pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Text(
                  lv.isEmpty ? ln : '$ln  •  $lv',
                  style: pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
                ),
              );
            }).toList(),
          ),
      ]);

      return widgets;
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(26, 26, 26, 26),
        build: (_) => [
          // Header
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 10),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  name.isEmpty ? 'Resume' : name,
                  style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
                ),
                if ([email, phone].where((e) => e.isNotEmpty).isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 4),
                    child: pw.Text(
                      [email, phone].where((e) => e.isNotEmpty).join('  •  '),
                      style: pw.TextStyle(fontSize: 10.5, color: PdfColors.grey700),
                    ),
                  ),
              ],
            ),
          ),
          pw.Container(height: 1, color: PdfColors.grey300),
          pw.SizedBox(height: 12),

          ...resumeSections(),
        ],
      ),
    );

    return doc.save();
  }
}
