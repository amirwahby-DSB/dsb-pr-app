import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';

String _s(String ar, String en, String de) =>
    switch (LocaleService.instance.language) {
      AppLanguage.ar => ar,
      AppLanguage.en => en,
      AppLanguage.de => de,
    };

const _tripTypes = ['educational', 'cultural', 'recreational', 'historical', 'other'];
const _serviceIds = ['transportation', 'meals', 'hotel', 'guide', 'tickets', 'other'];

String _typeLabel(String id) => switch (id) {
      'educational' => _s('تعليمية', 'Educational', 'Bildungsreise'),
      'cultural' => _s('ثقافية', 'Cultural', 'Kulturell'),
      'recreational' => _s('ترفيهية', 'Recreational', 'Freizeit'),
      'historical' => _s('تاريخية', 'Historical', 'Historisch'),
      _ => _s('أخرى', 'Other', 'Sonstiges'),
    };

String _serviceLabel(String id) => switch (id) {
      'transportation' => _s('النقل والمواصلات', 'Transportation', 'Transport'),
      'meals' => _s('الوجبات', 'Meals', 'Verpflegung'),
      'hotel' => _s('الإقامة الفندقية', 'Hotel accommodation', 'Hotelunterkunft'),
      'guide' => _s('مرشد سياحي', 'Tour guide', 'Reiseleiter'),
      'tickets' => _s('تذاكر الدخول', 'Entrance tickets', 'Eintrittskarten'),
      _ => _s('متطلبات أخرى', 'Other requirements', 'Sonstige Anforderungen'),
    };

/// نموذج طلب عرض سعر لرحلة مدرسية — يُرسل لمكتب العلاقات العامة فقط.
/// المدرس لا يتواصل مع الشركات مباشرة.
class TripRequestFormScreen extends StatefulWidget {
  const TripRequestFormScreen({super.key});

  @override
  State<TripRequestFormScreen> createState() => _TripRequestFormScreenState();
}

class _TripRequestFormScreenState extends State<TripRequestFormScreen> {
  final _teacher = TextEditingController();
  final _grade = TextEditingController();
  final _students = TextEditingController();
  final _destination = TextEditingController();
  final _duration = TextEditingController();
  final _budget = TextEditingController();
  final _notes = TextEditingController();
  DateTime? _date;
  DateTime? _altDate;
  String _type = 'educational';
  final Set<String> _services = <String>{};
  bool _prChooses = true;
  final Map<String, String> _chosen = {}; // معرّف الشركة -> الاسم
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final me = MockDataService.instance.currentUser;
    _teacher.text =
        LocaleService.instance.language == AppLanguage.ar ? me.fullNameAr : me.fullName;
  }

  @override
  void dispose() {
    _teacher.dispose();
    _grade.dispose();
    _students.dispose();
    _destination.dispose();
    _duration.dispose();
    _budget.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<DateTime?> _pick(DateTime? current) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: current ?? now.add(const Duration(days: 14)),
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _submit() async {
    if (_saving) return;
    final students = int.tryParse(_students.text.trim()) ?? 0;
    if (_teacher.text.trim().isEmpty ||
        _grade.text.trim().isEmpty ||
        _destination.text.trim().isEmpty ||
        students <= 0 ||
        _date == null) {
      _snack(_s('من فضلك املأ الحقول المطلوبة (الصف، عدد الطلاب، الوجهة، التاريخ)',
          'Please fill in the required fields (class, students, destination, date)',
          'Bitte die Pflichtfelder ausfüllen (Klasse, Schüler, Ziel, Datum)'));
      return;
    }
    if (_services.isEmpty) {
      _snack(_s('اختر خدمة واحدة على الأقل', 'Select at least one service',
          'Mindestens eine Leistung auswählen'));
      return;
    }
    if (!_prChooses && _chosen.isEmpty) {
      _snack(_s('اختر شركة أو اترك الاختيار لمكتب العلاقات العامة',
          'Select a company or let the PR office choose',
          'Unternehmen wählen oder dem PR-Büro die Auswahl überlassen'));
      return;
    }
    setState(() => _saving = true);
    try {
      final me = MockDataService.instance.currentUser;
      final id = 'TR-${DateTime.now().millisecondsSinceEpoch}';
      await FirebaseFirestore.instance.collection('tripRequests').doc(id).set({
        'ownerCode': me.userId,
        'teacherName': _teacher.text.trim(),
        'grade': _grade.text.trim(),
        'students': students,
        'destination': _destination.text.trim(),
        'preferredDate': _date!.toIso8601String(),
        'alternativeDate': _altDate?.toIso8601String(),
        'duration': _duration.text.trim(),
        'tripType': _type,
        'services': _services.toList(),
        'budgetPerStudent': _budget.text.trim(),
        'notes': _notes.text.trim(),
        'prChooses': _prChooses,
        'companyIds': _prChooses ? <String>[] : _chosen.keys.toList(),
        'companyNames': _prChooses ? <String>[] : _chosen.values.toList(),
        'status': 'new',
        'createdAt': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      setState(() => _saving = false);
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(_s('تم إرسال الطلب', 'Request sent', 'Anfrage gesendet')),
          content: Text(_s(
            'رقم الطلب: $id\nسيتواصل معك مكتب العلاقات العامة بالعروض.',
            'Request no.: $id\nThe PR office will get back to you with quotations.',
            'Anfrage-Nr.: $id\nDas PR-Büro meldet sich mit den Angeboten.',
          )),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_s('حسناً', 'OK', 'OK')),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      final code = e is FirebaseException ? e.code : 'error';
      _snack('${_s('تعذر إرسال الطلب، حاول مرة أخرى', 'Could not send the request, please try again', 'Anfrage konnte nicht gesendet werden, bitte erneut versuchen')} ($code)');
    }
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 14, color: DSBAColors.primaryCrimson)),
      );

  Widget _field(TextEditingController c, String label,
      {TextInputType? type, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: type,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Widget _dateField(String label, DateTime? value, ValueChanged<DateTime?> onChanged,
      {bool clearable = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () async {
          final d = await _pick(value);
          if (d != null) setState(() => onChanged(d));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: clearable && value != null
                ? IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => onChanged(null)),
                  )
                : const Icon(Icons.calendar_today_outlined),
          ),
          child: Text(value == null ? '' : _fmt(value)),
        ),
      ),
    );
  }

  Widget _companiesPicker() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('companies')
          .where('status', isEqualTo: 'approved')
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snap.data!.docs.where((d) {
          final e = DateTime.tryParse((d.data()['licenseExpiry'] as String?) ?? '');
          return e != null && e.isAfter(DateTime.now());
        }).toList();
        if (docs.isEmpty) {
          return Text(
            _s('لا توجد شركات معتمدة حالياً', 'No approved companies yet',
                'Noch keine zugelassenen Unternehmen'),
            style: const TextStyle(color: DSBAColors.textMuted),
          );
        }
        return Column(
          children: docs.map((d) {
            final name = (d.data()['companyName'] as String?) ?? '-';
            return CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: DSBAColors.primaryCrimson,
              value: _chosen.containsKey(d.id),
              title: Text(name),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _chosen[d.id] = name;
                } else {
                  _chosen.remove(d.id);
                }
              }),
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_s('طلب عرض سعر لرحلة', 'Request a trip quotation',
            'Angebotsanfrage für einen Ausflug')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _s(
              'يُرسل الطلب لمكتب العلاقات العامة، وهو من يتواصل مع الشركات ويعرض عليك العروض. لا يتم التواصل مع الشركات مباشرة.',
              'The request goes to the PR office, which contacts the companies and shares the quotations with you. Please do not contact companies directly.',
              'Die Anfrage geht an das PR-Büro, das die Unternehmen kontaktiert und Ihnen die Angebote vorlegt. Bitte kontaktieren Sie die Unternehmen nicht direkt.',
            ),
            style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted, height: 1.5),
          ),
          _title(_s('بيانات الرحلة', 'Trip details', 'Reisedaten')),
          _field(_teacher, _s('اسم المدرس', 'Teacher name', 'Name der Lehrkraft')),
          _field(_grade, _s('الصف / المجموعة', 'Class / Grade', 'Klasse / Stufe')),
          _field(_students, _s('عدد الطلاب المتوقع', 'Expected number of students',
              'Voraussichtliche Schülerzahl'), type: TextInputType.number),
          _field(_destination, _s('الوجهة المقترحة', 'Proposed destination', 'Vorgeschlagenes Ziel')),
          _dateField(_s('التاريخ المفضل', 'Preferred date', 'Wunschtermin'), _date,
              (d) => _date = d),
          _dateField(_s('تاريخ بديل (اختياري)', 'Alternative date (optional)',
              'Ersatztermin (optional)'), _altDate, (d) => _altDate = d, clearable: true),
          _field(_duration, _s('مدة الرحلة (مثلاً يوم واحد)', 'Trip duration (e.g. one day)',
              'Dauer (z. B. ein Tag)')),
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: InputDecoration(labelText: _s('نوع الرحلة', 'Trip type', 'Art des Ausflugs')),
            items: _tripTypes
                .map((t) => DropdownMenuItem(value: t, child: Text(_typeLabel(t))))
                .toList(),
            onChanged: (v) => setState(() => _type = v ?? 'educational'),
          ),
          _title(_s('الخدمات المطلوبة', 'Required services', 'Benötigte Leistungen')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: _serviceIds
                .map((id) => FilterChip(
                      label: Text(_serviceLabel(id)),
                      selected: _services.contains(id),
                      onSelected: (v) => setState(() {
                        if (v) {
                          _services.add(id);
                        } else {
                          _services.remove(id);
                        }
                      }),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          _field(_budget, _s('الميزانية التقريبية للطالب (اختياري)',
              'Approximate budget per student (optional)',
              'Ungefähres Budget pro Schüler (optional)'), type: TextInputType.number),
          _field(_notes, _s('ملاحظات إضافية', 'Additional notes', 'Weitere Hinweise'), maxLines: 3),
          _title(_s('الشركات', 'Companies', 'Unternehmen')),
          RadioListTile<bool>(
            dense: true,
            contentPadding: EdgeInsets.zero,
            activeColor: DSBAColors.primaryCrimson,
            value: true,
            groupValue: _prChooses,
            onChanged: (v) => setState(() => _prChooses = v ?? true),
            title: Text(_s('اترك الاختيار لمكتب العلاقات العامة',
                'Let the PR office choose', 'Dem PR-Büro die Auswahl überlassen')),
          ),
          RadioListTile<bool>(
            dense: true,
            contentPadding: EdgeInsets.zero,
            activeColor: DSBAColors.primaryCrimson,
            value: false,
            groupValue: _prChooses,
            onChanged: (v) => setState(() => _prChooses = v ?? true),
            title: Text(_s('أختار الشركات بنفسي', 'I will choose the companies',
                'Ich wähle die Unternehmen selbst')),
          ),
          if (!_prChooses) _companiesPicker(),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_s('إرسال الطلب', 'Send request', 'Anfrage senden')),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
