import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/app_theme.dart';
import 'trip_common.dart';
import 'trip_request_detail_screen.dart';

typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

/// قايمة طلبات عروض أسعار الرحلات (للعلاقات العامة): جديدة / قيد المعالجة / مغلقة.
class TripRequestsAdminScreen extends StatelessWidget {
  const TripRequestsAdminScreen({super.key});

  static const _closed = ['approved', 'rejected', 'completed', 'cancelled'];

  @override
  Widget build(BuildContext context) {
    final title = tr('طلبات عروض الأسعار', 'Quotation requests', 'Angebotsanfragen');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('tripRequests').snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: Center(
              child: Text(
                tr('تعذر تحميل الطلبات', 'Could not load requests',
                    'Anfragen konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            ),
          );
        }
        if (!snap.hasData) {
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snap.data!.docs.toList()
          ..sort((a, b) => ((b.data()['createdAt'] as String?) ?? '')
              .compareTo((a.data()['createdAt'] as String?) ?? ''));
        String statusOf(_Doc d) => (d.data()['status'] as String?) ?? 'new';
        final fresh = docs.where((d) => statusOf(d) == 'new').toList();
        final closed = docs.where((d) => _closed.contains(statusOf(d))).toList();
        final progress =
            docs.where((d) => statusOf(d) != 'new' && !_closed.contains(statusOf(d))).toList();

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(title),
              bottom: TabBar(
                tabs: [
                  Tab(text: '${tr('جديدة', 'New', 'Neu')} (${fresh.length})'),
                  Tab(text: '${tr('قيد المعالجة', 'In progress', 'In Bearbeitung')} (${progress.length})'),
                  Tab(text: '${tr('مغلقة', 'Closed', 'Abgeschlossen')} (${closed.length})'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _TripList(docs: fresh),
                _TripList(docs: progress),
                _TripList(docs: closed),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TripList extends StatelessWidget {
  final List<_Doc> docs;
  const _TripList({required this.docs});

  @override
  Widget build(BuildContext context) {
    if (docs.isEmpty) {
      return Center(
        child: Text(
          tr('لا توجد طلبات هنا', 'No requests here', 'Keine Anfragen hier'),
          style: const TextStyle(color: DSBAColors.textMuted),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: docs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final d = docs[i];
        final r = d.data();
        final status = (r['status'] as String?) ?? 'new';
        final names = r['companyNames'] is List
            ? (r['companyNames'] as List).whereType<String>().toList()
            : <String>[];
        final companies = r['prChooses'] == true
            ? tr('اختيار مكتب العلاقات العامة', 'PR office to choose', 'Auswahl durch das PR-Büro')
            : names.join('، ');
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => TripRequestDetailScreen(requestId: d.id)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(d.id,
                          style: const TextStyle(fontSize: 11, color: DSBAColors.textMuted)),
                      TripStatusChip(status: status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    (r['destination'] as String?) ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${(r['teacherName'] as String?) ?? '-'}  •  ${(r['grade'] as String?) ?? '-'}  •  '
                    '${(r['students'] as num?)?.toInt() ?? 0} ${tr('طالب', 'students', 'Schüler')}',
                    style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.event_outlined, size: 14, color: DSBAColors.textMuted),
                      const SizedBox(width: 4),
                      Text(
                        tripFmt(tripDate(r['preferredDate'])),
                        style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
                      ),
                    ],
                  ),
                  if (companies.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      companies,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
