import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'chat_screen.dart';
import 'trip_common.dart';

/// طلبات الرحلات الخاصة بالمدرس: حالة كل طلب والعروض التي شاركها معه مكتب العلاقات العامة.
class MyTripRequestsScreen extends StatelessWidget {
  const MyTripRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final me = MockDataService.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: Text(tr('طلباتي للرحلات', 'My trip requests', 'Meine Ausflugsanfragen'))),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('tripRequests')
            .where('ownerCode', isEqualTo: me.userId)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text(
                tr('تعذر تحميل الطلبات', 'Could not load requests',
                    'Anfragen konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs.toList()
            ..sort((a, b) => ((b.data()['createdAt'] as String?) ?? '')
                .compareTo((a.data()['createdAt'] as String?) ?? ''));
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr('لم ترسل أي طلب عرض سعر بعد', 'You have not sent any quotation request yet',
                      'Sie haben noch keine Angebotsanfrage gesendet'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: DSBAColors.textMuted),
                ),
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
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => TeacherTripDetailScreen(requestId: d.id)),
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
                            TripStatusChip(status: (r['status'] as String?) ?? 'new'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text((r['destination'] as String?) ?? '-',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(
                          '${(r['grade'] as String?) ?? '-'}  •  '
                          '${(r['students'] as num?)?.toInt() ?? 0} ${tr('طالب', 'students', 'Schüler')}  •  '
                          '${tripFmt(tripDate(r['preferredDate']))}',
                          style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// تفاصيل الطلب للمدرس: حالته والعروض المشاركة معه فقط.
class TeacherTripDetailScreen extends StatelessWidget {
  final String requestId;
  const TeacherTripDetailScreen({super.key, required this.requestId});

  Widget _kv(String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted)),
          ),
          Expanded(
            child: SelectableText(value,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _quoteCard(BuildContext context, Map<String, dynamic> q, int students) {
    final price = (q['pricePerStudent'] as num?)?.toDouble() ?? 0;
    final link = (q['documentLink'] as String?) ?? '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text((q['companyName'] as String?) ?? '-',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 4),
            Text(
              '${tripMoney(price)} EGP ${tr('للطالب', 'per student', 'pro Schüler')}'
              '  •  ${tr('الإجمالي', 'Total', 'Gesamt')}: ${tripMoney(price * students)} EGP',
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 13, color: DSBAColors.primaryCrimson),
            ),
            const SizedBox(height: 6),
            _kv(tr('النقل', 'Transport', 'Transport'), (q['transport'] as String?) ?? ''),
            _kv(tr('الإقامة والوجبات', 'Hotel & meals', 'Hotel & Verpflegung'),
                (q['hotelMeals'] as String?) ?? ''),
            _kv(tr('يشمل', 'Includes', 'Inklusive'), (q['inclusions'] as String?) ?? ''),
            _kv(tr('لا يشمل', 'Excludes', 'Exklusive'), (q['exclusions'] as String?) ?? ''),
            _kv(tr('شروط الدفع', 'Payment terms', 'Zahlung'), (q['paymentTerms'] as String?) ?? ''),
            if (link.isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.link, size: 16, color: DSBAColors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: SelectableText(link,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 12)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: link));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr('تم النسخ', 'Copied', 'Kopiert'))),
                      );
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = FirebaseFirestore.instance.collection('tripRequests').doc(requestId);
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: doc.snapshots(),
      builder: (context, snap) {
        final r = snap.data?.data();
        Widget body;
        if (snap.hasError) {
          body = Center(
            child: Text(tr('تعذر تحميل الطلب', 'Could not load the request',
                'Anfrage konnte nicht geladen werden')),
          );
        } else if (r == null) {
          body = const Center(child: CircularProgressIndicator());
        } else {
          final students = (r['students'] as num?)?.toInt() ?? 0;
          body = ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text((r['destination'] as String?) ?? '-',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                          ),
                          TripStatusChip(status: (r['status'] as String?) ?? 'new'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _kv(tr('الصف', 'Class', 'Klasse'), (r['grade'] as String?) ?? ''),
                      _kv(tr('عدد الطلاب', 'Students', 'Schüler'), '$students'),
                      _kv(tr('التاريخ المفضل', 'Preferred date', 'Wunschtermin'),
                          tripFmt(tripDate(r['preferredDate']))),
                      _kv(tr('المدة', 'Duration', 'Dauer'), (r['duration'] as String?) ?? ''),
                      _kv(tr('نوع الرحلة', 'Trip type', 'Art'),
                          tripTypeLabel((r['tripType'] as String?) ?? '')),
                      _kv(tr('ملاحظات', 'Notes', 'Hinweise'), (r['notes'] as String?) ?? ''),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(tr('العروض المشاركة معك', 'Quotations shared with you', 'Mit Ihnen geteilte Angebote'),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 6),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: doc
                    .collection('quotes')
                    .where('sharedWithTeacher', isEqualTo: true)
                    .snapshots(),
                builder: (context, qs) {
                  if (qs.hasError) {
                    return Text(tr('تعذر تحميل العروض', 'Could not load quotations',
                        'Angebote konnten nicht geladen werden'));
                  }
                  if (!qs.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final quotes =
                      qs.data!.docs.map((d) => d.data()).where((q) => q['kind'] == 'quote').toList();
                  if (quotes.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        tr('لم يتم مشاركة عروض بعد. سيبلغك مكتب العلاقات العامة عند وصولها.',
                            'No quotations shared yet. The PR office will let you know when they arrive.',
                            'Noch keine Angebote geteilt. Das PR-Büro informiert Sie, sobald sie vorliegen.'),
                        style: const TextStyle(color: DSBAColors.textMuted),
                      ),
                    );
                  }
                  return Column(children: quotes.map((q) => _quoteCard(context, q, students)).toList());
                },
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ChatScreen(threadId: 'general_pr_office')),
                ),
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(tr('محادثة مكتب العلاقات العامة', 'Chat with the PR office',
                    'Chat mit dem PR-Büro')),
              ),
              const SizedBox(height: 24),
            ],
          );
        }
        return Scaffold(appBar: AppBar(title: Text(requestId)), body: body);
      },
    );
  }
}
