import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String kSupabaseUrl = 'https://bdbdimphbrsezftindck.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_Zik6vfMWUdxgdws1wrshjg_GeiJiqcq';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: kSupabaseUrl,
    anonKey: kSupabaseAnonKey,
  );
  runApp(const EgMasrApp());
}

class EgMasrApp extends StatelessWidget {
  const EgMasrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EG MASR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF006A4E)),
        useMaterial3: true,
      ),
      home: const EgMasrHomeScreen(),
    );
  }
}

enum ChatContactSource { friend, phoneContact }

enum ChatMessageKind { text, image, file, video, location, voiceNote }

class ChatThreadModel {
  final String id;
  final String title;
  final bool isGroup;
  final ChatContactSource sourceType;
  final List<String> memberIds;
  String lastMessagePreview;
  DateTime lastMessageAt;

  ChatThreadModel({
    required this.id,
    required this.title,
    required this.isGroup,
    required this.sourceType,
    required this.memberIds,
    required this.lastMessagePreview,
    required this.lastMessageAt,
  });
}

class ChatMessageModel {
  final String id;
  final String threadId;
  final String senderId;
  final ChatMessageKind kind;
  final String? textOrCaption;
  final String? fileName;
  final Duration? videoDuration;
  final Duration? voiceDuration;
  final double? latitude;
  final double? longitude;
  final bool isForwarded;
  final String? forwardedFromLabel;
  final DateTime createdAt;

  ChatMessageModel({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.kind,
    this.textOrCaption,
    this.fileName,
    this.videoDuration,
    this.voiceDuration,
    this.latitude,
    this.longitude,
    this.isForwarded = false,
    this.forwardedFromLabel,
    required this.createdAt,
  });

  static const Duration maxAllowedVideoDuration = Duration(hours: 3);

  static bool isVideoDurationAllowed(Duration duration) {
    return duration > Duration.zero && duration <= maxAllowedVideoDuration;
  }
}

class FeedPostItem {
  final String id;
  final String author;
  final String mediaType;
  final String content;
  final int videoMinutes;
  int likes;
  int shares;
  final List<String> comments;

  FeedPostItem({
    required this.id,
    required this.author,
    required this.mediaType,
    required this.content,
    this.videoMinutes = 0,
    this.likes = 0,
    this.shares = 0,
    List<String>? comments,
  }) : comments = comments ?? [];

  static const int maxFeedVideoMinutes = 3;

  static bool isFeedVideoAllowed(int minutes) {
    return minutes > 0 && minutes <= maxFeedVideoMinutes;
  }
}

class EgMasrHomeScreen extends StatefulWidget {
  const EgMasrHomeScreen({super.key});

  @override
  State<EgMasrHomeScreen> createState() => _EgMasrHomeScreenState();
}

class _EgMasrHomeScreenState extends State<EgMasrHomeScreen> {
  static const Color primaryGreen = Color(0xFF006A4E);
  int _selectedIndex = 0;

  final String _userName = 'هاني مهدي';
  final String _userPhone = '01012055498';
  late String _uniqueBarcode;
  String? _walletId;
  double _balance = 1250.00;
  String? _pinHash;
  bool _isSyncing = false;

  final TextEditingController _amountCtrl = TextEditingController();
  final List<String> _transactions = [];
  final List<String> _notifications = [
    'مرحبًا بك في محفظة EG MASR. الباركود الفريد جاهز للدفع.',
  ];

  final List<String> _friends = ['أحمد حسن', 'سارة محمود', 'كريم طارق'];
  final List<String> _phoneContacts = ['01063470854', '01122334455', '01298765432'];
  final List<String> _blockedUsers = [];

  late final List<ChatThreadModel> _threads;
  late String _selectedThreadId;
  final List<ChatMessageModel> _messages = [];

  final List<FeedPostItem> _feedPosts = [
    FeedPostItem(
      id: 'p1',
      author: 'هاني مهدي',
      mediaType: 'بوست',
      content: 'إطلاق نسخة EG MASR الموحدة للتواصل والخدمات والمحفظة.',
      likes: 12,
      shares: 3,
      comments: ['بالتوفيق يا بطل!'],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _uniqueBarcode = _generateUniqueBarcode(_userPhone);
    _threads = [
      ChatThreadModel(
        id: 't_friend_1',
        title: 'أحمد حسن (صديق)',
        isGroup: false,
        sourceType: ChatContactSource.friend,
        memberIds: ['أحمد حسن'],
        lastMessagePreview: 'أهلاً بك في شات EG MASR',
        lastMessageAt: DateTime.now(),
      ),
      ChatThreadModel(
        id: 't_contact_1',
        title: '01063470854 (جهة اتصال)',
        isGroup: false,
        sourceType: ChatContactSource.phoneContact,
        memberIds: ['01063470854'],
        lastMessagePreview: 'تواصل مباشر عبر رقم الهاتف',
        lastMessageAt: DateTime.now(),
      ),
      ChatThreadModel(
        id: 't_group_1',
        title: 'جروب فريق العمل والرحلات',
        isGroup: true,
        sourceType: ChatContactSource.friend,
        memberIds: ['أحمد حسن', 'سارة محمود'],
        lastMessagePreview: 'تم إنشاء الجروب',
        lastMessageAt: DateTime.now(),
      ),
    ];
    _selectedThreadId = _threads.first.id;
    _messages.add(
      ChatMessageModel(
        id: 'm_init',
        threadId: _selectedThreadId,
        senderId: 'أحمد حسن',
        kind: ChatMessageKind.text,
        textOrCaption: 'أهلاً بك يا هاني في شات EG MASR الجديد.',
        createdAt: DateTime.now(),
      ),
    );
    _loadWalletFromSupabase();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  String _generateUniqueBarcode(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final code = Random.secure().nextInt(900000) + 100000;
    return 'EGM-$digits-$code';
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

  String _formatNow(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}/${dt.month}/${dt.day} - $h:$m';
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: primaryGreen),
    );
  }

  Future<void> _loadWalletFromSupabase() async {
    setState(() => _isSyncing = true);
    try {
      final client = Supabase.instance.client;
      var wallet = await client
          .from('wallets')
          .select()
          .eq('user_phone', _userPhone)
          .maybeSingle();

      if (wallet == null) {
        wallet = await client
            .from('wallets')
            .insert({
              'user_phone': _userPhone,
              'balance': _balance,
              'account_barcode': _uniqueBarcode,
            })
            .select()
            .single();
      }

      final wId = wallet['id']?.toString();
      final dbBalance = double.tryParse(wallet['balance'].toString()) ?? _balance;
      final dbPin = wallet['pin_hash']?.toString();
      final dbBarcode = wallet['account_barcode']?.toString();

      if (wId != null) {
        final txRows = await client
            .from('wallet_transactions')
            .select()
            .eq('wallet_id', wId)
            .order('created_at', ascending: false);

        final noteRows = await client
            .from('wallet_notifications')
            .select()
            .eq('user_phone', _userPhone)
            .order('created_at', ascending: false);

        if (!mounted) return;
        setState(() {
          _walletId = wId;
          _balance = dbBalance;
          if (dbBarcode != null && dbBarcode.isNotEmpty) {
            _uniqueBarcode = dbBarcode;
          }
          if (dbPin != null && dbPin.isNotEmpty) {
            _pinHash = dbPin;
          }
          if (txRows.isNotEmpty) {
            _transactions
              ..clear()
              ..addAll(
                txRows.map((r) {
                  final typeAr = r['type'] == 'deposit' ? 'إيداع' : 'سحب';
                  final amt = double.tryParse(r['amount'].toString()) ?? 0;
                  final note = r['note']?.toString() ?? '';
                  return '$typeAr بقيمة ${amt.toStringAsFixed(2)} ج.م${note.isNotEmpty ? " - $note" : ""}';
                }),
              );
          }
          if (noteRows.isNotEmpty) {
            _notifications
              ..clear()
              ..addAll(noteRows.map((n) => n['message']?.toString() ?? ''));
          }
        });
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<bool> _confirmPin() async {
    if (_pinHash == null) {
      final ctrl = TextEditingController();
      bool saved = false;
      await showDialog(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تعيين رقم سري (4 أرقام)'),
            content: TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'أدخل 4 أرقام',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  final pin = ctrl.text.trim();
                  if (RegExp(r'^\d{4}$').hasMatch(pin)) {
                    final hashed = _hashPin(pin);
                    _pinHash = hashed;
                    saved = true;
                    try {
                      await Supabase.instance.client
                          .from('wallets')
                          .update({'pin_hash': hashed})
                          .eq('user_phone', _userPhone);
                    } catch (_) {}
                    if (ctx.mounted) Navigator.pop(ctx);
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      );
      if (!saved) return false;
    }

    final checkCtrl = TextEditingController();
    bool ok = false;
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الرقم السري (4 أرقام)'),
          content: TextField(
            controller: checkCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'الرقم السري',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                if (_hashPin(checkCtrl.text.trim()) == _pinHash) {
                  ok = true;
                  Navigator.pop(ctx);
                } else {
                  _showMsg('الرقم السري غير صحيح');
                }
              },
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );
    return ok;
  }

  Future<void> _executeOperation({required bool isDeposit}) async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) {
      _showMsg('أدخل مبلغاً صحيحاً أكبر من صفر');
      return;
    }
    if (!isDeposit && amount > _balance) {
      _showMsg('الرصيد الحالي غير كافٍ');
      return;
    }

    final verified = await _confirmPin();
    if (!verified) return;

    final nextBalance = isDeposit ? _balance + amount : _balance - amount;
    final opText = isDeposit ? 'إيداع' : 'سحب';
    final txSummary = '$opText بقيمة ${amount.toStringAsFixed(2)} ج.م';
    final msgText =
        'رسالة لحساب $_userPhone: تمت عملية $opText بقيمة ${amount.toStringAsFixed(2)} ج.م. الرصيد الحالي: ${nextBalance.toStringAsFixed(2)} ج.م (${_formatNow(DateTime.now())})';

    setState(() {
      _balance = nextBalance;
      _transactions.insert(0, txSummary);
      _notifications.insert(0, msgText);
      _amountCtrl.clear();
    });

    try {
      final client = Supabase.instance.client;
      String? wId = _walletId;
      if (wId == null) {
        final created = await client
            .from('wallets')
            .insert({
              'user_phone': _userPhone,
              'balance': nextBalance,
              'account_barcode': _uniqueBarcode,
            })
            .select()
            .single();
        wId = created['id'].toString();
        _walletId = wId;
      } else {
        await client
            .from('wallets')
            .update({
              'balance': nextBalance,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', wId);
      }

      await client.from('wallet_transactions').insert({
        'wallet_id': wId,
        'type': isDeposit ? 'deposit' : 'withdraw',
        'amount': amount,
        'note': 'عملية $opText عبر تطبيق EG MASR',
      });

      await client.from('wallet_notifications').insert({
        'user_phone': _userPhone,
        'title': 'تأكيد $opText في المحفظة',
        'message': msgText,
      });

      _showMsg('تم تنفيذ عملية الـ$opText وحفظها في Supabase');
    } catch (e) {
      _showMsg('تم التحديث محلياً وتعذر الحفظ السحابي: $e');
    }
  }

  Widget _buildChatTab() {
    final activeThread = _threads.firstWhere((t) => t.id == _selectedThreadId);
    final hasBlockedMember = activeThread.memberIds.any((m) => _blockedUsers.contains(m));
    final currentMessages = _messages.where((m) => m.threadId == _selectedThreadId).toList();
    final textCtrl = TextEditingController();

    void sendMessage(ChatMessageModel msg) {
      if (hasBlockedMember) {
        _showMsg('لا يمكن إرسال رسائل لمستخدم محظور');
        return;
      }
      final thread = _threads.firstWhere((t) => t.id == msg.threadId);
      setState(() {
        _messages.add(msg);
        thread.lastMessageAt = msg.createdAt;
        switch (msg.kind) {
          case ChatMessageKind.text:
            thread.lastMessagePreview = msg.textOrCaption ?? 'رسالة نصية';
            break;
          case ChatMessageKind.image:
            thread.lastMessagePreview = 'صورة: ${msg.textOrCaption ?? ''}';
            break;
          case ChatMessageKind.file:
            thread.lastMessagePreview = 'ملف: ${msg.fileName ?? 'مستند'}';
            break;
          case ChatMessageKind.video:
            thread.lastMessagePreview = 'فيديو (${msg.videoDuration?.inMinutes ?? 1} د)';
            break;
          case ChatMessageKind.location:
            thread.lastMessagePreview =
                'موقع: (${msg.latitude?.toStringAsFixed(4)}, ${msg.longitude?.toStringAsFixed(4)})';
            break;
          case ChatMessageKind.voiceNote:
            thread.lastMessagePreview = 'ريكورد (${msg.voiceDuration?.inSeconds ?? 15} ث)';
            break;
        }
      });
    }

    void openNewChatOrGroupDialog() {
      bool isGroup = false;
      ChatContactSource source = ChatContactSource.friend;
      final groupTitleCtrl = TextEditingController();
      String selectedTarget = _friends.first;

      showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setD) {
            final pool = source == ChatContactSource.friend ? _friends : _phoneContacts;
            if (!pool.contains(selectedTarget) && pool.isNotEmpty) {
              selectedTarget = pool.first;
            }
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: const Text('بدء شات أو جروب جديد'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SwitchListTile(
                        title: const Text('إنشاء جروب'),
                        value: isGroup,
                        onChanged: (v) => setD(() => isGroup = v),
                      ),
                      DropdownButtonFormField<ChatContactSource>(
                        value: source,
                        decoration: const InputDecoration(
                          labelText: 'المصدر',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: ChatContactSource.friend,
                            child: Text('الأصدقاء'),
                          ),
                          DropdownMenuItem(
                            value: ChatContactSource.phoneContact,
                            child: Text('جهات الاتصال'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setD(() => source = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      if (isGroup)
                        TextField(
                          controller: groupTitleCtrl,
                          decoration: const InputDecoration(
                            labelText: 'اسم الجروب',
                            border: OutlineInputBorder(),
                          ),
                        )
                      else
                        DropdownButtonFormField<String>(
                          value: selectedTarget,
                          decoration: const InputDecoration(
                            labelText: 'اختر الشخص',
                            border: OutlineInputBorder(),
                          ),
                          items: pool
                              .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setD(() => selectedTarget = v);
                          },
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                  ElevatedButton(
                    onPressed: () {
                      final id = 't_${DateTime.now().millisecondsSinceEpoch}';
                      final title = isGroup
                          ? (groupTitleCtrl.text.trim().isEmpty
                              ? 'جروب جديد'
                              : groupTitleCtrl.text.trim())
                          : selectedTarget;
                      setState(() {
                        _threads.insert(
                          0,
                          ChatThreadModel(
                            id: id,
                            title: title,
                            isGroup: isGroup,
                            sourceType: source,
                            memberIds: [selectedTarget],
                            lastMessagePreview: 'تم فتح المحادثة',
                            lastMessageAt: DateTime.now(),
                          ),
                        );
                        _selectedThreadId = id;
                      });
                      Navigator.pop(ctx);
                    },
                    child: const Text('إنشاء'),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }

    void openVideoPickerDialog() {
      final minsCtrl = TextEditingController(text: '5');
      showDialog(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('إرسال فيديو (الحد الأقصى 3 ساعات)'),
            content: TextField(
              controller: minsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'مدة الفيديو بالدقائق (مثال: 5 أو 120)',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () {
                  final mins = int.tryParse(minsCtrl.text.trim()) ?? 0;
                  final dur = Duration(minutes: mins);
                  if (!ChatMessageModel.isVideoDurationAllowed(dur)) {
                    _showMsg('مسموح بفيديو بحد أقصى 3 ساعات (180 دقيقة) فقط');
                    return;
                  }
                  sendMessage(
                    ChatMessageModel(
                      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                      threadId: _selectedThreadId,
                      senderId: _userName,
                      kind: ChatMessageKind.video,
                      textOrCaption: 'فيديو مرفق',
                      videoDuration: dur,
                      createdAt: DateTime.now(),
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: const Text('إرسال الفيديو'),
              ),
            ],
          ),
        ),
      );
    }

    void openForwardDialog(ChatMessageModel original) {
      String targetThreadId = _threads.first.id;
      showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setD) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('تحويل الرسالة إلى'),
              content: DropdownButtonFormField<String>(
                value: targetThreadId,
                items: _threads
                    .map((t) => DropdownMenuItem(value: t.id, child: Text(t.title)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setD(() => targetThreadId = v);
                },
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                ElevatedButton(
                  onPressed: () {
                    sendMessage(
                      ChatMessageModel(
                        id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                        threadId: targetThreadId,
                        senderId: _userName,
                        kind: original.kind,
                        textOrCaption: original.textOrCaption,
                        fileName: original.fileName,
                        videoDuration: original.videoDuration,
                        voiceDuration: original.voiceDuration,
                        latitude: original.latitude,
                        longitude: original.longitude,
                        isForwarded: true,
                        forwardedFromLabel: original.senderId,
                        createdAt: DateTime.now(),
                      ),
                    );
                    Navigator.pop(ctx);
                    _showMsg('تم تحويل الرسالة بنجاح');
                  },
                  child: const Text('تحويل'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 82,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(8),
            children: [
              ActionChip(
                avatar: const Icon(Icons.add_comment, color: primaryGreen),
                label: const Text('شات / جروب'),
                onPressed: openNewChatOrGroupDialog,
              ),
              const SizedBox(width: 8),
              ..._threads.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text('${t.isGroup ? "جروب: " : ""}${t.title}'),
                    selected: t.id == _selectedThreadId,
                    onSelected: (_) => setState(() => _selectedThreadId = t.id),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasBlockedMember)
          Container(
            width: double.infinity,
            color: const Color(0xFFFFEBEE),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: const Text(
              'أحد أطراف هذه المحادثة محظور؛ الإرسال معطّل.',
              style: TextStyle(color: Colors.red, fontSize: 12),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: currentMessages.length,
            itemBuilder: (ctx, i) {
              final m = currentMessages[i];
              final isMe = m.senderId == _userName;
              String bodyText = m.textOrCaption ?? '';
              if (m.kind == ChatMessageKind.image) {
                bodyText = 'صورة: ${m.textOrCaption ?? "مرفق صورة"}';
              } else if (m.kind == ChatMessageKind.file) {
                bodyText = 'ملف: ${m.fileName ?? "مستند.pdf"}';
              } else if (m.kind == ChatMessageKind.video) {
                bodyText = 'فيديو (${m.videoDuration?.inMinutes ?? 0} دقيقة - بحد أقصى 3 ساعات)';
              } else if (m.kind == ChatMessageKind.location) {
                bodyText =
                    'موقع جغرافي: (${m.latitude?.toStringAsFixed(4)}, ${m.longitude?.toStringAsFixed(4)})';
              } else if (m.kind == ChatMessageKind.voiceNote) {
                bodyText = 'ريكورد صوتي (${m.voiceDuration?.inSeconds ?? 12} ثانية)';
              }

              return Align(
                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                child: Card(
                  color: isMe ? const Color(0xFFDFF5EC) : Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (m.isForwarded)
                          const Text(
                            'رسالة محوّلة',
                            style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
                          ),
                        Text(bodyText),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _formatNow(m.createdAt),
                              style: const TextStyle(fontSize: 10, color: Colors.grey),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => openForwardDialog(m),
                              child: const Row(
                                children: [
                                  Icon(Icons.shortcut, size: 15, color: primaryGreen),
                                  SizedBox(width: 2),
                                  Text(
                                    'تحويل',
                                    style: TextStyle(fontSize: 11, color: primaryGreen),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'إرسال صورة',
                icon: const Icon(Icons.image, color: primaryGreen),
                onPressed: () => sendMessage(
                  ChatMessageModel(
                    id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                    threadId: _selectedThreadId,
                    senderId: _userName,
                    kind: ChatMessageKind.image,
                    textOrCaption: 'صورة مرسلة',
                    createdAt: DateTime.now(),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إرسال ملف',
                icon: const Icon(Icons.attach_file, color: primaryGreen),
                onPressed: () => sendMessage(
                  ChatMessageModel(
                    id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                    threadId: _selectedThreadId,
                    senderId: _userName,
                    kind: ChatMessageKind.file,
                    fileName: 'تقرير_EG_MASR.pdf',
                    createdAt: DateTime.now(),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إرسال فيديو (حتى 3 ساعات)',
                icon: const Icon(Icons.videocam, color: primaryGreen),
                onPressed: openVideoPickerDialog,
              ),
              IconButton(
                tooltip: 'إرسال موقع',
                icon: const Icon(Icons.location_on, color: primaryGreen),
                onPressed: () => sendMessage(
                  ChatMessageModel(
                    id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                    threadId: _selectedThreadId,
                    senderId: _userName,
                    kind: ChatMessageKind.location,
                    latitude: 30.0566,
                    longitude: 31.7917,
                    createdAt: DateTime.now(),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'إرسال ريكورد',
                icon: const Icon(Icons.mic, color: primaryGreen),
                onPressed: () => sendMessage(
                  ChatMessageModel(
                    id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                    threadId: _selectedThreadId,
                    senderId: _userName,
                    kind: ChatMessageKind.voiceNote,
                    voiceDuration: const Duration(seconds: 18),
                    createdAt: DateTime.now(),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: textCtrl,
                  decoration: const InputDecoration(
                    hintText: 'اكتب رسالة...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: primaryGreen),
                icon: const Icon(Icons.send, color: Colors.white),
                onPressed: () {
                  final txt = textCtrl.text.trim();
                  if (txt.isEmpty) return;
                  sendMessage(
                    ChatMessageModel(
                      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
                      threadId: _selectedThreadId,
                      senderId: _userName,
                      kind: ChatMessageKind.text,
                      textOrCaption: txt,
                      createdAt: DateTime.now(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFeedAndFriendsTab() {
    final postCtrl = TextEditingController();
    final minsCtrl = TextEditingController(text: '2');
    String selectedMedia = 'بوست';
    final friendCtrl = TextEditingController();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('نشر في الموجز', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedMedia,
                  items: const [
                    DropdownMenuItem(value: 'بوست', child: Text('بوست نصي')),
                    DropdownMenuItem(value: 'صورة', child: Text('صورة')),
                    DropdownMenuItem(
                      value: 'فيديو (حتى 3 دقائق)',
                      child: Text('فيديو (الحد الأقصى 3 دقائق)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) selectedMedia = v;
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: postCtrl,
                  decoration: const InputDecoration(
                    hintText: 'ماذا يدور في بالك؟',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: minsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'مدة الفيديو بالدقائق (للفيديو فقط - بحد أقصى 3 دقائق)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final content = postCtrl.text.trim();
                    if (content.isEmpty) return;
                    int mins = 0;
                    if (selectedMedia.startsWith('فيديو')) {
                      mins = int.tryParse(minsCtrl.text.trim()) ?? 0;
                      if (!FeedPostItem.isFeedVideoAllowed(mins)) {
                        _showMsg('مسموح بفيديو في الموجز بحد أقصى 3 دقائق فقط');
                        return;
                      }
                    }
                    setState(() {
                      _feedPosts.insert(
                        0,
                        FeedPostItem(
                          id: 'p_${DateTime.now().millisecondsSinceEpoch}',
                          author: _userName,
                          mediaType: selectedMedia,
                          content: content,
                          videoMinutes: mins,
                        ),
                      );
                    });
                    _showMsg('تم النشر في الموجز');
                  },
                  child: const Text('نشر'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الأصدقاء والحظر', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: friendCtrl,
                        decoration: const InputDecoration(
                          hintText: 'اسم صديق لإضافته',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final name = friendCtrl.text.trim();
                        if (name.isEmpty) return;
                        setState(() {
                          if (!_friends.contains(name)) _friends.add(name);
                          _blockedUsers.remove(name);
                        });
                        _showMsg('تمت إضافة $name');
                      },
                      child: const Text('إضافة'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._friends.map(
                  (f) => ListTile(
                    dense: true,
                    title: Text(f),
                    trailing: TextButton(
                      onPressed: () {
                        setState(() {
                          _friends.remove(f);
                          if (!_blockedUsers.contains(f)) _blockedUsers.add(f);
                        });
                        _showMsg('تم حظر $f');
                      },
                      child: const Text('حظر', style: TextStyle(color: Colors.red)),
                    ),
                  ),
                ),
                if (_blockedUsers.isNotEmpty)
                  Text(
                    'المحظورون: ${_blockedUsers.join("، ")}',
                    style: const TextStyle(fontSize: 12, color: Colors.red),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ..._feedPosts.map(
          (p) => Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.videoMinutes > 0
                        ? '${p.author} • ${p.mediaType} (${p.videoMinutes} د)'
                        : '${p.author} • ${p.mediaType}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(p.content),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      TextButton.icon(
                        onPressed: () => setState(() => p.likes++),
                        icon: const Icon(Icons.thumb_up_alt_outlined),
                        label: Text('لايك (${p.likes})'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          final cCtrl = TextEditingController();
                          showDialog(
                            context: context,
                            builder: (ctx) => Directionality(
                              textDirection: TextDirection.rtl,
                              child: AlertDialog(
                                title: const Text('إضافة كومنت'),
                                content: TextField(controller: cCtrl),
                                actions: [
                                  ElevatedButton(
                                    onPressed: () {
                                      if (cCtrl.text.trim().isNotEmpty) {
                                        setState(() => p.comments.add(cCtrl.text.trim()));
                                      }
                                      Navigator.pop(ctx);
                                    },
                                    child: const Text('إرسال'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.comment_outlined),
                        label: Text('كومنت (${p.comments.length})'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setState(() => p.shares++);
                          _showMsg('تمت مشاركة المنشور');
                        },
                        icon: const Icon(Icons.share_outlined),
                        label: Text('مشاركة (${p.shares})'),
                      ),
                    ],
                  ),
                  if (p.comments.isNotEmpty)
                    ...p.comments.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('• $c', style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWalletTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: primaryGreen,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('رصيد محفظة EG MASR', style: TextStyle(color: Colors.white70)),
                  IconButton(
                    onPressed: _isSyncing ? null : _loadWalletFromSupabase,
                    icon: const Icon(Icons.sync, color: Colors.white),
                    tooltip: 'مزامنة من قاعدة البيانات',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${_balance.toStringAsFixed(2)} ج.م',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(
                'الباركود الفريد للحساب: $_uniqueBarcode',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'أدخل المبلغ بالجنيه المصري',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _executeOperation(isDeposit: true),
                      child: const Text('إيداع'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _executeOperation(isDeposit: false),
                      child: const Text('سحب'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('رسائل صاحب الحساب:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        ..._notifications.map(
          (n) => Card(
            color: const Color(0xFFE9F5F0),
            child: ListTile(leading: const Icon(Icons.message), title: Text(n)),
          ),
        ),
        const SizedBox(height: 12),
        const Text('سجل العمليات:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        if (_transactions.isEmpty)
          const Card(child: ListTile(title: Text('لا توجد عمليات مسجلة بعد')))
        else
          ..._transactions.map(
            (t) => Card(child: ListTile(leading: const Icon(Icons.receipt_long), title: Text(t))),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildChatTab(),
      _buildFeedAndFriendsTab(),
      _buildWalletTab(),
      const Center(child: Text('الشركات وتتبع الباص - المرحلة القادمة')),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: tabs[_selectedIndex],
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _selectedIndex,
          selectedItemColor: primaryGreen,
          onTap: (i) => setState(() => _selectedIndex = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'الشات'),
            BottomNavigationBarItem(icon: Icon(Icons.dynamic_feed), label: 'الموجز'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة'),
            BottomNavigationBarItem(icon: Icon(Icons.business_center), label: 'الشركات'),
          ],
        ),
      ),
    );
  }
}
