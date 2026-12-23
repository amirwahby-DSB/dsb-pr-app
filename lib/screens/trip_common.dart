import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/locale_service.dart';
import '../theme/app_theme.dart';

/// ترجمة نص حسب لغة التطبيق
String tr(String ar, String en, String de) =>
    switch (LocaleService.instance.language) {
      AppLanguage.ar => ar,
      AppLanguage.en => en,
      AppLanguage.de => de,
    };

const tripStatuses = [
  'new',
  'underReview',
  'sentToCompanies',
  'awaitingQuotes',
  'quotesReceived',
  'sentToTeacher',
  'teacherReviewing',
  'approved',
  'rejected',
  'completed',
  'cancelled',
];

String tripStatusLabel(String id) => switch (id) {
      'new' => tr('طلب جديد', 'New request', 'Neue Anfrage'),
      'underReview' => tr('قيد المراجعة', 'Under review', 'In Prüfung'),
      'sentToCompanies' => tr('أُرسل للشركات', 'Sent to companies', 'An Unternehmen gesendet'),
      'awaitingQuotes' => tr('بانتظار العروض', 'Awaiting quotations', 'Warten auf Angebote'),
      'quotesReceived' => tr('وصلت العروض', 'Quotations received', 'Angebote eingegangen'),
      'sentToTeacher' => tr('أُرسل للمدرس', 'Sent to teacher', 'An Lehrkraft gesendet'),
      'teacherReviewing' => tr('المدرس يراجع', 'Teacher reviewing', 'Lehrkraft prüft'),
      'approved' => tr('معتمد', 'Approved', 'Genehmigt'),
      'rejected' => tr('مرفوض', 'Rejected', 'Abgelehnt'),
      'completed' => tr('مكتمل', 'Completed', 'Abgeschlossen'),
      'cancelled' => tr('ملغى', 'Cancelled', 'Storniert'),
      _ => id,
    };

Color tripStatusColor(String id) => switch (id) {
      'new' => Colors.blue.shade700,
      'approved' || 'completed' => DSBAColors.success,
      'rejected' || 'cancelled' => Colors.red.shade700,
      _ => Colors.orange.shade800,
    };

String tripTypeLabel(String id) => switch (id) {
      'educational' => tr('تعليمية', 'Educational', 'Bildungsreise'),
      'cultural' => tr('ثقافية', 'Cultural', 'Kulturell'),
      'recreational' => tr('ترفيهية', 'Recreational', 'Freizeit'),
      'historical' => tr('تاريخية', 'Historical', 'Historisch'),
      _ => tr('أخرى', 'Other', 'Sonstiges'),
    };

String tripServiceLabel(String id) => switch (id) {
      'transportation' => tr('النقل والمواصلات', 'Transportation', 'Transport'),
      'meals' => tr('الوجبات', 'Meals', 'Verpflegung'),
      'hotel' => tr('الإقامة الفندقية', 'Hotel accommodation', 'Hotelunterkunft'),
      'guide' => tr('مرشد سياحي', 'Tour guide', 'Reiseleiter'),
      'tickets' => tr('تذاكر الدخول', 'Entrance tickets', 'Eintrittskarten'),
      _ => tr('متطلبات أخرى', 'Other requirements', 'Sonstige Anforderungen'),
    };

DateTime? tripDate(dynamic v) => v is String ? DateTime.tryParse(v) : null;

String tripFmt(DateTime? d) => d == null
    ? '-'
    : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String tripMoney(num v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

class TripStatusChip extends StatelessWidget {
  final String status;
  const TripStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final c = tripStatusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        tripStatusLabel(status),
        style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// نموذج تسجيل عرض سعر (للعلاقات العامة فقط) — فيه حاسبة تكلفة الرحلة
Future<void> showQuoteSheet(
  BuildContext context, {
  required String requestId,
  required List<String> requestedCompanies,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _QuoteSheet(requestId: requestId, requested: requestedCompanies),
  );
}

class _QuoteSheet extends StatefulWidget {
  final String requestId;
  final List<String> requested;
  const _QuoteSheet({required this.requestId, required this.requested});

  @override
  State<_QuoteSheet> createState() => _QuoteSheetState();
}

class _QuoteSheetState extends State<_QuoteSheet> {
  final _company = TextEditingController();
  final _price = TextEditingController();
  final _transport = TextEditingController();
  final _hotelMeals = TextEditingController();
  final _inclusions = TextEditingController();
  final _exclusions = TextEditingController();
  final _payment = TextEditingController();
  final _link = TextEditingController();

  // حاسبة التكلفة (إجمالي كل بند للمجموعة كلها)
  final _costBus = TextEditingController();
  final _costHotel = TextEditingController();
  final _costMeals = TextEditingController();
  final _costGuide = TextEditingController();
  final _costTickets = TextEditingController();
  final _costOther = TextEditingController();
  final _extraPct = TextEditingController();

  int _students = 0;
  bool _busy = false;
  String? _error;

  List<TextEditingController> get _costCtrls =>
      [_costBus, _costHotel, _costMeals, _costGuide, _costTickets, _costOther];

  @override
  void initState() {
    super.initState();
    for (final c in [..._costCtrls, _extraPct]) {
      c.addListener(_recalc);
    }
    _loadStudents();
  }

  @override
  void dispose() {
    for (final c in [
      _company, _price, _transport, _hotelMeals, _inclusions, _exclusions,
      _payment, _link, ..._costCtrls, _extraPct,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadStudents() async {
    try {
      final s = await FirebaseFirestore.instance
          .collection('tripRequests')
          .doc(widget.requestId)
          .get();
      final n = (s.data()?['students'] as num?)?.toInt() ?? 0;
      if (!mounted) return;
      _students = n;
      _recalc();
    } catch (_) {}
  }

  double _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;

  double get _subtotal => _costCtrls.fold(0.0, (a, c) => a + _num(c));
  double get _total => _subtotal * (1 + _num(_extraPct) / 100);
  double get _perStudent => _students > 0 ? _total / _students : 0;

  /// يحدّث السعر للطالب تلقائياً من التكاليف
  void _recalc() {
    if (_subtotal > 0 && _students > 0) {
      final v = _perStudent;
      _price.text = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    }
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final company = _company.text.trim();
    final price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
    if (company.isEmpty || price == null || price <= 0) {
      setState(() => _error = tr(
            'اكتب اسم الشركة وسعر الطالب',
            'Enter the company name and the price per student',
            'Unternehmen und Preis pro Schüler eingeben',
          ));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final items = <String, double>{
      'transport': _num(_costBus),
      'accommodation': _num(_costHotel),
      'meals': _num(_costMeals),
      'guide': _num(_costGuide),
      'tickets': _num(_costTickets),
      'other': _num(_costOther),
    }..removeWhere((_, v) => v <= 0);
    try {
      await FirebaseFirestore.instance
          .collection('tripRequests')
          .doc(widget.requestId)
          .collection('quotes')
          .add({
        'kind': 'quote',
        'companyName': company,
        'pricePerStudent': price,
        'currency': 'EGP',
        'costItems': items,
        'extraPercent': _num(_extraPct),
        'totalCost': items.isEmpty ? price * _students : double.parse(_total.toStringAsFixed(2)),
        'studentsAtQuote': _students,
        'transport': _transport.text.trim(),
        'hotelMeals': _hotelMeals.text.trim(),
        'inclusions': _inclusions.text.trim(),
        'exclusions': _exclusions.text.trim(),
        'paymentTerms': _payment.text.trim(),
        'documentLink': _link.text.trim(),
        'sharedWithTeacher': false,
        'createdAt': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      final code = e is FirebaseException ? e.code : 'error';
      setState(() {
        _busy = false;
        _error = '${tr('تعذر الحفظ', 'Could not save', 'Speichern fehlgeschlagen')} ($code)';
      });
    }
  }

  Widget _f(TextEditingController c, String label,
      {int maxLines = 1, TextInputType? type, bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        keyboardType: type,
        textDirection: ltr ? TextDirection.ltr : null,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Widget _calculator() {
    const num = TextInputType.numberWithOptions(decimal: true);
    final result = _students <= 0
        ? tr('تعذر تحديد عدد الطلاب من الطلب', 'Could not read the number of students from the request',
            'Schülerzahl konnte nicht ermittelt werden')
        : '${tripMoney(_total)} ÷ $_students ${tr('طالب', 'students', 'Schüler')} = '
            '${tripMoney(_perStudent)} EGP ${tr('للطالب', 'per student', 'pro Schüler')}';
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: DSBAColors.primaryCrimson.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('حاسبة التكلفة (إجمالي كل بند للمجموعة بالجنيه)',
              'Cost calculator (total per item for the whole group, EGP)',
              'Kostenrechner (Gesamtbetrag je Posten für die ganze Gruppe, EGP)'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 10),
          _f(_costBus, tr('النقل (الأتوبيس)', 'Transport (bus)', 'Transport (Bus)'), type: num),
          _f(_costHotel, tr('الإقامة', 'Accommodation', 'Unterkunft'), type: num),
          _f(_costMeals, tr('الوجبات', 'Meals', 'Verpflegung'), type: num),
          _f(_costGuide, tr('المرشد السياحي', 'Tour guide', 'Reiseleiter'), type: num),
          _f(_costTickets, tr('تذاكر الدخول', 'Entrance tickets', 'Eintrittskarten'), type: num),
          _f(_costOther, tr('تكاليف أخرى', 'Other costs', 'Sonstige Kosten'), type: num),
          _f(_extraPct, tr('نسبة إضافية % (ضريبة أو عمولة) - اختياري',
              'Extra % (tax or commission) - optional', 'Aufschlag % (Steuer/Provision) - optional'),
              type: num),
          Text(result,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 13, color: DSBAColors.primaryCrimson)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('تسجيل عرض سعر', 'Record a quotation', 'Angebot erfassen'),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 12),
              if (widget.requested.isNotEmpty) ...[
                Text(tr('الشركات المطلوبة:', 'Requested companies:', 'Angefragte Unternehmen:'),
                    style: const TextStyle(fontSize: 12, color: DSBAColors.textMuted)),
                Wrap(
                  spacing: 6,
                  children: widget.requested
                      .map((n) => ActionChip(
                            label: Text(n, style: const TextStyle(fontSize: 12)),
                            onPressed: () => setState(() => _company.text = n),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 10),
              ],
              _f(_company, tr('اسم الشركة', 'Company name', 'Unternehmen')),
              _calculator(),
              _f(
                _price,
                tr('السعر للطالب (جنيه) - يُحسب تلقائياً أو أدخله يدوياً',
                    'Price per student (EGP) - auto-calculated or enter manually',
                    'Preis pro Schüler (EGP) - automatisch oder manuell'),
                type: const TextInputType.numberWithOptions(decimal: true),
              ),
              _f(_transport, tr('تفاصيل النقل', 'Transportation details', 'Transportdetails'), maxLines: 2),
              _f(_hotelMeals, tr('الإقامة والوجبات', 'Hotel and meals', 'Hotel und Verpflegung'),
                  maxLines: 2),
              _f(_inclusions, tr('ما يشمله العرض', 'Inclusions', 'Inbegriffen'), maxLines: 2),
              _f(_exclusions, tr('ما لا يشمله العرض', 'Exclusions', 'Nicht inbegriffen'), maxLines: 2),
              _f(_payment, tr('شروط الدفع', 'Payment terms', 'Zahlungsbedingungen'), maxLines: 2),
              _f(_link, tr('رابط ملف العرض (Google Drive مثلاً)', 'Quotation file link (e.g. Google Drive)',
                  'Link zur Angebotsdatei (z. B. Google Drive)'),
                  ltr: true, type: TextInputType.url),
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: Text(tr('إلغاء', 'Cancel', 'Abbrechen')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(tr('حفظ', 'Save', 'Speichern')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
} no
