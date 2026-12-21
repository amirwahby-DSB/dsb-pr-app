import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/locale_service.dart';

/// إعلان محفوظ في Firestore بثلاث لغات (العربي إجباري، الإنجليزي والألماني اختياريين).
/// المرفقات روابط (مثلاً Google Drive) مش ملفات.
class FsAnnouncement {
  final String id;
  final Map<String, String> titles;
  final Map<String, String> bodies;
  final List<String> links;
  final String authorName;
  final DateTime createdAt;

  const FsAnnouncement({
    required this.id,
    required this.titles,
    required this.bodies,
    required this.links,
    required this.authorName,
    required this.createdAt,
  });

  /// النص بلغة التطبيق الحالية، ولو فاضي يرجع للعربي
  String _pick(Map<String, String> m) {
    final key = switch (LocaleService.instance.language) {
      AppLanguage.ar => 'ar',
      AppLanguage.en => 'en',
      AppLanguage.de => 'de',
    };
    final v = (m[key] ?? '').trim();
    return v.isNotEmpty ? v : (m['ar'] ?? '');
  }

  String get title => _pick(titles);
  String get body => _pick(bodies);

  factory FsAnnouncement.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    String s(String key) => (data[key] as String?) ?? '';
    final rawLinks = data['links'];
    return FsAnnouncement(
      id: d.id,
      titles: {'ar': s('titleAr'), 'en': s('titleEn'), 'de': s('titleDe')},
      bodies: {'ar': s('bodyAr'), 'en': s('bodyEn'), 'de': s('bodyDe')},
      links: rawLinks is List ? rawLinks.whereType<String>().toList() : <String>[],
      authorName: s('authorName'),
      createdAt: DateTime.tryParse(s('createdAt')) ?? DateTime.now(),
    );
  }
}
