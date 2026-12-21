import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/fs_announcement.dart';
import '../models/app_user.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'announcements_strings.dart';

String _s(String ar, String en, String de) =>
    switch (LocaleService.instance.language) {
      AppLanguage.ar => ar,
      AppLanguage.en => en,
      AppLanguage.de => de,
    };

void _openComposeSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _ComposeSheet(),
  );
}

/// الإعلانات: محفوظة في Firestore وبثلاث لغات. النشر والحذف للعلاقات العامة.
class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({super.key});

  Future<void> _delete(BuildContext context, FsAnnouncement a) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_s('حذف الإعلان؟', 'Delete announcement?', 'Ankündigung löschen?')),
        content: Text(a.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AnnouncementsStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_s('حذف', 'Delete', 'Löschen')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await FirebaseFirestore.instance.collection('announcements').doc(a.id).delete();
    } catch (_) {
      messenger.showSnackBar(SnackBar(
        content: Text(_s('تعذر الحذف', 'Could not delete', 'Löschen fehlgeschlagen')),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPost = MockDataService.instance.currentUser.role.canManageRequests;

    return Scaffold(
      appBar: AppBar(title: Text(AnnouncementsStrings.title)),
      floatingActionButton: canPost
          ? FloatingActionButton.extended(
              onPressed: () => _openComposeSheet(context),
              icon: const Icon(Icons.campaign_outlined),
              label: Text(AnnouncementsStrings.postButton),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('announcements')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text(
                _s('تعذر تحميل الإعلانات', 'Could not load announcements',
                    'Ankündigungen konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snap.data!.docs.map(FsAnnouncement.fromDoc).toList();
          if (items.isEmpty) {
            return Center(
              child: Text(
                AnnouncementsStrings.emptyState,
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _AnnouncementCard(
              a: items[i],
              canDelete: canPost,
              onDelete: () => _delete(context, items[i]),
            ),
          );
        },
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final FsAnnouncement a;
  final bool canDelete;
  final VoidCallback onDelete;
  const _AnnouncementCard({
    required this.a,
    required this.canDelete,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.campaign_outlined, color: DSBAColors.primaryCrimson),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    a.title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                if (canDelete)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: _s('حذف', 'Delete', 'Löschen'),
                    onPressed: onDelete,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(a.body, style: const TextStyle(fontSize: 13, height: 1.5)),
            if (a.links.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final l in a.links)
                Row(
                  children: [
                    const Icon(Icons.link, size: 16, color: DSBAColors.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SelectableText(
                        l,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_outlined, size: 18),
                      tooltip: _s('نسخ الرابط', 'Copy link', 'Link kopieren'),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: l));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(_s('تم النسخ', 'Copied', 'Kopiert'))),
                        );
                      },
                    ),
                  ],
                ),
            ],
            const SizedBox(height: 10),
            Text(
              '${AnnouncementsStrings.publishedBy(a.authorName)} · ${a.createdAt.toString().split(' ').first}',
              style: const TextStyle(fontSize: 11, color: DSBAColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// نموذج "إعلان جديد": عربي إجباري، إنجليزي وألماني اختياريين، وروابط مرفقات.
class _ComposeSheet extends StatefulWidget {
  const _ComposeSheet();

  @override
  State<_ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends State<_ComposeSheet> {
  final _titleAr = TextEditingController();
  final _bodyAr = TextEditingController();
  final _titleEn = TextEditingController();
  final _bodyEn = TextEditingController();
  final _titleDe = TextEditingController();
  final _bodyDe = TextEditingController();
  final _link = TextEditingController();
  final List<String> _links = [];
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _titleAr.dispose();
    _bodyAr.dispose();
    _titleEn.dispose();
    _bodyEn.dispose();
    _titleDe.dispose();
    _bodyDe.dispose();
    _link.dispose();
    super.dispose();
  }

  bool _isLink(String s) => s.startsWith('http://') || s.startsWith('https://');

  void _addLink() {
    final l = _link.text.trim();
    if (!_isLink(l)) {
      setState(() => _error = _s(
            'الرابط غير صحيح، لازم يبدأ بـ http أو https',
            'Invalid link, it must start with http or https',
            'Ungültiger Link, er muss mit http oder https beginnen',
          ));
      return;
    }
    setState(() {
      _links.add(l);
      _link.clear();
      _error = null;
    });
  }

  Future<void> _publish() async {
    final titleAr = _titleAr.text.trim();
    final bodyAr = _bodyAr.text.trim();
    if (titleAr.isEmpty || bodyAr.isEmpty) {
      setState(() => _error = _s(
            'اكتب العنوان والنص بالعربي',
            'The Arabic title and text are required',
            'Arabischer Titel und Text sind erforderlich',
          ));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final me = MockDataService.instance.currentUser;
    final pending = _link.text.trim();
    final allLinks = [..._links, if (_isLink(pending)) pending];
    try {
      await FirebaseFirestore.instance.collection('announcements').add({
        'titleAr': titleAr,
        'bodyAr': bodyAr,
        'titleEn': _titleEn.text.trim(),
        'bodyEn': _bodyEn.text.trim(),
        'titleDe': _titleDe.text.trim(),
        'bodyDe': _bodyDe.text.trim(),
        'links': allLinks,
        'authorName': me.fullNameAr,
        'authorCode': me.userId,
        'createdAt': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _s(
          'تعذر النشر، حاول مرة أخرى',
          'Could not publish, please try again',
          'Veröffentlichen fehlgeschlagen, bitte erneut versuchen',
        );
      });
    }
  }

  Widget _section(String label, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: DSBAColors.primaryCrimson)),
          if (hint != null)
            Text(hint,
                style: const TextStyle(fontSize: 11, color: DSBAColors.textMuted)),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String label,
      {int maxLines = 1, bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: c,
        maxLines: maxLines,
        textDirection: ltr ? TextDirection.ltr : null,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final optionalHint = _s(
      'اختياري: لو تركته فاضي يظهر النص العربي',
      'Optional: if left empty the Arabic text is shown',
      'Optional: bei leerem Feld wird der arabische Text angezeigt',
    );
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
              Text(AnnouncementsStrings.newAnnouncementTitle,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              _section(_s('العربية (إجباري)', 'Arabic (required)', 'Arabisch (erforderlich)')),
              _field(_titleAr, _s('العنوان', 'Title', 'Titel')),
              _field(_bodyAr, _s('النص', 'Text', 'Text'), maxLines: 4),
              _section('English', hint: optionalHint),
              _field(_titleEn, 'Title', ltr: true),
              _field(_bodyEn, 'Text', maxLines: 4, ltr: true),
              _section('Deutsch', hint: optionalHint),
              _field(_titleDe, 'Titel', ltr: true),
              _field(_bodyDe, 'Text', maxLines: 4, ltr: true),
              _section(_s('روابط مرفقات (اختياري)', 'Attachment links (optional)',
                  'Anhang-Links (optional)')),
              _field(_link, _s('رابط (Google Drive مثلاً)', 'Link (e.g. Google Drive)',
                  'Link (z. B. Google Drive)'), ltr: true),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _addLink,
                  icon: const Icon(Icons.add_link),
                  label: Text(_s('إضافة الرابط', 'Add link', 'Link hinzufügen')),
                ),
              ),
              for (final l in _links)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.link, size: 18),
                  title: Text(l,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 12)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _links.remove(l)),
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: Text(AnnouncementsStrings.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : _publish,
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(AnnouncementsStrings.publish),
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
}
