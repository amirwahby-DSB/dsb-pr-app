import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:printing/printing.dart';
import '../models/app_user.dart';
import '../models/pr_request.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../services/report_generator.dart';
import '../theme/app_theme.dart';
import '../widgets/kpi_card.dart';
import 'executive_dashboard_strings.dart';

/// نصوص إضافية (AR/EN/DE) للوحة التقارير الحية
class _Extra {
  static AppLanguage get _lang => LocaleService.instance.language;

  static String get activeRequests => switch (_lang) {
        AppLanguage.ar => 'طلبات مفتوحة',
        AppLanguage.en => 'Open requests',
        AppLanguage.de => 'Offene Anträge',
      };

  static String get actionsLogged => switch (_lang) {
        AppLanguage.ar => 'إجراءات مسجلة',
        AppLanguage.en => 'Actions logged',
        AppLanguage.de => 'Erfasste Maßnahmen',
      };

  static String get byPillar => switch (_lang) {
        AppLanguage.ar => 'الطلبات حسب المجال',
        AppLanguage.en => 'Requests by pillar',
        AppLanguage.de => 'Anträge nach Bereich',
      };

  static String get byStatus => switch (_lang) {
        AppLanguage.ar => 'الطلبات حسب الحالة',
        AppLanguage.en => 'Requests by status',
        AppLanguage.de => 'Anträge nach Status',
      };

  static String get loadError => switch (_lang) {
        AppLanguage.ar => 'تعذر تحميل البيانات، تأكد من الاتصال وحاول مرة أخرى',
        AppLanguage.en => 'Could not load data, check your connection and try again',
        AppLanguage.de => 'Daten konnten nicht geladen werden, bitte Verbindung prüfen',
      };

  static String get exportError => switch (_lang) {
        AppLanguage.ar => 'تعذر إنشاء التقرير، حاول مرة أخرى',
        AppLanguage.en => 'Could not create the report, please try again',
        AppLanguage.de => 'Bericht konnte nicht erstellt werden, bitte erneut versuchen',
      };

  static String get noCompleted => switch (_lang) {
        AppLanguage.ar => 'لا توجد طلبات مكتملة بعد',
        AppLanguage.en => 'No completed requests yet',
        AppLanguage.de => 'Noch keine abgeschlossenen Anträge',
      };

  static String durationText(Duration d) {
    final days = switch (_lang) {
      AppLanguage.ar => 'يوم',
      AppLanguage.en => 'day(s)',
      AppLanguage.de => 'Tag(e)',
    };
    final hours = switch (_lang) {
      AppLanguage.ar => 'ساعة',
      AppLanguage.en => 'hour(s)',
      AppLanguage.de => 'Std.',
    };
    final minutes = switch (_lang) {
      AppLanguage.ar => 'دقيقة',
      AppLanguage.en => 'minute(s)',
      AppLanguage.de => 'Min.',
    };
    if (d.inDays >= 1) return '${d.inDays} $days';
    if (d.inHours >= 1) return '${d.inHours} $hours';
    final m = d.inMinutes < 1 ? 1 : d.inMinutes;
    return '$m $minutes';
  }
}

List<PRRequest> _parseRequests(QuerySnapshot<Map<String, dynamic>> snapshot) {
  final list = <PRRequest>[];
  for (final doc in snapshot.docs) {
    try {
      list.add(PRRequest.fromJson(doc.data()));
    } catch (_) {
      // تجاهل أي مستند بيانات غير صالحة
    }
  }
  return list;
}

class ExecutiveDashboardScreen extends StatelessWidget {
  const ExecutiveDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = MockDataService.instance.currentUser;

    if (!currentUser.role.canViewDashboard) {
      return Scaffold(
        appBar: AppBar(
          title: Text(ExecutiveDashboardStrings.title),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 56, color: DSBAColors.textMuted),
                const SizedBox(height: 16),
                Text(
                  ExecutiveDashboardStrings.accessDeniedTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  ExecutiveDashboardStrings.accessDeniedBody,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: DSBAColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(ExecutiveDashboardStrings.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: ExecutiveDashboardStrings.exportPdfTooltip,
            onPressed: () => _showExportSheet(context),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('requests').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _Extra.loadError,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: DSBAColors.textMuted),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = _parseRequests(snapshot.data!);
          return _buildContent(context, all);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, List<PRRequest> all) {
    int countPillar(Pillar p) => all.where((r) => r.pillar == p).length;
    int countStatus(RequestStatus s) => all.where((r) => r.status == s).length;

    final total = all.length;
    final completed = countStatus(RequestStatus.completed);
    final active = countStatus(RequestStatus.pending) +
        countStatus(RequestStatus.inProgress) +
        countStatus(RequestStatus.awaitingInfo);

    // متوسط وقت الإنجاز من الطلبات المكتملة فعلاً
    final done = all
        .where((r) => r.status == RequestStatus.completed && r.completedAt != null)
        .toList();
    String avgText = _Extra.noCompleted;
    if (done.isNotEmpty) {
      final totalMs = done
          .map((r) => r.completedAt!.difference(r.createdAt).inMilliseconds)
          .reduce((a, b) => a + b);
      avgText = _Extra.durationText(Duration(milliseconds: totalMs ~/ done.length));
    }

    final pillarCounts = {for (final p in Pillar.values) p: countPillar(p)};
    final maxPillar = pillarCounts.values.fold<int>(0, (a, b) => a > b ? a : b);
    final statusCounts = {for (final s in RequestStatus.values) s: countStatus(s)};
    final maxStatus = statusCounts.values.fold<int>(0, (a, b) => a > b ? a : b);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collectionGroup('actions').snapshots(),
      builder: (context, actionsSnap) {
        final actionsCount =
            actionsSnap.hasData ? '${actionsSnap.data!.docs.length}' : '…';
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 110,
              ),
              children: [
                KpiCard(
                    label: ExecutiveDashboardStrings.totalRequests,
                    value: '$total',
                    icon: Icons.list_alt_outlined),
                KpiCard(
                    label: ExecutiveDashboardStrings.completedRequests,
                    value: '$completed',
                    icon: Icons.check_circle_outline,
                    accent: DSBAColors.success),
                KpiCard(
                    label: _Extra.activeRequests,
                    value: '$active',
                    icon: Icons.pending_actions_outlined),
                KpiCard(
                    label: _Extra.actionsLogged,
                    value: actionsCount,
                    icon: Icons.history_outlined,
                    accent: DSBAColors.accentGold),
                KpiCard(
                    label: ExecutiveDashboardStrings.printingJobs,
                    value: '${countPillar(Pillar.printingOperations)}',
                    icon: Icons.print_outlined,
                    accent: DSBAColors.accentGold),
                KpiCard(
                    label: ExecutiveDashboardStrings.tripsOrganized,
                    value: '${countPillar(Pillar.logisticsFieldTrips)}',
                    icon: Icons.directions_bus_filled_outlined),
                KpiCard(
                    label: ExecutiveDashboardStrings.eventsManaged,
                    value: '${countPillar(Pillar.eventManagement)}',
                    icon: Icons.celebration_outlined),
                KpiCard(
                    label: ExecutiveDashboardStrings.mediaRequests,
                    value: '${countPillar(Pillar.digitalMediaIdentity)}',
                    icon: Icons.camera_alt_outlined),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ExecutiveDashboardStrings.avgResolutionTime,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 6),
                    Text(avgText,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: DSBAColors.primaryCrimson)),
                    const SizedBox(height: 4),
                    Text(ExecutiveDashboardStrings.acrossPillars,
                        style: const TextStyle(fontSize: 11, color: DSBAColors.textMuted)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_Extra.byPillar,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 8),
                    ...Pillar.values.map((p) => _BarRow(
                          label: p.title,
                          value: pillarCounts[p] ?? 0,
                          max: maxPillar,
                          color: DSBAColors.primaryCrimson,
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_Extra.byStatus,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    const SizedBox(height: 8),
                    ...RequestStatus.values.map((s) => _BarRow(
                          label: s.label,
                          value: statusCounts[s] ?? 0,
                          max: maxStatus,
                          color: DSBAColors.accentGold,
                        )),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showExportSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ExecutiveDashboardStrings.exportPdfSheetTitle,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.today_outlined),
                title: Text(ExecutiveDashboardStrings.dailyReport),
                onTap: () => _generateAndShow(context, ReportPeriod.daily),
              ),
              ListTile(
                leading: const Icon(Icons.calendar_view_week),
                title: Text(ExecutiveDashboardStrings.weeklyReport),
                onTap: () => _generateAndShow(context, ReportPeriod.weekly),
              ),
              ListTile(
                leading: const Icon(Icons.calendar_view_month),
                title: Text(ExecutiveDashboardStrings.monthlyReport),
                onTap: () => _generateAndShow(context, ReportPeriod.monthly),
              ),
              ListTile(
                leading: const Icon(Icons.date_range_outlined),
                title: Text(ExecutiveDashboardStrings.halfYearlyReport),
                onTap: () => _generateAndShow(context, ReportPeriod.halfYearly),
              ),
              ListTile(
                leading: const Icon(Icons.event_note),
                title: Text(ExecutiveDashboardStrings.yearlyReport),
                onTap: () => _generateAndShow(context, ReportPeriod.yearly),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _generateAndShow(BuildContext context, ReportPeriod period) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    try {
      final snap = await FirebaseFirestore.instance.collection('requests').get();
      final allRequests = _parseRequests(snap);
      final bytes = await ReportGenerator.buildReport(allRequests: allRequests, period: period);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(_Extra.exportError)));
    }
  }
}

class _BarRow extends StatelessWidget {
  final String label;
  final int value;
  final int max;
  final Color color;
  const _BarRow({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
              Text('$value', style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : value / max,
              minHeight: 8,
              backgroundColor: const Color(0xFFE0E0E0),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
