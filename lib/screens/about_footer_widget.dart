import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// نصوص الاعتمادات (غيّرها من هنا فقط)
const _creditCaption = 'Concept Development & Project Management';
const _creditName = 'Amir Wahby';
const _creditTitle = 'Public Relations Manager (DSBA)';

/// Official credit block — must appear on every Settings/About screen
/// per the DSBA PR office requirement.
/// المحتوى إنجليزي بالكامل، فالكارت يُعرض دايماً من الشمال لليمين
/// عشان الأرقام وعلامات الترقيم متتعكسش داخل الصفحات العربية.
class AboutFooter extends StatelessWidget {
  const AboutFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: DSBAColors.neutralDark,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Colors.white,
              backgroundImage: const AssetImage('assets/branding/dsba_logo.jpg'),
              onBackgroundImageError: (_, __) {},
            ),
            const SizedBox(height: 10),
            const Text(
              'Deutsche Schule der Borromäerinnen Alexandria (DSBA)',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 8),
            const Text(
              _creditCaption,
              textAlign: TextAlign.center,
              style: TextStyle(color: DSBAColors.accentGold, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 4),
            const Text(
              _creditName,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: DSBAColors.accentGold,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Text(
              _creditTitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: DSBAColors.accentGold, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 10),
            const Divider(color: Colors.white24),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.email_outlined, size: 14, color: Colors.white70),
                SizedBox(width: 6),
                Text('p.r@dsb-alexandria.de',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.phone_outlined, size: 14, color: Colors.white70),
                SizedBox(width: 6),
                Text('+20 101 35 35 436', style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
