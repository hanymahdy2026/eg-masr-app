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
  runApp(const EgMasrSuperApp());
}

class EgMasrSuperApp extends StatelessWidget {
  const EgMasrSuperApp({super.key});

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

enum CompanyApprovalStatus { pending, approved }

enum ChatContactSource { friend, phoneContact }

enum ChatMessageKind { text, image, file, video, location, voiceNote }

class PersonalAppPermissions {
  bool photosAccess;
  bool contactsAccess;
  bool linksAccess;
  bool locationAccess;

  PersonalAppPermissions({
    this.photosAccess = false,
    this.contactsAccess = false,
    this.linksAccess = true,
    this.locationAccess = false,
  });
}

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

class CompanyAccountItem {
  final String id;
  final String companyName;
  final String address;
  final String taxNumber;
  final String managerName;
  final String contactPhone;
  CompanyApprovalStatus status;

  CompanyAccountItem({
    required this.id,
    required this.companyName,
    required this.address,
    required this.taxNumber,
    required this.managerName,
    required this.contactPhone,
    this.status = CompanyApprovalStatus.pending,
  });
}

class BusStationStop {
  final String name;
  final String scheduledTime;
  DateTime? arrivedAt;

  BusStationStop({
    required this.name,
    required this.scheduledTime,
    this.arrivedAt,
  });
}

class BusLineItem {
  final String id;
  final String orgName;
  final bool isSchool;
  final String origin;
  final String destination;
  final String trackerDeviceLabel;
  final List<BusStationStop> stations;
  DateTime? finalArrivalAt;

  BusLineItem({
    required this.id,
    required this.orgName,
    required this.isSchool,
    required this.origin,
    required this.destination,
    required this.trackerDeviceLabel,
    required this.stations,
    this.finalArrivalAt,
  });
}

class EgMasrHomeScreen extends StatefulWidget {
  const EgMasrHomeScreen({super.key});

  @override
  State<EgMasrHomeScreen> createState() => _EgMasrHomeScreenState();
}

class _EgMasrHomeScreenState extends State<EgMasrHomeScreen> {
  static const Color primaryGreen = Color(0xFF006A4E);
  int _currentIndex = 0;

  final String _userName = 'هاني مهدي';
  final String _userPhone = '01012055498';
  final String _userEmail = 'h27n4y200@gmail.com';
  late String _uniqueAccountBarcode;
  final PersonalAppPermissions _permissions = PersonalAppPermissions();

  final List<String> _friends = ['أحمد حسن', 'سارة محمود', 'كريم طارق'];
  final List<String> _phoneContacts = ['01063470854', '01122334455', '01298765432'];
  final List<String> _blockedUsers = [];

  String? _walletId;
  double _walletBalance = 1250.00;
  String? _pinHash;
  bool _isSyncing = false;
  final List<String> _linkedWallets = ['فودافون كاش - 01012055498'];
  final List<String> _linkedCards = ['ميزة •••• 4821'];
  final List<String> _walletMessages = [
    'مرحبًا بك في محفظة EG MASR. باركود حسابك الفريد جاهز للدفع.',
  ];
  final List<String> _walletTransactions = [];

  late final List<ChatThreadModel> _threads;
  late String _selectedThreadId;
  final List<ChatMessageModel> _messages = [];

  final List<FeedPostItem> _feedPosts = [
    FeedPostItem(
      id: 'p1',
      author: 'هاني مهدي',
      mediaType: 'بوست',
      content: 'إطلاق نسخة EG MASR الموحدة للتواصل، الخدمات، الحجوزات، والتتبع.',
      likes: 12,
      shares: 3,
      comments: ['بالتوفيق يا بطل!'],
    ),
  ];

  final List<CompanyAccountItem> _companies = [
    CompanyAccountItem(
      id: 'c1',
      companyName: 'شركة النيل للنقل والخدمات',
      address: 'العاشر من رمضان - المنطقة الصناعية',
      taxNumber: '745-892-110',
      managerName: 'محمود سعيد',
      contactPhone: '01001122334',
      status: CompanyApprovalStatus.approved,
    ),
  ];

  final List<BusLineItem> _busLines = [
    BusLineItem(
      id: 'b1',
      orgName: 'باص شركة النيل / مدرسة المستقبل',
      isSchool: true,
      origin: 'محطة الانطلاق الرئيسية',
      destination: 'مقر الشركة / المدرسة',
      trackerDeviceLabel: 'هاتف متواجد بالباص + GPS لحظي',
      stations: [
        BusStationStop(name: 'المحطة 1: المجاورة الأولى', scheduledTime: '07:30 ص'),
        BusStationStop(name: 'المحطة 2: الأردنية', scheduledTime: '07:50 ص'),
        BusStationStop(name: 'المحطة 3: ميدان الكفراوي', scheduledTime: '08:10 ص'),
      ],
    ),
  ];

  final List<String> _adminAndOrgAlerts = [];

  @override
  void initState() {
    super.initState();
    _uniqueAccountBarcode = _generateUniqueBarcode(_userPhone);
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
    _syncWalletWithSupabase();
  }

  Future<void> _syncWalletWithSupabase() async {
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
              'balance': _walletBalance,
              'account_barcode': _uniqueAccountBarcode,
            })
            .select()
            .single();
      }

      final wId = wallet['id']?.toString();
      final dbBalance = double.tryParse(wallet['balance'].toString()) ?? _walletBalance;
      final dbPin = wallet['pin_hash']?.toString();
      final dbBarcode = wallet['account_barcode']?.toString();

      if (wId != null) {
        final txs = await client
            .from('wallet_transactions')
            .select()
            .eq('wallet_id', wId)
            .order('created_at', ascending: false);

        final notes = await client
            .from('wallet_notifications')
            .select()
            .eq('user_phone', _userPhone)
            .order('created_at', ascending: false);

        if (!mounted) return;
        setState(() {
          _walletId = wId;
          _walletBalance = dbBalance;
          if (dbBarcode != null && dbBarcode.isNotEmpty) {
            _uniqueAccountBarcode = dbBarcode;
          }
          if (dbPin != null && dbPin.isNotEmpty) {
            _pinHash = dbPin;
          }
          if (txs.isNotEmpty) {
            _walletTransactions
              ..clear()
              ..addAll(
                txs.map((row) {
                  final t = row['type'] == 'deposit' ? 'إيداع' : 'سحب';
                  final amt = double.tryParse(row['amount'].toString()) ?? 0;
                  final note = row['note']?.toString() ?? '';
                  return '$t بقيمة ${amt.toStringAsFixed(2)} ج.م${note.isNotEmpty ? " - $note" : ""}';
                }),
              );
          }
          if (notes.isNotEmpty) {
            _walletMessages
              ..clear()
              ..addAll(notes.map((n) => n['message']?.toString() ?? ''));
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

  String _generateUniqueBarcode(String phone) {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    final rand = Random.secure().nextInt(900000) + 100000;
    return 'EGM-$clean-$rand';
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

  String _formatDateTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}/${dt.month}/${dt.day} - $h:$m';
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: primaryGreen),
    );
  }

  Future<bool> _verifyPin() async {
    if (_pinHash == null) {
      final ctrl = TextEditingController();
      bool saved = false;
      await showDialog(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تعيين رقم سري للمحفظة (4 أرقام)'),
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
                  if (RegExp(r'^\d{4}$').hasMatch(ctrl.text.trim())) {
                    final hashed = _hashPin(ctrl.text.trim());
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
                  _showSnack('الرقم السري غير صحيح');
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

  Widget _buildChatTab() {
    final activeThread = _threads.firstWhere((t) => t.id == _selectedThreadId);
    final hasBlockedMember = activeThread.memberIds.any((m) => _blockedUsers.contains(m));
    final currentMessages = _messages.where((m) => m.threadId == _selectedThreadId).toList();
    final textCtrl = TextEditingController();

    void sendMessage(ChatMessageModel msg) {
      if (hasBlockedMember) {
        _showSnack('لا يمكن إرسال رسائل لمستخدم محظور');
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
                          DropdownMenuItem(value: ChatContactSource.friend, child: Text('الأصدقاء')),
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
                    _showSnack('مسموح بفيديو بحد أقصى 3 ساعات (180 دقيقة) فقط');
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
                    _showSnack('تم تحويل الرسالة بنجاح');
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
                              _formatDateTime(m.createdAt),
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

  Widget _buildFeedTab() {
    final postCtrl = TextEditingController();
    final minsCtrl = TextEditingController(text: '2');
    String selectedMedia = 'بوست';
    final friendCtrl = TextEditingController();

    return ListView(
      padding: const EdgeInsets.all(12),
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
                        _showSnack('مسموح بفيديو في الموجز بحد أقصى 3 دقائق فقط');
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
                    _showSnack('تم النشر في الموجز');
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
                        _showSnack('تم حظر $f');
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
                          _showSnack('تمت مشاركة المنشور');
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

  Widget _buildWalletAndServicesTab() {
    final amountCtrl = TextEditingController();
    String walletProvider = 'فودافون كاش';
    final walletPhoneCtrl = TextEditingController();
    String cardBrand = 'ميزة';
    final cardNumCtrl = TextEditingController();

    Future<void> runWalletOp(bool isDeposit) async {
      final amt = double.tryParse(amountCtrl.text.trim());
      if (amt == null || amt <= 0) {
        _showSnack('أدخل مبلغاً صحيحاً');
        return;
      }
      if (!isDeposit && amt > _walletBalance) {
        _showSnack('الرصيد غير كافٍ');
        return;
      }
      final ok = await _verifyPin();
      if (!ok) return;

      final op = isDeposit ? 'إيداع' : 'سحب';
      final txLabel = '$op بقيمة ${amt.toStringAsFixed(2)} ج.م';
      final nextBal = isDeposit ? _walletBalance + amt : _walletBalance - amt;
      final msgText =
          'رسالة لحساب $_userPhone: تمت عملية $op بقيمة ${amt.toStringAsFixed(2)} ج.م. الرصيد: ${nextBal.toStringAsFixed(2)} ج.م (${_formatDateTime(DateTime.now())})';

      setState(() {
        _walletBalance = nextBal;
        _walletTransactions.insert(0, txLabel);
        _walletMessages.insert(0, msgText);
      });

      try {
        final client = Supabase.instance.client;
        String? wId = _walletId;
        if (wId == null) {
          final created = await client
              .from('wallets')
              .insert({
                'user_phone': _userPhone,
                'balance': nextBal,
                'account_barcode': _uniqueAccountBarcode,
              })
              .select()
              .single();
          wId = created['id'].toString();
          _walletId = wId;
        } else {
          await client
              .from('wallets')
              .update({'balance': nextBal, 'updated_at': DateTime.now().toIso8601String()})
              .eq('id', wId);
        }

        await client.from('wallet_transactions').insert({
          'wallet_id': wId,
          'type': isDeposit ? 'deposit' : 'withdraw',
          'amount': amt,
          'note': 'عملية $op عبر محفظة EG MASR',
        });

        await client.from('wallet_notifications').insert({
          'user_phone': _userPhone,
          'title': 'تأكيد $op في المحفظة',
          'message': msgText,
        });
      } catch (_) {}

      _showSnack('تمت العملية وحُفظت في قاعدة البيانات');
    }

    return ListView(
      padding: const EdgeInsets.all(12),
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
                    onPressed: _isSyncing ? null : _syncWalletWithSupabase,
                    icon: const Icon(Icons.sync, color: Colors.white),
                  ),
                ],
              ),
              Text(
                '${_walletBalance.toStringAsFixed(2)} ج.م',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              SelectableText(
                'الباركود الفريد للحساب: $_uniqueAccountBarcode',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'المبلغ (ج.م)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => runWalletOp(true),
                      child: const Text('إيداع'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => runWalletOp(false),
                      child: const Text('سحب'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'إضافة محفظة إلكترونية وكارت بنكي',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: walletProvider,
                  items: const [
                    DropdownMenuItem(value: 'فودافون كاش', child: Text('فودافون كاش')),
                    DropdownMenuItem(value: 'اتصالات كاش', child: Text('اتصالات كاش')),
                    DropdownMenuItem(value: 'أورانج كاش', child: Text('أورانج كاش')),
                  ],
                  onChanged: (v) {
                    if (v != null) walletProvider = v;
                  },
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: walletPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          hintText: 'رقم المحفظة',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        if (walletPhoneCtrl.text.trim().length < 11) return;
                        setState(() {
                          _linkedWallets.add('$walletProvider - ${walletPhoneCtrl.text.trim()}');
                        });
                        _showSnack('تمت إضافة المحفظة');
                      },
                      child: const Text('إضافة'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: cardBrand,
                  items: const [
                    DropdownMenuItem(value: 'ميزة', child: Text('ميزة')),
                    DropdownMenuItem(value: 'Visa', child: Text('Visa')),
                    DropdownMenuItem(value: 'Mastercard', child: Text('Mastercard')),
                  ],
                  onChanged: (v) {
                    if (v != null) cardBrand = v;
                  },
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cardNumCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'رقم الكارت البنكي',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final digits = cardNumCtrl.text.replaceAll(RegExp(r'\D'), '');
                        if (digits.length < 4) return;
                        final last4 = digits.substring(digits.length - 4);
                        setState(() {
                          _linkedCards.add('$cardBrand •••• $last4');
                        });
                        _showSnack('تمت إضافة الكارت البنكي');
                      },
                      child: const Text('حفظ الكارت'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('المحافظ: ${_linkedWallets.join(" | ")}', style: const TextStyle(fontSize: 12)),
                Text('الكروت: ${_linkedCards.join(" | ")}', style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'حجوزات وفواتير وخدمات حكومية',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final place in [
                      'فندق النيل (عرض 20%)',
                      'مطعم الشرق (عرض وجبة)',
                      'كافيه القاهرة (عرض صباحي)',
                      'حجز طيران',
                    ])
                      OutlinedButton(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => Directionality(
                              textDirection: TextDirection.rtl,
                              child: AlertDialog(
                                title: Text('معاينة: $place'),
                                content: const Text(
                                  'صفحة معاينة داخل التطبيق تعرض التفاصيل والعروض المتاحة وإمكانية تأكيد الحجز مباشرة.',
                                ),
                                actions: [
                                  ElevatedButton(
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _showSnack('تم تأكيد الحجز لـ $place');
                                    },
                                    child: const Text('تأكيد الحجز'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                        child: Text('معاينة $place'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final bill in [
                      'إنترنت',
                      'كهرباء',
                      'مياه',
                      'غاز',
                      'منصة مصر الرقمية',
                      'الشهر العقاري',
                    ])
                      ElevatedButton(
                        onPressed: () => _showSnack('تم فتح خدمة: $bill'),
                        child: Text(bill),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'خدمة التوصيل: موتسيكل، ملاكي، ربع نقل، جامبو',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: () => _showSnack('طلب موتسيكل فوري'),
                      child: const Text('موتسيكل (فوري)'),
                    ),
                    ElevatedButton(
                      onPressed: () => _showSnack('طلب ملاكي فوري'),
                      child: const Text('ملاكي (فوري)'),
                    ),
                    OutlinedButton(
                      onPressed: () => _showSnack('طلب ربع نقل (باتفاق)'),
                      child: const Text('ربع نقل (باتفاق)'),
                    ),
                    OutlinedButton(
                      onPressed: () => _showSnack('طلب جامبو (باتفاق)'),
                      child: const Text('جامبو (باتفاق)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text('رسائل صاحب الحساب وسجل المعاملات:', style: TextStyle(fontWeight: FontWeight.bold)),
        ..._walletMessages.map(
          (m) => Card(
            color: const Color(0xFFE9F5F0),
            child: ListTile(leading: const Icon(Icons.message), title: Text(m)),
          ),
        ),
        ..._walletTransactions.map(
          (t) => Card(child: ListTile(leading: const Icon(Icons.receipt_long), title: Text(t))),
        ),
      ],
    );
  }

  Widget _buildCompaniesBusAndAccountTab() {
    final nameCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final taxCtrl = TextEditingController();
    final mgrCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'تسجيل حساب شركة (بانتظار موافقة الأدمن)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'اسم الشركة', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: addrCtrl,
                  decoration: const InputDecoration(labelText: 'العنوان', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: taxCtrl,
                  decoration: const InputDecoration(labelText: 'الرقم الضريبي', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: mgrCtrl,
                  decoration: const InputDecoration(labelText: 'المسؤول من الشركة', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'رقم التواصل', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    if (nameCtrl.text.trim().isEmpty || taxCtrl.text.trim().isEmpty) return;
                    setState(() {
                      _companies.add(
                        CompanyAccountItem(
                          id: 'c_${DateTime.now().millisecondsSinceEpoch}',
                          companyName: nameCtrl.text.trim(),
                          address: addrCtrl.text.trim(),
                          taxNumber: taxCtrl.text.trim(),
                          managerName: mgrCtrl.text.trim(),
                          contactPhone: phoneCtrl.text.trim(),
                          status: CompanyApprovalStatus.pending,
                        ),
                      );
                    });
                    _showSnack('تم إرسال طلب تسجيل الشركة؛ بانتظار موافقة الأدمن');
                  },
                  child: const Text('إرسال طلب تسجيل الشركة'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ..._companies.map(
          (c) {
            final approved = c.status == CompanyApprovalStatus.approved;
            return Card(
              child: ListTile(
                title: Text('${c.companyName} (${approved ? "معتمدة" : "بانتظار موافقة الأدمن"})'),
                subtitle: Text(
                  'العنوان: ${c.address} | الضريبي: ${c.taxNumber} | المسؤول: ${c.managerName}',
                ),
                trailing: approved
                    ? const Icon(Icons.verified, color: primaryGreen)
                    : ElevatedButton(
                        onPressed: () {
                          setState(() => c.status = CompanyApprovalStatus.approved);
                          _showSnack('تمت موافقة الأدمن وتفعيل خدمات الشركة وتتبع الباص');
                        },
                        child: const Text('موافقة الأدمن'),
                      ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        const Text(
          'خدمة تتبع الباص (للشركات والمدارس):',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        ..._busLines.map(
          (b) => Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.orgName, style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('الانطلاق: ${b.origin} - الوصول: ${b.destination}'),
                  Text('وسيلة التتبع: ${b.trackerDeviceLabel}'),
                  const Divider(),
                  ...b.stations.map(
                    (st) => ListTile(
                      dense: true,
                      title: Text('${st.name} (الموعد: ${st.scheduledTime})'),
                      subtitle: Text(
                        st.arrivedAt == null
                            ? 'لم يصل بعد'
                            : 'وصل في: ${_formatDateTime(st.arrivedAt!)}',
                      ),
                      trailing: st.arrivedAt == null
                          ? ElevatedButton(
                              onPressed: () {
                                final now = DateTime.now();
                                setState(() {
                                  st.arrivedAt = now;
                                  _adminAndOrgAlerts.insert(
                                    0,
                                    'إشعار لحظي: وصول الباص إلى (${st.name}) بتاريخ ${_formatDateTime(now)}',
                                  );
                                });
                                _showSnack('وصل إشعار وصول الباص إلى ${st.name}');
                              },
                              child: const Text('تأكيد وصول المحطة'),
                            )
                          : const Icon(Icons.check_circle, color: primaryGreen),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      final now = DateTime.now();
                      setState(() {
                        b.finalArrivalAt = now;
                        _adminAndOrgAlerts.insert(
                          0,
                          'تم الوصول إلى (${b.destination}) بتاريخ ${_formatDateTime(now)}',
                        );
                      });
                      _showSnack('تم الوصول إلى نقطة الوصول (${_formatDateTime(now)})');
                    },
                    icon: const Icon(Icons.flag),
                    label: Text(
                      b.finalArrivalAt == null
                          ? 'تسجيل الوصول النهائي'
                          : 'تم الوصول: ${_formatDateTime(b.finalArrivalAt!)}',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_adminAndOrgAlerts.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('إشعارات المحطات والوصول:', style: TextStyle(fontWeight: FontWeight.bold)),
          ..._adminAndOrgAlerts.map(
            (a) => Card(
              color: const Color(0xFFE9F5F0),
              child: ListTile(leading: const Icon(Icons.notifications_active), title: Text(a)),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'الحساب الشخصي (هاتف / Gmail) وصلاحيات الوصول',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text('الاسم: $_userName | الهاتف: $_userPhone | Gmail: $_userEmail'),
                SwitchListTile(
                  title: const Text('صلاحية الوصول للصور'),
                  value: _permissions.photosAccess,
                  onChanged: (v) => setState(() => _permissions.photosAccess = v),
                ),
                SwitchListTile(
                  title: const Text('صلاحية الوصول لأرقام الهاتف وجهات الاتصال'),
                  value: _permissions.contactsAccess,
                  onChanged: (v) => setState(() => _permissions.contactsAccess = v),
                ),
                SwitchListTile(
                  title: const Text('صلاحية فتح والوصول للروابط (لينكات)'),
                  value: _permissions.linksAccess,
                  onChanged: (v) => setState(() => _permissions.linksAccess = v),
                ),
                SwitchListTile(
                  title: const Text('صلاحية الوصول للموقع الجغرافي'),
                  value: _permissions.locationAccess,
                  onChanged: (v) => setState(() => _permissions.locationAccess = v),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildChatTab(),
      _buildFeedTab(),
      _buildWalletAndServicesTab(),
      _buildCompaniesBusAndAccountTab(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: tabs[_currentIndex],
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _currentIndex,
          selectedItemColor: primaryGreen,
          onTap: (i) => setState(() => _currentIndex = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'الشات'),
            BottomNavigationBarItem(icon: Icon(Icons.dynamic_feed), label: 'الموجز'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة'),
            BottomNavigationBarItem(icon: Icon(Icons.business_center), label: 'الشركات والحساب'),
          ],
        ),
      ),
    );
  }
}
