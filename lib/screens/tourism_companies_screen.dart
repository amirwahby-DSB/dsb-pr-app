import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';

typedef _Doc = QueryDocumentSnapshot<Map<String, dynamic>>;

AppLanguage get _lang => LocaleService.instance.language;

String _s(String ar, String en, String de) => switch (_lang) {
      AppLanguage.ar => ar,
      AppLanguage.en => en,
      AppLanguage.de => de,
    };

DateTime? _date(dynamic v) => v is String ? DateTime.tryParse(v) : null;

String _fmt(DateTime? d) => d == null
    ? '-'
    : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

bool _licenseValid(Map<String, dynamic> d) {
  final e = _date(d['licenseExpiry']);
  return e != null && e.isAfter(DateTime.now());
}

String _expiryText(DateTime? d) {
  if (d == null) return '-';
  final now = DateTime.now();
  if (d.isBefore(now)) {
    return '${_fmt(d)} (${_s('منتهية', 'expired', 'abgelaufen')})';
  }
  final days = d.difference(now).inDays;
  if (days <= 30) {
    return '${_fmt(d)} ($days ${_s('يوم متبقي', 'days left', 'Tage übrig')})';
  }
  return _fmt(d);
}

Color _expiryColor(DateTime? d) {
  if (d == null) return DSBAColors.textMuted;
  final now = DateTime.now();
  if (d.isBefore(now)) return Colors.red.shade700;
  if (d.difference(now).inDays <= 30) return Colors.orange.shade800;
  return DSBAColors.textMuted;
}

({String label, Color color}) _indicator(Map<String, dynamic> d) {
  final status = (d['status'] as String?) ?? 'pending';
  if (status == 'approved') {
    if (_licenseValid(d)) {
      return (
        label: _s('معتمدة – رخصة سارية', 'Approved – Valid License',
            'Zugelassen – Gültige Lizenz'),
        color: DSBAColors.success,
      );
    }
    return (
      label: _s('تحتاج تحديث الرخصة', 'License Update Required',
          'Lizenzaktualisierung erforderlich'),
      color: Colors.orange.shade800,
    );
  }
  if (status == 'pending') {
    return (
      label: _s('قيد المراجعة', 'Under Review', 'In Prüfung'),
      color: Colors.blueGrey,
    );
  }
  return (
    label: _s('غير معتمدة حالياً', 'Not Currently Approved', 'Derzeit nicht zugelassen'),
    color: Colors.red.shade700,
  );
}

class _StatusChip extends StatelessWidget {
  final Map<String, dynamic> data;
  const _StatusChip({required this.data});

  @override
  Widget build(BuildContext context) {
    final i = _indicator(data);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: i.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        i.label,
        style: TextStyle(color: i.color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// دليل شركات السياحة: المدرس يشوف المعتمدة فقط، والعلاقات العامة تراجع وتدير.
class TourismCompaniesScreen extends StatelessWidget {
  const TourismCompaniesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final me = MockDataService.instance.currentUser;
    if (me.role.canManageRequests) return const _AdminView();
    return Scaffold(
      appBar: AppBar(
        title: Text(_s('شركات السياحة المعتمدة', 'Tourism Companies',
            'Zugelassene Reiseunternehmen')),
      ),
      body: const _DirectoryView(),
    );
  }
}

// ---------------------------------------------------------------------------
// عرض المدرس
// ---------------------------------------------------------------------------

class _DirectoryView extends StatelessWidget {
  const _DirectoryView();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('companies')
          .where('status', isEqualTo: 'approved')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              _s('تعذر تحميل الشركات', 'Could not load companies',
                  'Unternehmen konnten nicht geladen werden'),
              style: const TextStyle(color: DSBAColors.textMuted),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final list = snapshot.data!.docs
            .map((d) => d.data())
            .where(_licenseValid)
            .toList()
          ..sort((a, b) => ((a['companyName'] as String?) ?? '')
              .compareTo((b['companyName'] as String?) ?? ''));
        if (list.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _s('لا توجد شركات معتمدة حالياً', 'No approved companies yet',
                    'Noch keine zugelassenen Unternehmen'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) => _TeacherCompanyCard(data: list[i]),
        );
      },
    );
  }
}

class _TeacherCompanyCard extends StatelessWidget {
  final Map<String, dynamic> data;
  const _TeacherCompanyCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final name = (data['companyName'] as String?) ?? '-';
    final past = ((data['pastTrips'] as String?) ?? '').trim();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerStart, child: _StatusChip(data: data)),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.verified_outlined, size: 14, color: DSBAColors.textMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${_s('آخر مراجعة', 'Last verification', 'Letzte Prüfung')}: ${_fmt(_date(data['lastVerificationDate']))}',
                    style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
                  ),
                ),
              ],
            ),
            if (past.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                _s('الرحلات السابقة مع المدرسة', 'Previous trips with the school',
                    'Frühere Ausflüge mit der Schule'),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(past, style: const TextStyle(fontSize: 13)),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// عرض العلاقات العامة
// ---------------------------------------------------------------------------

class _AdminView extends StatelessWidget {
  const _AdminView();

  @override
  Widget build(BuildContext context) {
    final title = _s('شركات السياحة', 'Tourism Companies', 'Reiseunternehmen');
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('companies').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: Center(
              child: Text(
                _s('تعذر تحميل الشركات', 'Could not load companies',
                    'Unternehmen konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(title: Text(title)),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snapshot.data!.docs.toList()
          ..sort((a, b) => ((b.data()['createdAt'] as String?) ?? '')
              .compareTo((a.data()['createdAt'] as String?) ?? ''));
        List<_Doc> byStatus(bool Function(String) test) => docs
            .where((d) => test((d.data()['status'] as String?) ?? 'pending'))
            .toList();
        final pending = byStatus((s) => s == 'pending');
        final approved = byStatus((s) => s == 'approved');
        final other = byStatus((s) => s != 'pending' && s != 'approved');
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(title),
              bottom: TabBar(
                tabs: [
                  Tab(text: '${_s('جديدة', 'New', 'Neu')} (${pending.length})'),
                  Tab(text: '${_s('معتمدة', 'Approved', 'Zugelassen')} (${approved.length})'),
                  Tab(text: '${_s('أخرى', 'Other', 'Andere')} (${other.length})'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _AdminList(docs: pending),
                _AdminList(docs: approved),
                _AdminList(docs: other),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AdminList extends StatelessWidget {
  final List<_Doc> docs;
  const _AdminList({required this.docs});

  @override
  Widget build(BuildContext context) {
    if (docs.isEmpty) {
      return Center(
        child: Text(
          _s('لا توجد شركات هنا', 'No companies here', 'Keine Unternehmen hier'),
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
        final data = d.data();
        final expiry = _date(data['licenseExpiry']);
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => _AdminDetailSheet(companyId: d.id, data: data),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (data['companyName'] as String?) ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _StatusChip(data: data),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_s('تاريخ التسجيل', 'Registered', 'Registriert')}: ${_fmt(_date(data['createdAt']))}',
                    style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_s('انتهاء الرخصة', 'License expiry', 'Lizenz läuft ab')}: ${_expiryText(expiry)}',
                    style: TextStyle(fontSize: 12, color: _expiryColor(expiry)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AdminDetailSheet extends StatefulWidget {
  final String companyId;
  final Map<String, dynamic> data;
  const _AdminDetailSheet({required this.companyId, required this.data});

  @override
  State<_AdminDetailSheet> createState() => _AdminDetailSheetState();
}

class _AdminDetailSheetState extends State<_AdminDetailSheet> {
  final _notes = TextEditingController();
  Map<String, dynamic>? _private;
  bool _loading = true;
  bool _busy = false;

  DocumentReference<Map<String, dynamic>> get _company =>
      FirebaseFirestore.instance.collection('companies').doc(widget.companyId);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final snap = await _company.collection('private').doc('details').get();
      _private = snap.data() ?? {};
      _notes.text = (_private?['internalNotes'] as String?) ?? '';
    } catch (_) {
      _private = null;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String get _saveError => _s('تعذر الحفظ، حاول مرة أخرى',
      'Could not save, please try again', 'Speichern fehlgeschlagen, bitte erneut versuchen');

  Future<void> _saveNotes() async {
    setState(() => _busy = true);
    try {
      await _company
          .collection('private')
          .doc('details')
          .set({'internalNotes': _notes.text.trim()}, SetOptions(merge: true));
      _snack(_s('تم حفظ الملاحظات', 'Notes saved', 'Notizen gespeichert'));
    } catch (_) {
      _snack(_saveError);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _setStatus(String status) async {
    if (status == 'approved' && !_licenseValid(widget.data)) {
      _snack(_s('الرخصة منتهية، لا يمكن الاعتماد',
          'The license has expired, cannot approve',
          'Die Lizenz ist abgelaufen, Genehmigung nicht möglich'));
      return;
    }
    setState(() => _busy = true);
    try {
      final me = MockDataService.instance.currentUser;
      final now = DateTime.now().toIso8601String();
      final update = <String, dynamic>{
        'status': status,
        'reviewedAt': now,
        'reviewedBy': me.userId,
      };
      if (status == 'approved') {
        update['licenseVerified'] = true;
        update['lastVerificationDate'] = now;
      }
      await _company.update(update);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      _snack(_saveError);
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _kv(String label, String? value) {
    final v = (value == null || value.trim().isEmpty) ? '-' : value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label,
                style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted)),
          ),
          Expanded(
            child: SelectableText(v,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _actions(String status) {
    final approve = FilledButton(
      onPressed: _busy ? null : () => _setStatus('approved'),
      child: Text(status == 'pending'
          ? _s('اعتماد', 'Approve', 'Genehmigen')
          : _s('إعادة الاعتماد', 'Re-approve', 'Erneut genehmigen')),
    );
    final reject = OutlinedButton(
      onPressed: _busy ? null : () => _setStatus('rejected'),
      child: Text(_s('رفض', 'Reject', 'Ablehnen')),
    );
    final suspend = OutlinedButton(
      onPressed: _busy ? null : () => _setStatus('suspended'),
      child: Text(_s('إيقاف', 'Suspend', 'Sperren')),
    );
    if (status == 'pending') {
      return Wrap(spacing: 8, runSpacing: 8, children: [approve, reject]);
    }
    if (status == 'approved') {
      return Wrap(spacing: 8, runSpacing: 8, children: [suspend]);
    }
    return Wrap(spacing: 8, runSpacing: 8, children: [approve]);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final status = (data['status'] as String?) ?? 'pending';
    final p = _private;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (data['companyName'] as String?) ?? '-',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 8),
            _StatusChip(data: data),
            const SizedBox(height: 16),
            _kv(_s('انتهاء الرخصة', 'License expiry', 'Lizenz läuft ab'),
                _expiryText(_date(data['licenseExpiry']))),
            _kv(_s('انتهاء التأمين', 'Insurance expiry', 'Versicherung läuft ab'),
                _expiryText(_date(data['insuranceExpiry']))),
            _kv(_s('آخر مراجعة', 'Last verification', 'Letzte Prüfung'),
                _fmt(_date(data['lastVerificationDate']))),
            _kv(_s('الرحلات السابقة', 'Past trips', 'Frühere Ausflüge'),
                data['pastTrips'] as String?),
            const Divider(height: 28),
            Text(
              _s('بيانات خاصة (للعلاقات العامة فقط)', 'Private details (PR office only)',
                  'Private Angaben (nur PR-Büro)'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (p == null)
              Text(
                _s('تعذر تحميل البيانات الخاصة', 'Could not load private details',
                    'Private Angaben konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              )
            else ...[
              _kv(_s('المسؤول', 'Contact person', 'Ansprechpartner'), p['contactPerson'] as String?),
              _kv(_s('التليفون', 'Phone', 'Telefon'), p['phone'] as String?),
              _kv(_s('البريد', 'Email', 'E-Mail'), p['email'] as String?),
              _kv(_s('رقم الرخصة', 'License no.', 'Lizenznr.'), p['licenseNumber'] as String?),
              _kv(_s('الرقم الضريبي', 'Tax number', 'Steuernummer'), p['taxNumber'] as String?),
              _kv(_s('وثيقة التأمين', 'Insurance policy', 'Versicherungspolice'),
                  p['insurancePolicy'] as String?),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _s('ملاحظات داخلية', 'Internal notes', 'Interne Notizen'),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _busy ? null : _saveNotes,
                  child: Text(_s('حفظ الملاحظات', 'Save notes', 'Notizen speichern')),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _actions(status),
          ],
        ),
      ),
    );
  }
}
