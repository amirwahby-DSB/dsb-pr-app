import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../theme/app_theme.dart';
import 'trip_common.dart';

/// تفاصيل طلب عرض سعر لرحلة (للعلاقات العامة): الحالة، العروض، المقارنة، الملاحظات الداخلية.
class TripRequestDetailScreen extends StatefulWidget {
  final String requestId;
  const TripRequestDetailScreen({super.key, required this.requestId});

  @override
  State<TripRequestDetailScreen> createState() => _TripRequestDetailScreenState();
}

class _TripRequestDetailScreenState extends State<TripRequestDetailScreen> {
  final _notes = TextEditingController();

  DocumentReference<Map<String, dynamic>> get _doc =>
      FirebaseFirestore.instance.collection('tripRequests').doc(widget.requestId);
  CollectionReference<Map<String, dynamic>> get _quotes => _doc.collection('quotes');

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadNotes() async {
    try {
      final s = await _quotes.doc('_internal').get();
      _notes.text = (s.data()?['note'] as String?) ?? '';
    } catch (_) {}
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _err(Object e) => e is FirebaseException ? e.code : 'error';

  String _money(num v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Future<void> _setStatus(String s) async {
    try {
      await _doc.update({'status': s});
    } catch (e) {
      _snack('${tr('تعذر الحفظ', 'Could not save', 'Speichern fehlgeschlagen')} (${_err(e)})');
    }
  }

  Future<void> _saveNotes() async {
    try {
      await _quotes.doc('_internal').set({
        'kind': 'internal',
        'note': _notes.text.trim(),
        'sharedWithTeacher': false,
        'createdAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
      _snack(tr('تم حفظ الملاحظات', 'Notes saved', 'Notizen gespeichert'));
    } catch (e) {
      _snack('${tr('تعذر الحفظ', 'Could not save', 'Speichern fehlgeschlagen')} (${_err(e)})');
    }
  }

  Future<void> _toggleShare(String id, bool v) async {
    try {
      await _quotes.doc(id).update({'sharedWithTeacher': v});
    } catch (e) {
      _snack('${tr('تعذر الحفظ', 'Could not save', 'Speichern fehlgeschlagen')} (${_err(e)})');
    }
  }

  Future<void> _deleteQuote(String id, String company) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف العرض؟', 'Delete quotation?', 'Angebot löschen?')),
        content: Text(company),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('إلغاء', 'Cancel', 'Abbrechen')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('حذف', 'Delete', 'Löschen')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _quotes.doc(id).delete();
    } catch (e) {
      _snack('${tr('تعذر الحذف', 'Could not delete', 'Löschen fehlgeschlagen')} (${_err(e)})');
    }
  }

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

  List<String> _strings(dynamic v) =>
      v is List ? v.whereType<String>().toList() : <String>[];

  Widget _detailsCard(Map<String, dynamic> r) {
    final services = _strings(r['services']);
    final names = _strings(r['companyNames']);
    final status = (r['status'] as String?) ?? 'new';
    final companies = r['prChooses'] == true
        ? tr('اختيار مكتب العلاقات العامة', 'PR office to choose', 'Auswahl durch das PR-Büro')
        : names.join('، ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (r['destination'] as String?) ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                  ),
                ),
                TripStatusChip(status: status),
              ],
            ),
            const SizedBox(height: 8),
            _kv(tr('المدرس', 'Teacher', 'Lehrkraft'), (r['teacherName'] as String?) ?? ''),
            _kv(tr('الصف', 'Class', 'Klasse'), (r['grade'] as String?) ?? ''),
            _kv(tr('عدد الطلاب', 'Students', 'Schüler'), '${(r['students'] as num?)?.toInt() ?? 0}'),
            _kv(tr('التاريخ المفضل', 'Preferred date', 'Wunschtermin'),
                tripFmt(tripDate(r['preferredDate']))),
            _kv(tr('تاريخ بديل', 'Alternative date', 'Ersatztermin'),
                r['alternativeDate'] == null ? '' : tripFmt(tripDate(r['alternativeDate']))),
            _kv(tr('المدة', 'Duration', 'Dauer'), (r['duration'] as String?) ?? ''),
            _kv(tr('نوع الرحلة', 'Trip type', 'Art'), tripTypeLabel((r['tripType'] as String?) ?? '')),
            _kv(tr('الميزانية للطالب', 'Budget per student', 'Budget pro Schüler'),
                (r['budgetPerStudent'] as String?) ?? ''),
            _kv(tr('ملاحظات', 'Notes', 'Hinweise'), (r['notes'] as String?) ?? ''),
            _kv(tr('الشركات', 'Companies', 'Unternehmen'), companies),
            if (services.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: services
                    .map((s) => Chip(
                          label: Text(tripServiceLabel(s), style: const TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusPicker(String status) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DropdownButtonFormField<String>(
        key: ValueKey(status),
        initialValue: tripStatuses.contains(status) ? status : 'new',
        decoration: InputDecoration(
          labelText: tr('حالة الطلب', 'Request status', 'Status der Anfrage'),
        ),
        items: tripStatuses
            .map((s) => DropdownMenuItem(value: s, child: Text(tripStatusLabel(s))))
            .toList(),
        onChanged: (v) {
          if (v != null && v != status) _setStatus(v);
        },
      ),
    );
  }

  Widget _quoteCard(QueryDocumentSnapshot<Map<String, dynamic>> d, int students) {
    final q = d.data();
    final company = (q['companyName'] as String?) ?? '-';
    final price = (q['pricePerStudent'] as num?)?.toDouble() ?? 0;
    final link = (q['documentLink'] as String?) ?? '';
    final shared = q['sharedWithTeacher'] == true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(company,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  tooltip: tr('حذف', 'Delete', 'Löschen'),
                  onPressed: () => _deleteQuote(d.id, company),
                ),
              ],
            ),
            Text(
              '${_money(price)} EGP ${tr('للطالب', 'per student', 'pro Schüler')}'
              '  •  ${tr('الإجمالي', 'Total', 'Gesamt')}: ${_money(price * students)} EGP',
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
                      _snack(tr('تم النسخ', 'Copied', 'Kopiert'));
                    },
                  ),
                ],
              ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeThumbColor: DSBAColors.primaryCrimson,
              title: Text(tr('مشاركة هذا العرض مع المدرس', 'Share this quotation with the teacher',
                  'Dieses Angebot mit der Lehrkraft teilen')),
              value: shared,
              onChanged: (v) => _toggleShare(d.id, v),
            ),
          ],
        ),
      ),
    );
  }

  Widget _comparison(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, int students) {
    final prices =
        docs.map((d) => (d.data()['pricePerStudent'] as num?)?.toDouble() ?? 0.0).toList();
    final minPrice = prices.reduce((a, b) => a < b ? a : b);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('مقارنة العروض', 'Compare quotations', 'Angebote vergleichen'),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  DataColumn(label: Text(tr('الشركة', 'Company', 'Unternehmen'))),
                  DataColumn(label: Text(tr('للطالب', 'Per student', 'Pro Schüler')), numeric: true),
                  DataColumn(label: Text(tr('الإجمالي', 'Total', 'Gesamt')), numeric: true),
                  DataColumn(label: Text(tr('مشارك', 'Shared', 'Geteilt'))),
                ],
                rows: List.generate(docs.length, (i) {
                  final data = docs[i].data();
                  final p = prices[i];
                  final best = p == minPrice;
                  final style = TextStyle(
                    fontWeight: best ? FontWeight.w800 : FontWeight.w500,
                    color: best ? DSBAColors.success : null,
                  );
                  return DataRow(cells: [
                    DataCell(Text((data['companyName'] as String?) ?? '-')),
                    DataCell(Text(_money(p), style: style)),
                    DataCell(Text(_money(p * students), style: style)),
                    DataCell(Icon(
                      data['sharedWithTeacher'] == true
                          ? Icons.check_circle
                          : Icons.remove_circle_outline,
                      size: 18,
                      color: data['sharedWithTeacher'] == true
                          ? DSBAColors.success
                          : DSBAColors.textMuted,
                    )),
                  ]);
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quotesSection(Map<String, dynamic> r) {
    final students = (r['students'] as num?)?.toInt() ?? 0;
    final names = _strings(r['companyNames']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(tr('عروض الأسعار', 'Quotations', 'Angebote'),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            TextButton.icon(
              onPressed: () => showQuoteSheet(
                context,
                requestId: widget.requestId,
                requestedCompanies: names,
              ),
              icon: const Icon(Icons.add),
              label: Text(tr('تسجيل عرض', 'Add quotation', 'Angebot erfassen')),
            ),
          ],
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _quotes.orderBy('createdAt').snapshots(),
          builder: (context, snap) {
            if (snap.hasError) {
              return Text(tr('تعذر تحميل العروض', 'Could not load quotations',
                  'Angebote konnten nicht geladen werden'));
            }
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final docs = snap.data!.docs.where((d) => d.data()['kind'] == 'quote').toList();
            if (docs.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  tr('لا توجد عروض مسجلة بعد', 'No quotations recorded yet',
                      'Noch keine Angebote erfasst'),
                  style: const TextStyle(color: DSBAColors.textMuted),
                ),
              );
            }
            return Column(
              children: [
                ...docs.map((d) => _quoteCard(d, students)),
                if (docs.length >= 2) _comparison(docs, students),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _notesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('ملاحظات داخلية (لا يراها المدرس)', 'Internal notes (not visible to the teacher)',
                  'Interne Notizen (für die Lehrkraft nicht sichtbar)'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
            const SizedBox(height: 8),
            TextField(controller: _notes, maxLines: 4),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: _saveNotes,
                child: Text(tr('حفظ الملاحظات', 'Save notes', 'Notizen speichern')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _doc.snapshots(),
      builder: (context, snap) {
        final r = snap.data?.data();
        Widget body;
        if (snap.hasError) {
          body = Center(
            child: Text(tr('تعذر تحميل الطلب', 'Could not load the request',
                'Anfrage konnte nicht geladen werden')),
          );
        } else if (r == null) {
          body = snap.connectionState == ConnectionState.waiting
              ? const Center(child: CircularProgressIndicator())
              : Center(child: Text(tr('الطلب غير موجود', 'Request not found', 'Anfrage nicht gefunden')));
        } else {
          final status = (r['status'] as String?) ?? 'new';
          body = ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _detailsCard(r),
              _statusPicker(status),
              const SizedBox(height: 20),
              _quotesSection(r),
              const SizedBox(height: 16),
              _notesCard(),
              const SizedBox(height: 24),
            ],
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text(widget.requestId)),
          body: body,
        );
      },
    );
  }
}
