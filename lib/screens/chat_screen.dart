import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../models/chat_message.dart';
import '../services/locale_service.dart';
import '../services/mock_data_service.dart';
import '../theme/app_theme.dart';
import 'chat_strings.dart';

String _s(String ar, String en, String de) =>
    switch (LocaleService.instance.language) {
      AppLanguage.ar => ar,
      AppLanguage.en => en,
      AppLanguage.de => de,
    };

const _generalThread = 'general_pr_office';
const _officePrefix = 'office_';

/// محادثة حقيقية على Firestore:
/// - المدرس: محادثة خاصة مع مكتب العلاقات العامة (office_<الكود>)
/// - كل طلب له محادثة (threadId = رقم الطلب)
/// - موظفو العلاقات العامة: 'general_pr_office' يفتح لهم صندوق كل المحادثات
class ChatScreen extends StatefulWidget {
  final String threadId;
  final String? title;
  const ChatScreen({super.key, required this.threadId, this.title});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _db = FirebaseFirestore.instance;
  bool _sending = false;

  AppUser get _me => MockDataService.instance.currentUser;
  bool get _isPR => _me.role.canManageRequests;
  String get _myName =>
      LocaleService.instance.language == AppLanguage.ar ? _me.fullNameAr : _me.fullName;

  /// رقم المحادثة الفعلي
  String get _tid => widget.threadId == _generalThread
      ? '$_officePrefix${_me.userId}'
      : widget.threadId;

  bool get _isOffice => _tid.startsWith(_officePrefix);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// صاحب المحادثة: للمكتب من الرقم نفسه، وللطلب من وثيقة الطلب
  Future<({String code, String name})?> _owner() async {
    if (_isOffice) {
      final code = _tid.substring(_officePrefix.length);
      return (code: code, name: _isPR ? '' : _myName);
    }
    final req = await _db.collection('requests').doc(_tid).get();
    final data = req.data();
    final code = data?['ownerCode'] as String?;
    if (code == null) return null;
    return (code: code, name: (data?['requesterName'] as String?) ?? '');
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final owner = await _owner();
      if (owner == null) {
        _snack(_s('تعذر تحديد صاحب المحادثة', 'Could not identify the conversation owner',
            'Gesprächspartner konnte nicht ermittelt werden'));
      } else {
        final now = DateTime.now().toIso8601String();
        final thread = <String, dynamic>{
          'ownerCode': owner.code,
          'kind': _isOffice ? 'office' : 'request',
          'lastMessage': text,
          'lastAt': now,
          'lastSender': _me.userId,
        };
        if (owner.name.isNotEmpty) thread['ownerName'] = owner.name;
        final ref = _db.collection('chats').doc(_tid);
        await ref.set(thread, SetOptions(merge: true));
        await ref.collection('messages').add({
          'senderCode': _me.userId,
          'senderName': _myName,
          'text': text,
          'sentAt': now,
          'isStaff': _isPR,
        });
        _controller.clear();
      }
    } catch (_) {
      _snack(_s('تعذر إرسال الرسالة، حاول مرة أخرى', 'Could not send the message, please try again',
          'Nachricht konnte nicht gesendet werden, bitte erneut versuchen'));
    }
    if (mounted) setState(() => _sending = false);
  }

  ChatMessage _toMessage(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    final sender = (data['senderCode'] as String?) ?? '';
    return ChatMessage(
      messageId: d.id,
      threadId: _tid,
      senderId: sender,
      senderName: (data['senderName'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      sentAt: DateTime.tryParse((data['sentAt'] as String?) ?? '') ?? DateTime.now(),
      isMe: sender == _me.userId,
    );
  }

  @override
  Widget build(BuildContext context) {
    // موظفو العلاقات العامة: تبويب المحادثة يفتح صندوق كل المحادثات
    if (widget.threadId == _generalThread && _isPR) {
      return const ChatInboxScreen();
    }
    final title = widget.title ??
        (_isOffice ? ChatStrings.generalOfficeTitle : ChatStrings.threadTitle(_tid));

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _db
                  .collection('chats')
                  .doc(_tid)
                  .collection('messages')
                  .orderBy('sentAt', descending: true)
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Text(
                      _s('تعذر تحميل المحادثة', 'Could not load the conversation',
                          'Konversation konnte nicht geladen werden'),
                      style: const TextStyle(color: DSBAColors.textMuted),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _s('لا توجد رسائل بعد، ابدأ المحادثة', 'No messages yet, start the conversation',
                            'Noch keine Nachrichten, starten Sie das Gespräch'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: DSBAColors.textMuted),
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, i) => _MessageBubble(message: _toMessage(docs[i])),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: InputDecoration(
                        hintText: ChatStrings.messageHint,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  CircleAvatar(
                    backgroundColor: DSBAColors.primaryCrimson,
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white, size: 18),
                      onPressed: _sending ? null : _send,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    final isMe = message.isMe;
    return Align(
      alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
        decoration: BoxDecoration(
          color: isMe ? DSBAColors.primaryCrimson : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: isMe ? null : Border.all(color: const Color(0xFFE0E0E0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Text(message.senderName,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: DSBAColors.primaryCrimson)),
            if (!isMe) const SizedBox(height: 3),
            Text(
              message.text,
              style: TextStyle(color: isMe ? Colors.white : DSBAColors.neutralDark, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              '${message.sentAt.hour.toString().padLeft(2, '0')}:${message.sentAt.minute.toString().padLeft(2, '0')}',
              style: TextStyle(
                fontSize: 9,
                color: isMe ? Colors.white70 : DSBAColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صندوق المحادثات لموظفي العلاقات العامة: كل المحادثات، الأحدث أولاً.
class ChatInboxScreen extends StatelessWidget {
  const ChatInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_s('المحادثات', 'Conversations', 'Unterhaltungen'))),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('chats')
            .orderBy('lastAt', descending: true)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text(
                _s('تعذر تحميل المحادثات', 'Could not load conversations',
                    'Unterhaltungen konnten nicht geladen werden'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return Center(
              child: Text(
                _s('لا توجد محادثات بعد', 'No conversations yet', 'Noch keine Unterhaltungen'),
                style: const TextStyle(color: DSBAColors.textMuted),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final d = docs[i];
              final data = d.data();
              final kind = (data['kind'] as String?) ?? 'office';
              final name = (data['ownerName'] as String?) ?? '';
              final owner = (data['ownerCode'] as String?) ?? d.id;
              final title = name.isNotEmpty ? name : owner;
              final last = (data['lastMessage'] as String?) ?? '';
              final at = ((data['lastAt'] as String?) ?? '').replaceFirst('T', ' ');
              final when = at.length >= 16 ? at.substring(0, 16) : at;
              final isRequest = kind == 'request';
              final subtitle =
                  isRequest ? '${_s('طلب', 'Request', 'Anfrage')} ${d.id}\n$last' : last;
              return Card(
                child: ListTile(
                  leading: Icon(
                    isRequest ? Icons.assignment_outlined : Icons.person_outline,
                    color: DSBAColors.primaryCrimson,
                  ),
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                  isThreeLine: isRequest,
                  trailing: Text(when,
                      style: const TextStyle(fontSize: 10, color: DSBAColors.textMuted)),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(threadId: d.id, title: title),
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
