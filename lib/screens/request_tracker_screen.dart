import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../models/pr_request.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'chat_screen.dart';
import 'request_attachments_card.dart';
import 'request_tracker_strings.dart';

/// نصوص إضافية (AR/EN/DE) للمتابعة وسجل الإجراءات
class _ExtraStrings {
  static String _s(String ar, String en, String de) =>
      switch (LocaleService.instance.language) {
        AppLanguage.ar => ar,
        AppLanguage.en => en,
        AppLanguage.de => de,
      };

  static String get teacher => _s('المدرس', 'Teacher', 'Lehrkraft');
  static String get changeStatus =>
      _s('تغيير حالة الطلب', 'Change request status', 'Status ändern');
  static String get timeTaken => _s(
      'الوقت المستغرق للإنجاز', 'Time taken to complete', 'Bearbeitungsdauer');
  static String get actionsLog =>
      _s('سجل الإجراءات', 'Actions log', 'Maßnahmenprotokoll');
  static String get addAction =>
      _s('إضافة إجراء', 'Add action', 'Maßnahme hinzufügen');
  static String get noActions => _s('لا توجد إجراءات مسجلة بعد',
      'No actions logged yet', 'Noch keine Maßnahmen erfasst');
  static String get actionType =>
      _s('نوع الإجراء', 'Action type', 'Art der Maßnahme');
  static String get note => _s('ملاحظة', 'Note', 'Notiz');
  static String get save => _s('حفظ', 'Save', 'Speichern');
  static String get cancel => _s('إلغاء', 'Cancel', 'Abbrechen');
  static String get saveError => _s('تعذر الحفظ، حاول مرة أخرى',
      'Could not save, please try again',
      'Speichern fehlgeschlagen, bitte erneut versuchen');

  static String actionLabel(String type) => switch (type) {
        'letter' => _s('خطاب', 'Letter', 'Brief'),
        'phone' => _s('مكالمة هاتفية', 'Phone call', 'Telefonat'),
        'email' => _s('بريد إلكتروني', 'Email', 'E-Mail'),
        'meeting' => _s('اجتماع', 'Meeting', 'Besprechung'),
        _ => _s('أخرى', 'Other', 'Sonstiges'),
      };

  static String durationText(Duration d) {
    if (d.inDays >= 1) return '${d.inDays} ${_s('يوم', 'day(s)', 'Tag(e)')}';
    if (d.inHours >= 1) return '${d.inHours} ${_s('ساعة', 'hour(s)', 'Std.')}';
    final m = d.inMinutes < 1 ? 1 : d.inMinutes;
    return '$m ${_s('دقيقة', 'minute(s)', 'Min.')}';
  }
}

const _actionTypes = ['letter', 'phone', 'email', 'meeting', 'other'];

IconData _actionIcon(String type) => switch (type) {
      'letter' => Icons.description_outlined,
      'phone' => Icons.phone_outlined,
      'email' => Icons.email_outlined,
      'meeting' => Icons.groups_outlined,
      _ => Icons.more_horiz,
    };

class RequestTrackerScreen extends StatefulWidget {
  final PRRequest request;
  const RequestTrackerScreen({super.key, required this.request});

  @override
  State<RequestTrackerScreen> createState() => _RequestTrackerScreenState();
}

class _RequestTrackerScreenState extends State<RequestTrackerScreen> {
  static const _stages = [
    RequestStatus.pending,
    RequestStatus.inProgress,
    RequestStatus.completed,
  ];

  DocumentReference<Map<String, dynamic>> get _doc => FirebaseFirestore.instance
      .collection('requests')
      .doc(widget.request.requestId);

  PRRequest _current(DocumentSnapshot<Map<String, dynamic>>? snap) {
    final data = snap?.data();
    if (data == null) return widget.request;
    try {
      return PRRequest.fromJson(data);
    } catch (_) {
      return widget.request;
    }
  }

  void _showError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_ExtraStrings.saveError)));
  }

  Future<void> _setStatus(RequestStatus s) async {
    try {
      await _doc.update({
        'status': s.id,
        'completedAt': s == RequestStatus.completed
            ? DateTime.now().toIso8601String()
            : FieldValue.delete(),
      });
    } catch (_) {
      _showError();
    }
  }

  Future<void> _addAction() async {
    final noteController = TextEditingController();
    String type = 'letter';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(_ExtraStrings.addAction),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: InputDecoration(labelText: _ExtraStrings.actionType),
                items: _actionTypes
                    .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(_ExtraStrings.actionLabel(t)),
                        ))
                    .toList(),
                onChanged: (v) => setLocal(() => type = v ?? 'other'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                maxLines: 3,
                decoration: InputDecoration(labelText: _ExtraStrings.note),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_ExtraStrings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_ExtraStrings.save),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await _doc.collection('actions').add({
        'type': type,
        'note': noteController.text.trim(),
        'createdAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      _showError();
    }
  }
  
  Widget _stageRow(int currentIndex) {
    return Row(
      children: List.generate(_stages.length, (i) {
        final done = i <= currentIndex;
        final isLast = i == _stages.length - 1;
        return Expanded(
          child: Row(
            children: [
              Column(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: done ? statusColor(_stages[i].id) : const Color(0xFFE0E0E0),
                      shape: BoxShape.circle,
                    ),
                    child: done
                        ? const Icon(Icons.check, size: 15, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(height: 6),
                  Text(_stages[i].label, style: const TextStyle(fontSize: 10)),
                ],
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    height: 3,
                    color: i < currentIndex
                        ? DSBAColors.primaryCrimson
                        : const Color(0xFFE0E0E0),
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _statusPicker(PRRequest request) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text(_ExtraStrings.changeStatus,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: RequestStatus.values
              .map((s) => ChoiceChip(
                    label: Text(s.label),
                    selected: request.status == s,
                    onSelected: (_) => _setStatus(s),
                  ))
              .toList(),
        ),
      ],
    );
  }

  Widget _actionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_ExtraStrings.actionsLog,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            TextButton.icon(
              onPressed: _addAction,
              icon: const Icon(Icons.add),
              label: Text(_ExtraStrings.addAction),
            ),
          ],
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _doc
              .collection('actions')
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, actionsSnap) {
            final docs = actionsSnap.data?.docs ?? [];
            if (docs.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(_ExtraStrings.noActions,
                    style: const TextStyle(color: DSBAColors.textMuted)),
              );
            }
            return Column(
              children: docs.map((d) {
                final data = d.data();
                final type = (data['type'] as String?) ?? 'other';
                final note = (data['note'] as String?) ?? '';
                final created =
                    ((data['createdAt'] as String?) ?? '').replaceFirst('T', ' ');
                final shortDate =
                    created.length >= 16 ? created.substring(0, 16) : created;
                return Card(
                  child: ListTile(
                    leading: Icon(_actionIcon(type), color: DSBAColors.primaryCrimson),
                    title: Text(_ExtraStrings.actionLabel(type)),
                    subtitle: Text(note.isEmpty ? shortDate : '$note\n$shortDate'),
                    isThreeLine: note.isNotEmpty,
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPR = MockDataService.instance.currentUser.role.canManageRequests;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _doc.snapshots(),
      builder: (context, snap) {
        final request = _current(snap.data);
        final currentIndex =
            _stages.indexOf(request.status).clamp(0, _stages.length - 1);
        final teacher = request.requesterName;

        return Scaffold(
          appBar: AppBar(title: Text(request.requestId)),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(request.pillar.title,
                          style: const TextStyle(
                              color: DSBAColors.textMuted, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(request.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 16)),
                      if (teacher != null && teacher.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.person_outline,
                                size: 16, color: DSBAColors.textMuted),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                '${_ExtraStrings.teacher}: $teacher',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(request.description, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ),
              RequestAttachmentsCard(request: request),
              const SizedBox(height: 20),
              Text(RequestTrackerStrings.requestStatus,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 16),
              _stageRow(currentIndex),
              if (isPR) _statusPicker(request),
              if (request.completedAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.timer_outlined,
                          color: DSBAColors.primaryCrimson),
                      title: Text(_ExtraStrings.timeTaken),
                      subtitle: Text(_ExtraStrings.durationText(
                          request.completedAt!.difference(request.createdAt))),
                    ),
                  ),
                ),
              if (isPR) _actionsSection(),
              const SizedBox(height: 24),
              Text(RequestTrackerStrings.timeline,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person_outline,
                      color: DSBAColors.primaryCrimson),
                  title: Text(RequestTrackerStrings.prOfficerName),
                  subtitle: Text(RequestTrackerStrings.lastUpdated(
                      request.createdAt.toString().split('.').first)),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ChatScreen(threadId: request.requestId)),
                ),
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(RequestTrackerStrings.openChat),
              ),
            ],
          ),
        );
      },
    );
  }
}
