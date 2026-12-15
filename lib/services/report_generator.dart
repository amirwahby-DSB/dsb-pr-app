import 'package:flutter/services.dart' show rootBundle;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'dart:typed_data';
import '../models/pr_request.dart';
import '../services/locale_service.dart';

/// The reporting periods offered in the Executive Dashboard export sheet.
enum ReportPeriod { daily, weekly, monthly, halfYearly, yearly }

/// Builds a PDF management report for a chosen period: summary figures,
/// a bar chart by pillar, and a detailed table (teacher, time taken, actions).
class ReportGenerator {
  /// Returns only the requests whose [PRRequest.createdAt] falls within
  /// the given [period], counting back from now.
  static List<PRRequest> filterByPeriod(List<PRRequest> requests, ReportPeriod period) {
    final now = DateTime.now();
    final cutoff = switch (period) {
      ReportPeriod.daily => now.subtract(const Duration(days: 1)),
      ReportPeriod.weekly => now.subtract(const Duration(days: 7)),
      ReportPeriod.monthly => now.subtract(const Duration(days: 30)),
      ReportPeriod.halfYearly => now.subtract(const Duration(days: 182)),
      ReportPeriod.yearly => now.subtract(const Duration(days: 365)),
    };
    return requests.where((r) => r.createdAt.isAfter(cutoff)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  static String periodLabel(ReportPeriod period) {
    final lang = LocaleService.instance.language;
    return switch (period) {
      ReportPeriod.daily => switch (lang) {
          AppLanguage.ar => 'تقرير يومي',
          AppLanguage.en => 'Daily Report',
          AppLanguage.de => 'Tagesbericht',
        },
      ReportPeriod.weekly => switch (lang) {
          AppLanguage.ar => 'تقرير أسبوعي',
          AppLanguage.en => 'Weekly Report',
          AppLanguage.de => 'Wochenbericht',
        },
      ReportPeriod.monthly => switch (lang) {
          AppLanguage.ar => 'تقرير شهري',
          AppLanguage.en => 'Monthly Report',
          AppLanguage.de => 'Monatsbericht',
        },
      ReportPeriod.halfYearly => switch (lang) {
          AppLanguage.ar => 'تقرير نصف سنوي',
          AppLanguage.en => 'Half-Yearly Report',
          AppLanguage.de => 'Halbjahresbericht',
        },
      ReportPeriod.yearly => switch (lang) {
          AppLanguage.ar => 'تقرير سنوي',
          AppLanguage.en => 'Yearly Report',
          AppLanguage.de => 'Jahresbericht',
        },
    };
  }

  /// Loads the bundled Tajawal font so Arabic (and Latin/German) glyphs
  /// render correctly in the PDF — the pdf package's default (Helvetica)
  /// has no Arabic glyphs at all.
  static Future<pw.ThemeData> _buildTheme() async {
    final regularData = await rootBundle.load('assets/fonts/Tajawal-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Tajawal-Bold.ttf');
    final regular = pw.Font.ttf(regularData);
    final bold = pw.Font.ttf(boldData);
    return pw.ThemeData.withFont(
      base: regular,
      bold: bold,
    );
  }

  /// Loads the DSBA logo to be drawn as a faint watermark behind each page.
  static Future<pw.MemoryImage> _buildWatermark() async {
    final logoData = await rootBundle.load('assets/branding/dsba_logo.jpg');
    return pw.MemoryImage(logoData.buffer.asUint8List());
  }

  /// عدد الإجراءات المسجلة لكل طلب (requestId -> count).
  /// لو فشل التحميل نرجع خريطة فاضية والتقرير يكمل عادي.
  static Future<Map<String, int>> _loadActionCounts() async {
    final counts = <String, int>{};
    try {
      final snap = await FirebaseFirestore.instance.collectionGroup('actions').get();
      for (final d in snap.docs) {
        final parentId = d.reference.parent.parent?.id;
        if (parentId != null) {
          counts[parentId] = (counts[parentId] ?? 0) + 1;
        }
      }
    } catch (_) {
      // تجاهل: التقرير يظهر بدون عدد الإجراءات
    }
    return counts;
  }

  static String _durationText(Duration d) {
    final lang = LocaleService.instance.language;
    final days = switch (lang) {
      AppLanguage.ar => 'يوم',
      AppLanguage.en => 'day(s)',
      AppLanguage.de => 'Tag(e)',
    };
    final hours = switch (lang) {
      AppLanguage.ar => 'ساعة',
      AppLanguage.en => 'hour(s)',
      AppLanguage.de => 'Std.',
    };
    final minutes = switch (lang) {
      AppLanguage.ar => 'دقيقة',
      AppLanguage.en => 'minute(s)',
      AppLanguage.de => 'Min.',
    };
    if (d.inDays >= 1) return '${d.inDays} $days';
    if (d.inHours >= 1) return '${d.inHours} $hours';
    final m = d.inMinutes < 1 ? 1 : d.inMinutes;
    return '$m $minutes';
  }

  static String _dateText(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static pw.Widget _statBox(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        margin: const pw.EdgeInsets.symmetric(horizontal: 3),
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.grey400),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
            pw.SizedBox(height: 3),
            pw.Text(value, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  static pw.Widget _barRow(String label, int value, int max) {
    final barWidth = max == 0 ? 0.0 : 300.0 * value / max;
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        children: [
          pw.SizedBox(width: 190, child: pw.Text(label, style: const pw.TextStyle(fontSize: 9))),
          pw.Container(width: barWidth, height: 9, color: PdfColors.red700),
          pw.SizedBox(width: 6),
          pw.Text('$value', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  /// Builds the PDF document bytes for the given period.
  static Future<Uint8List> buildReport({
    required List<PRRequest> allRequests,
    required ReportPeriod period,
  }) async {
    final theme = await _buildTheme();
    final logo = await _buildWatermark();
    final actionCounts = await _loadActionCounts();
    final doc = pw.Document(theme: theme);
    final filtered = filterByPeriod(allRequests, period);
    final lang = LocaleService.instance.language;
    final title = periodLabel(period);

    // Arabic reads right-to-left; English/German read left-to-right.
    final textDirection = lang == AppLanguage.ar ? pw.TextDirection.rtl : pw.TextDirection.ltr;
    final tableAlignment = lang == AppLanguage.ar ? pw.Alignment.centerRight : pw.Alignment.centerLeft;

    // ---- الأرقام الملخصة ----
    final total = filtered.length;
    final completed = filtered.where((r) => r.status == RequestStatus.completed).length;
    final open = filtered
        .where((r) =>
            r.status == RequestStatus.pending ||
            r.status == RequestStatus.inProgress ||
            r.status == RequestStatus.awaitingInfo)
        .length;
    final done = filtered
        .where((r) => r.status == RequestStatus.completed && r.completedAt != null)
        .toList();

    final noCompletedText = switch (lang) {
      AppLanguage.ar => 'لا يوجد',
      AppLanguage.en => 'N/A',
      AppLanguage.de => 'Keine',
    };
    String avgText = noCompletedText;
    if (done.isNotEmpty) {
      final totalMs = done
          .map((r) => r.completedAt!.difference(r.createdAt).inMilliseconds)
          .reduce((a, b) => a + b);
      avgText = _durationText(Duration(milliseconds: totalMs ~/ done.length));
    }

    final totalActions = filtered.fold<int>(0, (sum, r) => sum + (actionCounts[r.requestId] ?? 0));

    final pillarCounts = {
      for (final p in Pillar.values) p: filtered.where((r) => r.pillar == p).length
    };
    final maxPillar = pillarCounts.values.fold<int>(0, (a, b) => a > b ? a : b);

    // ---- النصوص ----
    final generatedOnLabel = switch (lang) {
      AppLanguage.ar => 'تاريخ الإصدار',
      AppLanguage.en => 'Generated on',
      AppLanguage.de => 'Erstellt am',
    };
    final totalLabel = switch (lang) {
      AppLanguage.ar => 'إجمالي الطلبات',
      AppLanguage.en => 'Total Requests',
      AppLanguage.de => 'Gesamtanträge',
    };
    final completedLabel = switch (lang) {
      AppLanguage.ar => 'الطلبات المكتملة',
      AppLanguage.en => 'Completed',
      AppLanguage.de => 'Abgeschlossen',
    };
    final openLabel = switch (lang) {
      AppLanguage.ar => 'الطلبات المفتوحة',
      AppLanguage.en => 'Open',
      AppLanguage.de => 'Offen',
    };
    final avgLabel = switch (lang) {
      AppLanguage.ar => 'متوسط وقت الإنجاز',
      AppLanguage.en => 'Avg. completion time',
      AppLanguage.de => 'Ø Bearbeitungsdauer',
    };
    final actionsLabel = switch (lang) {
      AppLanguage.ar => 'إجمالي الإجراءات',
      AppLanguage.en => 'Total actions',
      AppLanguage.de => 'Maßnahmen gesamt',
    };
    final byPillarLabel = switch (lang) {
      AppLanguage.ar => 'الطلبات حسب المجال',
      AppLanguage.en => 'Requests by pillar',
      AppLanguage.de => 'Anträge nach Bereich',
    };
    final detailsLabel = switch (lang) {
      AppLanguage.ar => 'تفاصيل الطلبات',
      AppLanguage.en => 'Request details',
      AppLanguage.de => 'Antragsdetails',
    };
    final noDataLabel = switch (lang) {
      AppLanguage.ar => 'لا توجد طلبات في هذه الفترة',
      AppLanguage.en => 'No requests in this period',
      AppLanguage.de => 'Keine Anträge in diesem Zeitraum',
    };
    final headers = switch (lang) {
      AppLanguage.ar => ['رقم الطلب', 'المدرس', 'العنوان', 'المجال', 'التاريخ', 'الحالة', 'الوقت المستغرق', 'الإجراءات'],
      AppLanguage.en => ['Request ID', 'Teacher', 'Title', 'Pillar', 'Date', 'Status', 'Time taken', 'Actions'],
      AppLanguage.de => ['Antrags-ID', 'Lehrkraft', 'Titel', 'Bereich', 'Datum', 'Status', 'Dauer', 'Maßnahmen'],
    };

    final rows = filtered.map((r) {
      final teacher = (r.requesterName == null || r.requesterName!.isEmpty) ? '-' : r.requesterName!;
      final timeTaken = r.completedAt != null
          ? _durationText(r.completedAt!.difference(r.createdAt))
          : '-';
      return [
        r.requestId,
        teacher,
        r.title,
        r.pillar.title, // locale-aware (ar/en/de)
        _dateText(r.createdAt),
        r.status.label, // locale-aware (ar/en/de)
        timeTaken,
        '${actionCounts[r.requestId] ?? 0}',
      ];
    }).toList();

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(28),
          textDirection: textDirection,
          buildBackground: (context) => pw.Center(
            child: pw.Opacity(
              opacity: 0.07,
              child: pw.Image(logo, width: 320),
            ),
          ),
        ),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              title,
              textDirection: textDirection,
              style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Text(
            '$generatedOnLabel: ${DateTime.now().toString().split('.').first}',
            textDirection: textDirection,
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              _statBox(totalLabel, '$total'),
              _statBox(completedLabel, '$completed'),
              _statBox(openLabel, '$open'),
              _statBox(avgLabel, avgText),
              _statBox(actionsLabel, '$totalActions'),
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            byPillarLabel,
            textDirection: textDirection,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          ...Pillar.values.map((p) => _barRow(p.title, pillarCounts[p] ?? 0, maxPillar)),
          pw.SizedBox(height: 18),
          pw.Text(
            detailsLabel,
            textDirection: textDirection,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (rows.isEmpty)
            pw.Text(
              noDataLabel,
              textDirection: textDirection,
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            )
          else
            pw.Directionality(
              textDirection: textDirection,
              child: pw.TableHelper.fromTextArray(
                headers: headers,
                data: rows,
                columnWidths: {
                  0: pw.FlexColumnWidth(2.2),
                  1: pw.FlexColumnWidth(2),
                  2: pw.FlexColumnWidth(3),
                  3: pw.FlexColumnWidth(3),
                  4: pw.FlexColumnWidth(1.7),
                  5: pw.FlexColumnWidth(1.8),
                  6: pw.FlexColumnWidth(1.7),
                  7: pw.FlexColumnWidth(1.2),
                },
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellAlignment: tableAlignment,
                headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
              ),
            ),
        ],
      ),
    );

    return doc.save();
  }
}
