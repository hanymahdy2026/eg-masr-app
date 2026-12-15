import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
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
  runApp(const EgMasrLiveApp());
}

class EgMasrLiveApp extends StatelessWidget {
  const EgMasrLiveApp({super.key});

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

class EgMasrHomeScreen extends StatefulWidget {
  const EgMasrHomeScreen({super.key});

  @override
  State<EgMasrHomeScreen> createState() => _EgMasrHomeScreenState();
}

class _EgMasrHomeScreenState extends State<EgMasrHomeScreen> {
  static const Color primaryGreen = Color(0xFF006A4E);
  int _tabIndex = 0;

  final String _userName = 'هاني مهدي';
  final String _userPhone = '01012055498';
  late String _barcode;
  String? _walletId;
  double _balance = 1250.00;
  String? _pinHash;
  bool _loadingWallet = false;
  bool _loadingPosts = false;
  bool _loadingBookings = false;

  final List<String> _threads = ['عام EG MASR', 'أحمد حسن', 'جروب الرحلات'];
  String _activeThread = 'عام EG MASR';
  final List> _chatMessages = [];
  RealtimeChannel? _chatChannel;

  final List> _posts = [];
  final Map<String, List<String>> _postComments = {};

  final List> _bookings = [];
  final List<String> _walletHistory = [];

  @override
  void initState() {
    super.initState();
    _barcode = _makeBarcode(_userPhone);
    _loadAllFromSupabase();
    _subscribeRealtimeChat();
  }

  @override
  void dispose() {
    if (_chatChannel != null) {
      Supabase.instance.client.removeChannel(_chatChannel!);
    }
    super.dispose();
  }

  String _makeBarcode(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final code = Random.secure().nextInt(900000) + 100000;
    return 'EGM-$digits-$code';
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

  void _notify(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: primaryGreen),
    );
  }

  Future<void> _loadAllFromSupabase() async {
    await Future.wait([
      _loadWallet(),
      _loadChatMessages(),
      _loadPosts(),
      _loadBookings(),
    ]);
  }

  Future<void> _loadWallet() async {
    setState(() => _loadingWallet = true);
    try {
      final client = Supabase.instance.client;
      var w = await client
          .from('wallets')
          .select()
          .eq('user_phone', _userPhone)
          .maybeSingle();

      if (w == null) {
        w = await client
            .from('wallets')
            .insert({
              'user_phone': _userPhone,
              'balance': _balance,
              'account_barcode': _barcode,
            })
            .select()
            .single();
      }

      final wId = w['id']?.toString();
      final dbBal = double.tryParse(w['balance'].toString()) ?? _balance;
      final dbPin = w['pin_hash']?.toString();
      final dbCode = w['account_barcode']?.toString();

      List<String> loadedTx = [];
      if (wId != null) {
        final txRows = await client
            .from('wallet_transactions')
            .select()
            .eq('wallet_id', wId)
            .order('created_at', ascending: false);
        loadedTx = txRows.map((r) {
          final amt = double.tryParse(r['amount'].toString()) ?? 0;
          final note = r['note']?.toString() ?? '';
          return '${r['type']} • ${amt.toStringAsFixed(2)} ج.م${note.isNotEmpty ? " - $note" : ""}';
        }).toList();
      }

      if (!mounted) return;
      setState(() {
        _walletId = wId;
        _balance = dbBal;
        if (dbCode != null && dbCode.isNotEmpty) _barcode = dbCode;
        if (dbPin != null && dbPin.isNotEmpty) _pinHash = dbPin;
        _walletHistory
          ..clear()
          ..addAll(loadedTx);
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingWallet = false);
    }
  }

  Future<void> _loadChatMessages() async {
    try {
      final rows = await Supabase.instance.client
          .from('chat_messages')
          .select()
          .eq('thread_id', _activeThread)
          .order('created_at', ascending: true);
      if (!mounted) return;
      setState(() {
        _chatMessages
          ..clear()
          ..addAll(List>.from(rows));
      });
    } catch (_) {}
  }

  void _subscribeRealtimeChat() {
    final client = Supabase.instance.client;
    _chatChannel = client
        .channel('public:chat_messages')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          callback: (payload) {
            final rec = payload.newRecord;
            if (rec['thread_id']?.toString() == _activeThread && mounted) {
              setState(() {
                final exists = _chatMessages.any(
                  (m) => m['id']?.toString() == rec['id']?.toString(),
                );
                if (!exists) _chatMessages.add(rec);
              });
            }
          },
        )
        .subscribe();
  }

  Future<void> _sendChatText(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    try {
      final inserted = await Supabase.instance.client
          .from('chat_messages')
          .insert({
            'thread_id': _activeThread,
            'sender_phone': _userPhone,
            'sender_name': _userName,
            'message_type': 'text',
            'content': clean,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        final exists = _chatMessages.any(
          (m) => m['id']?.toString() == inserted['id']?.toString(),
        );
        if (!exists) _chatMessages.add(inserted);
      });
    } catch (e) {
      _notify('تعذر إرسال الرسالة: $e');
    }
  }

  Future<void> _loadPosts() async {
    setState(() => _loadingPosts = true);
    try {
      final rows = await Supabase.instance.client
          .from('posts')
          .select()
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(List>.from(rows));
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingPosts = false);
    }
  }

  Future<String?> _uploadSampleMediaToStorage(String mediaType) async {
    try {
      final ext = mediaType == 'video' ? 'mp4' : 'txt';
      final path = 'posts/${DateTime.now().millisecondsSinceEpoch}.$ext';
      final bytes = Uint8List.fromList(
        utf8.encode('EG MASR $mediaType attachment uploaded at ${DateTime.now().toIso8601String()}'),
      );
      await Supabase.instance.client.storage.from('media').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: mediaType == 'video' ? 'video/mp4' : 'text/plain',
              upsert: true,
            ),
          );
      return Supabase.instance.client.storage.from('media').getPublicUrl(path);
    } catch (_) {
      return null;
    }
  }

  Future<void> _createPost({
    required String mediaType,
    required String content,
    int durationSeconds = 0,
  }) async {
    final clean = content.trim();
    if (clean.isEmpty) return;
    if (mediaType == 'video' && (durationSeconds <= 0 || durationSeconds > 180)) {
      _notify('مدة فيديو الموجز يجب أن تكون بين ثانية و3 دقائق (180 ثانية)');
      return;
    }

    String? mediaUrl;
    if (mediaType == 'image' || mediaType == 'video') {
      mediaUrl = await _uploadSampleMediaToStorage(mediaType);
    }

    try {
      final row = await Supabase.instance.client
          .from('posts')
          .insert({
            'author_phone': _userPhone,
            'author_name': _userName,
            'media_type': mediaType,
            'content': clean,
            'media_url': mediaUrl,
            'duration_seconds': durationSeconds,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() => _posts.insert(0, row));
      _notify('تم نشر المحتوى بنجاح');
    } catch (e) {
      _notify('تعذر النشر: $e');
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> post) async {
    final id = post['id'];
    final nextLikes = ((post['likes_count'] as int?) ?? 0) + 1;
    try {
      await Supabase.instance.client
          .from('posts')
          .update({'likes_count': nextLikes})
          .eq('id', id);
      if (!mounted) return;
      setState(() => post['likes_count'] = nextLikes);
    } catch (_) {}
  }

  Future<void> _addComment(String postId, String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    try {
      await Supabase.instance.client.from('post_comments').insert({
        'post_id': postId,
        'author_name': _userName,
        'comment_text': clean,
      });
      if (!mounted) return;
      setState(() {
        _postComments.putIfAbsent(postId, () => []).add(clean);
      });
      _notify('تم إضافة التعليق');
    } catch (e) {
      _notify('تعذر إضافة التعليق: $e');
    }
  }

  Future<void> _loadBookings() async {
    setState(() => _loadingBookings = true);
    try {
      final rows = await Supabase.instance.client
          .from('bookings')
          .select()
          .eq('user_phone', _userPhone)
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _bookings
          ..clear()
          ..addAll(List>.from(rows));
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingBookings = false);
    }
  }

  Future<void> _createBooking({
    required String category,
    required String venueName,
    required String dateStr,
    required int guests,
  }) async {
    try {
      final row = await Supabase.instance.client
          .from('bookings')
          .insert({
            'user_phone': _userPhone,
            'category': category,
            'venue_name': venueName,
            'booking_date': dateStr,
            'guests_count': guests,
            'status': 'confirmed',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() => _bookings.insert(0, row));
      _notify('تم تأكيد الحجز وحفظه في قاعدة البيانات');
    } catch (e) {
      _notify('تعذر تأكيد الحجز: $e');
    }
  }

  Future<bool> _ensurePinVerified() async {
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
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  if (RegExp(r'^\d{4}$').hasMatch(ctrl.text.trim())) {
                    final h = _hashPin(ctrl.text.trim());
                    _pinHash = h;
                    saved = true;
                    try {
                      await Supabase.instance.client
                          .from('wallets')
                          .update({'pin_hash': h})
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
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                if (_hashPin(checkCtrl.text.trim()) == _pinHash) {
                  ok = true;
                  Navigator.pop(ctx);
                } else {
                  _notify('الرقم السري غير صحيح');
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

  Future<void> _transferFunds({
    required String receiverPhone,
    required double amount,
  }) async {
    final cleanReceiver = receiverPhone.trim();
    if (cleanReceiver.isEmpty || amount <= 0) {
      _notify('أدخل رقم المستلم ومبلغاً صحيحاً');
      return;
    }
    final ok = await _ensurePinVerified();
    if (!ok) return;

    try {
      final res = await Supabase.instance.client.rpc(
        'transfer_wallet_balance',
        params: {
          'p_sender_phone': _userPhone,
          'p_receiver_phone': cleanReceiver,
          'p_amount': amount,
          'p_note': 'تحويل عبر EG MASR',
        },
      );
      if (res is Map && res['ok'] == true) {
        await _loadWallet();
        _notify('تم تحويل ${amount.toStringAsFixed(2)} ج.م إلى $cleanReceiver بنجاح');
      } else {
        _notify(res is Map ? (res['error']?.toString() ?? 'تعذر التحويل') : 'تعذر التحويل');
      }
    } catch (e) {
      _notify('خطأ أثناء تنفيذ التحويل: $e');
    }
  }

  Widget _buildChatTab() {
    final msgCtrl = TextEditingController();
    return Column(
      children: [
        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            children: _threads
                .map(
                  (th) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(th),
                      selected: _activeThread == th,
                      onSelected: (_) {
                        setState(() => _activeThread = th);
                        _loadChatMessages();
                      },
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _chatMessages.length,
            itemBuilder: (_, i) {
              final m = _chatMessages[i];
              final mine = m['sender_phone']?.toString() == _userPhone;
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Card(
                  color: mine ? const Color(0xFFDFF5EC) : Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m['sender_name']?.toString() ?? 'مستخدم',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(m['content']?.toString() ?? ''),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: msgCtrl,
                  decoration: const InputDecoration(
                    hintText: 'اكتب رسالتك في الشات...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: primaryGreen),
                onPressed: () {
                  _sendChatText(msgCtrl.text);
                  msgCtrl.clear();
                },
                icon: const Icon(Icons.send, color: Colors.white),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFeedTab() {
    final postCtrl = TextEditingController();
    final secCtrl = TextEditingController(text: '90');
    String mediaType = 'text';

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('نشر منشور أو صورة أو فيديو (حتى 3 دقائق)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: mediaType,
                  items: const [
                    DropdownMenuItem(value: 'text', child: Text('بوست نصي')),
                    DropdownMenuItem(value: 'image', child: Text('صورة')),
                    DropdownMenuItem(value: 'video', child: Text('فيديو (بحد أقصى 180 ثانية)')),
                  ],
                  onChanged: (v) {
                    if (v != null) mediaType = v;
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: postCtrl,
                  decoration: const InputDecoration(
                    hintText: 'اكتب المحتوى...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: secCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'مدة الفيديو بالثواني (للفيديو فقط)',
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
                    final secs = int.tryParse(secCtrl.text.trim()) ?? 0;
                    _createPost(
                      mediaType: mediaType,
                      content: postCtrl.text,
                      durationSeconds: secs,
                    );
                    postCtrl.clear();
                  },
                  child: const Text('نشر الآن'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_loadingPosts)
          const Center(child: CircularProgressIndicator())
        else
          ..._posts.map((p) {
            final pId = p['id']?.toString() ?? '';
            final comments = _postComments[pId] ?? const [];
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p['author_name'] ?? _userName} • ${p['media_type'] ?? 'text'}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(p['content']?.toString() ?? ''),
                    if (p['media_url'] != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'مرفق: ${p['media_url']}',
                        style: const TextStyle(fontSize: 11, color: primaryGreen),
                      ),
                    ],
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => _toggleLike(p),
                          icon: const Icon(Icons.thumb_up_alt_outlined),
                          label: Text('إعجاب (${p['likes_count'] ?? 0})'),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            final cCtrl = TextEditingController();
                            showDialog(
                              context: context,
                              builder: (ctx) => Directionality(
                                textDirection: TextDirection.rtl,
                                child: AlertDialog(
                                  title: const Text('إضافة تعليق'),
                                  content: TextField(controller: cCtrl),
                                  actions: [
                                    ElevatedButton(
                                      onPressed: () {
                                        _addComment(pId, cCtrl.text);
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
                          label: Text('تعليق (${comments.length})'),
                        ),
                      ],
                    ),
                    ...comments.map((c) => Text('• $c', style: const TextStyle(fontSize: 12))),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildBookingsAndWalletTab() {
    final receiverCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final venueCtrl = TextEditingController(text: 'فندق النيل');
    final dateCtrl = TextEditingController(text: '2026-12-20');
    final guestsCtrl = TextEditingController(text: '2');
    String category = 'hotel';

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: primaryGreen, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('رصيد المحفظة وتحويل الرصيد', style: TextStyle(color: Colors.white70)),
                  IconButton(
                    onPressed: _loadingWallet ? null : _loadWallet,
                    icon: const Icon(Icons.refresh, color: Colors.white),
                  ),
                ],
              ),
              Text(
                '${_balance.toStringAsFixed(2)} ج.م',
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
              ),
              SelectableText(
                'الباركود الفريد: $_barcode',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: receiverCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'رقم هاتف المستلم (مثال: 01063470854)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'مبلغ التحويل بالجنيه المصري',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                  _transferFunds(receiverPhone: receiverCtrl.text, amount: amt);
                },
                child: const Text('تنفيذ تحويل الرصيد'),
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
                const Text('حجز فندق أو كافيه أو مطعم', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: category,
                  items: const [
                    DropdownMenuItem(value: 'hotel', child: Text('فندق')),
                    DropdownMenuItem(value: 'cafe', child: Text('كافيه')),
                    DropdownMenuItem(value: 'restaurant', child: Text('مطعم')),
                    DropdownMenuItem(value: 'flight', child: Text('طيران')),
                  ],
                  onChanged: (v) {
                    if (v != null) category = v;
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: venueCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم الفندق أو الكافيه',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'تاريخ الحجز',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: guestsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'عدد الأفراد / الغرف',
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
                    final g = int.tryParse(guestsCtrl.text.trim()) ?? 1;
                    _createBooking(
                      category: category,
                      venueName: venueCtrl.text.trim(),
                      dateStr: dateCtrl.text.trim(),
                      guests: g,
                    );
                  },
                  child: const Text('تأكيد الحجز'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_loadingBookings)
          const Center(child: CircularProgressIndicator())
        else
          ..._bookings.map(
            (b) => Card(
              child: ListTile(
                leading: const Icon(Icons.hotel, color: primaryGreen),
                title: Text('${b['venue_name']} (${b['category']})'),
                subtitle: Text('التاريخ: ${b['booking_date']} • العدد: ${b['guests_count']}'),
                trailing: Text(b['status']?.toString() ?? 'confirmed'),
              ),
            ),
          ),
        const SizedBox(height: 10),
        const Text('سجل حركات المحفظة:', style: TextStyle(fontWeight: FontWeight.bold)),
        ..._walletHistory.map((h) => Card(child: ListTile(title: Text(h)))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildChatTab(),
      _buildFeedTab(),
      _buildBookingsAndWalletTab(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: tabs[_tabIndex],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _tabIndex,
          selectedItemColor: primaryGreen,
          onTap: (i) => setState(() => _tabIndex = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'الشات'),
            BottomNavigationBarItem(icon: Icon(Icons.dynamic_feed), label: 'الموجز'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة والحجز'),
          ],
        ),
      ),
    );
  }
}
