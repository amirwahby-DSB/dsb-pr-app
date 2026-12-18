import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/pr_request.dart';
import '../services/locale_service.dart';
import '../theme/app_theme.dart';

/// بطاقة روابط مرفقات الطلب (تظهر فقط لو فيه روابط).
class RequestAttachmentsCard extends StatelessWidget {
  final PRRequest request;
  const RequestAttachmentsCard({super.key, required this.request});

  String _s(String ar, String en, String de) =>
      switch (LocaleService.instance.language) {
        AppLanguage.ar => ar,
        AppLanguage.en => en,
        AppLanguage.de => de,
      };

  @override
  Widget build(BuildContext context) {
    final raw = request.dynamicFields['attachmentLinks'];
    final links = raw is List ? raw.whereType<String>().toList() : <String>[];
    if (links.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.attach_file, size: 18, color: DSBAColors.primaryCrimson),
                  const SizedBox(width: 6),
                  Text(
                    _s('مرفقات الطلب', 'Request attachments', 'Anhänge der Anfrage'),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...links.map(
                (l) => Row(
                  children: [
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
