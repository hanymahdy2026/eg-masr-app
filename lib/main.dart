import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String kSupabaseUrl = 'https://bdbdimphbrsezftindck.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_Zik6vfMWUdxgdws1wrshjg_GeiJiqcq';
const String kAdminControllerPhone = '01012055498';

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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1877F2)),
        scaffoldBackgroundColor: const Color(0xFFF0F2F5),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        useMaterial3: true,
      ),
      home: const EgMasrMainScreen(),
    );
  }
}

class EgMasrMainScreen extends StatefulWidget {
  const EgMasrMainScreen({super.key});

  @override
  State<EgMasrMainScreen> createState() => _EgMasrMainScreenState();
}

class _EgMasrMainScreenState extends State<EgMasrMainScreen> {
  static const Color _fbBlue = Color(0xFF1877F2);
  static const Color _green = Color(0xFF006A4E);

  String _lang = 'ar';
  bool get _isAr => _lang == 'ar';
  String _t(String ar, String en) => _isAr ? ar : en;

  // الصفحة الأولى دائماً هي الموجز (0)
  int _tab = 0;
  // أقسام داخل صفحة الموجز: feed / videos / friends / alerts / settings
  String _feedSection = 'feed';

  final String _userName = 'Hany Mahdy';
  final String _userPhone = '01012055498';
  String _bankAccount = 'EG3800030000101205549801';
  late String _uniqueQrCode;
  String? _walletId;
  double _balance = 1500.00;
  final String _walletPin = '1234';

  // الموجز والمنشورات
  final TextEditingController _postCtrl = TextEditingController();
  final TextEditingController _postMediaCtrl = TextEditingController();
  String _postType = 'text';
  final List<dynamic> _posts = [];
  final List<String> _likedIds = [];
  final List<String> _savedIds = [];
  final List<String> _notifications = [];

  // الأصدقاء والحظر والبلاغات للمتحكم
  final TextEditingController _friendNameCtrl = TextEditingController();
  final TextEditingController _friendPhoneCtrl = TextEditingController();
  final List<dynamic> _relations = [];
  final List<dynamic> _adminReports = [];

  // الشات الشخصي والجروب
  final TextEditingController _roomTitleCtrl = TextEditingController();
  final TextEditingController _roomMembersCtrl = TextEditingController();
  final TextEditingController _chatMsgCtrl = TextEditingController();
  String _roomType = 'direct';
  final List<dynamic> _rooms = [];
  String? _activeRoomId;
  final List<dynamic> _messages = [];
  Timer? _chatPollTimer;

  // الباركود الفريد والتحويل الفوري (باركود / هاتف / حساب بنكي)
  final TextEditingController _scanOrTargetCtrl = TextEditingController();
  final TextEditingController _transferAmtCtrl = TextEditingController(text: '100');
  String _transferMode = 'qr'; // qr / phone / bank
  final List<dynamic> _transactions = [];

  // اطلب مشوار (موتسيكل وملاكي بسعر أوبر التقريبي، وربع نقل وجامبو بالاتفاق)
  String _rideType = 'motorcycle';
  final TextEditingController _pickupCtrl = TextEditingController();
  final TextEditingController _dropoffCtrl = TextEditingController();
  final TextEditingController _kmCtrl = TextEditingController(text: '10');
  final TextEditingController _agreedPriceCtrl = TextEditingController(text: '350');
  final List<dynamic> _rides = [];

  // حجز الفنادق والمطاعم والكافيهات المنسق
  String _venueCatFilter = 'all';
  final List<dynamic> _venues = [
    {
      'id': 'h1',
      'category': 'hotel',
      'name_ar': 'فندق النيل بلازا',
      'name_en': 'Nile Plaza Hotel',
      'offer_ar': 'خصم 20% + إفطار مجاني',
      'offer_en': '20% off + free breakfast',
      'price': 1200.0,
    },
    {
      'id': 'r1',
      'category': 'restaurant',
      'name_ar': 'مطعم ليالي الشرق',
      'name_en': 'Layali Al Sharq',
      'offer_ar': 'جلسات عائلية + ضيافة ترحيبية',
      'offer_en': 'Family seating + welcome hospitality',
      'price': 550.0,
    },
    {
      'id': 'c1',
      'category': 'cafe',
      'name_ar': 'كافيه روف العاشر',
      'name_en': '10th Roof Cafe',
      'offer_ar': 'ركن هادئ للعمل + مشروبات مختصة',
      'offer_en': 'Quiet work corner + specialty drinks',
      'price': 240.0,
    },
  ];
  final List<dynamic> _bookings = [];

  @override
  void initState() {
    super.initState();
    _uniqueQrCode = _buildUniqueAccountCode(_userPhone);
    _notifications.add(_t('مرحباً بك في موجز EG MASR الرئيسي', 'Welcome to EG MASR main feed'));
    _syncEverything();
    _chatPollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_activeRoomId != null && mounted) {
        _loadMessages(_activeRoomId!);
      }
    });
  }

  @override
  void dispose() {
    _chatPollTimer?.cancel();
    _postCtrl.dispose();
    _postMediaCtrl.dispose();
    _friendNameCtrl.dispose();
    _friendPhoneCtrl.dispose();
    _roomTitleCtrl.dispose();
    _roomMembersCtrl.dispose();
    _chatMsgCtrl.dispose();
    _scanOrTargetCtrl.dispose();
    _transferAmtCtrl.dispose();
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    _kmCtrl.dispose();
    _agreedPriceCtrl.dispose();
    super.dispose();
  }

  String _buildUniqueAccountCode(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final tail = digits.length >= 6 ? digits.substring(digits.length - 6) : digits;
    final code = Random.secure().nextInt(899999) + 100000;
    return 'EGM-QR-$tail-$code';
  }

  List<dynamic> _asList(dynamic raw) {
    if (raw is List) return List<dynamic>.from(raw);
    return [];
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: _fbBlue),
    );
  }

  bool _isBlocked(String phone) {
    final p = phone.trim();
    if (p.isEmpty) return false;
    for (final r in _relations) {
      if (r['target_phone']?.toString().trim() == p && r['relation_status']?.toString() == 'blocked') {
        return true;
      }
    }
    return false;
  }

  bool _isFriend(String phone) {
    final p = phone.trim();
    if (p.isEmpty) return false;
    for (final r in _relations) {
      if (r['target_phone']?.toString().trim() == p && r['relation_status']?.toString() == 'friend') {
        return true;
      }
    }
    return false;
  }

  Future<void> _syncEverything() async {
    await Future.wait([
      _loadWallet(),
      _loadPosts(),
      _loadRelations(),
      _loadReports(),
      _loadRooms(),
      _loadRides(),
      _loadBookings(),
    ]);
  }

  Future<void> _loadWallet() async {
    try {
      final db = Supabase.instance.client;
      var w = await db.from('wallets').select().eq('user_phone', _userPhone).maybeSingle();
      if (w == null) {
        w = await db
            .from('wallets')
            .insert({
              'user_phone': _userPhone,
              'balance': _balance,
              'account_barcode': _uniqueQrCode,
              'unique_qr_code': _uniqueQrCode,
              'bank_account_no': _bankAccount,
            })
            .select()
            .single();
      }
      final wId = w['id']?.toString();
      List<dynamic> txs = [];
      if (wId != null) {
        final rawTx = await db.from('wallet_transactions').select().eq('wallet_id', wId).order('created_at', ascending: false);
        txs = _asList(rawTx);
      }
      if (!mounted) return;
      setState(() {
        _walletId = wId;
        _balance = double.tryParse(w!['balance'].toString()) ?? _balance;
        _uniqueQrCode = (w['unique_qr_code'] ?? w['account_barcode'] ?? _uniqueQrCode).toString();
        _bankAccount = (w['bank_account_no'] ?? _bankAccount).toString();
        _transactions
          ..clear()
          ..addAll(txs);
      });
    } catch (_) {}
  }

  Future<bool> _confirmPin(double amount) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(_t('تأكيد التحويل برمز PIN', 'Confirm Transfer PIN')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${_t("المبلغ", "Amount")}: ${amount.toStringAsFixed(2)} ${_t("ج.م", "EGP")}'),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _t('رمز PIN (الافتراضي 1234)', 'PIN (default 1234)'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t('إلغاء', 'Cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _fbBlue, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim() == _walletPin),
              child: Text(_t('تأكيد', 'Confirm')),
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  Future<void> _sendInstantTransfer() async {
    final target = _scanOrTargetCtrl.text.trim();
    final amt = double.tryParse(_transferAmtCtrl.text.trim()) ?? 0;
    if (target.isEmpty || amt <= 0) {
      _snack(_t('أدخل الباركود أو رقم الهاتف أو الحساب البنكي ومبلغاً صحيحاً', 'Enter QR/code, phone, or bank account and valid amount'));
      return;
    }
    if (amt > _balance) {
      _snack(_t('الرصيد الحالي غير كافٍ', 'Insufficient balance'));
      return;
    }
    final allowed = await _confirmPin(amt);
    if (!allowed) {
      _snack(_t('تم إلغاء التحويل أو رمز PIN غير صحيح', 'Cancelled or wrong PIN'));
      return;
    }

    final modeLabel = _transferMode == 'qr'
        ? _t('باركود/مسح فوري', 'QR/Instant Scan')
        : (_transferMode == 'phone' ? _t('رقم هاتف', 'Phone') : _t('حساب بنكي', 'Bank Account'));

    final newBal = _balance - amt;
    try {
      final db = Supabase.instance.client;
      if (_walletId != null) {
        await db.from('wallets').update({'balance': newBal}).eq('id', _walletId!);
        final tx = await db
            .from('wallet_transactions')
            .insert({
              'wallet_id': _walletId,
              'type': 'instant_transfer',
              'amount': amt,
              'note': '$modeLabel -> $target',
            })
            .select()
            .single();
        if (mounted) {
          setState(() {
            _balance = newBal;
            _transactions.insert(0, tx);
            _notifications.insert(0, '${_t("تحويل لحظي", "Instant transfer")}: $amt ${_t("ج.م", "EGP")} -> $target');
          });
        }
      } else if (mounted) {
        setState(() {
          _balance = newBal;
          _transactions.insert(0, {'type': 'instant_transfer', 'amount': amt, 'note': '$modeLabel -> $target'});
        });
      }
      _scanOrTargetCtrl.clear();
      _snack(_t('تم تحويل المبلغ في لحظتها بنجاح', 'Amount transferred instantly'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadPosts() async {
    try {
      final rows = await Supabase.instance.client.from('posts').select().order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _createPost() async {
    final txt = _postCtrl.text.trim();
    final media = _postMediaCtrl.text.trim();
    if (txt.isEmpty && media.isEmpty) {
      _snack(_t('اكتب منشوراً أو أضف رابط فيديو/صورة', 'Write a post or add video/image URL'));
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('posts')
          .insert({
            'author_phone': _userPhone,
            'author_name': _userName,
            'media_type': _postType,
            'content': txt.isEmpty ? _t('مشاركة وسائط', 'Media share') : txt,
            'media_url': media.isEmpty ? null : media,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _posts.insert(0, row);
        _postCtrl.clear();
        _postMediaCtrl.clear();
      });
      _snack(_t('تم نشر المنشور في الموجز', 'Published to feed'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadRelations() async {
    try {
      final rows = await Supabase.instance.client.from('friendships').select().eq('owner_phone', _userPhone).order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _relations
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _setRelation(String name, String phone, String status) async {
    final cleanPhone = phone.trim();
    if (cleanPhone.isEmpty) {
      _snack(_t('أدخل رقم الهاتف أولاً', 'Enter phone number first'));
      return;
    }
    final cleanName = name.trim().isEmpty ? cleanPhone : name.trim();
    try {
      final db = Supabase.instance.client;
      await db.from('friendships').delete().eq('owner_phone', _userPhone).eq('target_phone', cleanPhone);
      final row = await db
          .from('friendships')
          .insert({
            'owner_phone': _userPhone,
            'target_phone': cleanPhone,
            'target_name': cleanName,
            'relation_status': status,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _relations.removeWhere((item) => item['target_phone']?.toString() == cleanPhone);
        _relations.insert(0, row);
        _friendNameCtrl.clear();
        _friendPhoneCtrl.clear();
      });
      _snack(status == 'friend' ? _t('تمت إضافة الصديق', 'Friend added') : _t('تم حظر الحساب', 'Account blocked'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _reportToController(String reportedTarget) async {
    final reasonCtrl = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(_t('إبلاغ إلى متحكم التطبيق', 'Report to App Controller')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${_t("الجهة المبلغ عنها", "Reported")}: $reportedTarget'),
              const SizedBox(height: 8),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: _t('سبب البلاغ', 'Report reason'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_t('إلغاء', 'Cancel'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_t('إرسال البلاغ', 'Send Report')),
            ),
          ],
        ),
      ),
    );
    if (sent != true) return;
    final reason = reasonCtrl.text.trim().isEmpty ? _t('مخالفة محتوى أو سلوك', 'Policy or behavior report') : reasonCtrl.text.trim();
    try {
      final row = await Supabase.instance.client
          .from('admin_reports')
          .insert({
            'admin_phone': kAdminControllerPhone,
            'reporter_phone': _userPhone,
            'reported_target': reportedTarget,
            'reason': reason,
            'status': 'open',
          })
          .select()
          .single();
      if (mounted) {
        setState(() {
          _adminReports.insert(0, row);
          _notifications.insert(0, '${_t("تم إرسال بلاغ للمتحكم ضد", "Report sent to admin for")}: $reportedTarget');
        });
      }
      _snack(_t('تم إرسال البلاغ مباشرة إلى متحكم التطبيق', 'Report delivered to app controller'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadReports() async {
    try {
      final rows = await Supabase.instance.client.from('admin_reports').select().order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _adminReports
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _loadRooms() async {
    try {
      final rows = await Supabase.instance.client.from('chat_rooms').select().order('created_at', ascending: false);
      if (!mounted) return;
      final list = _asList(rows);
      String? chosen = _activeRoomId;
      if (chosen == null && list.isNotEmpty) {
        chosen = list.first['id']?.toString();
      }
      setState(() {
        _rooms
          ..clear()
          ..addAll(list);
        _activeRoomId = chosen;
      });
      if (chosen != null) {
        await _loadMessages(chosen);
      }
    } catch (_) {}
  }

  Future<void> _createChatRoom() async {
    final title = _roomTitleCtrl.text.trim();
    final members = _roomMembersCtrl.text.trim();
    if (title.isEmpty) {
      _snack(_t('أدخل اسم الشات أو الجروب', 'Enter chat or group name'));
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('chat_rooms')
          .insert({
            'room_type': _roomType,
            'title': title,
            'members': members.isEmpty ? _userPhone : '$_userPhone, $members',
          })
          .select()
          .single();
      final newId = row['id']?.toString();
      if (!mounted) return;
      setState(() {
        _rooms.insert(0, row);
        _activeRoomId = newId;
        _roomTitleCtrl.clear();
        _roomMembersCtrl.clear();
      });
      if (newId != null) await _loadMessages(newId);
      _snack(_t('تم إنشاء المحادثة', 'Chat created'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadMessages(String roomId) async {
    try {
      final rows = await Supabase.instance.client
          .from('chat_messages')
          .select()
          .eq('room_id', roomId)
          .order('created_at', ascending: true);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _sendMessage() async {
    final body = _chatMsgCtrl.text.trim();
    if (_activeRoomId == null || body.isEmpty) return;
    try {
      final row = await Supabase.instance.client
          .from('chat_messages')
          .insert({
            'room_id': _activeRoomId,
            'sender_phone': _userPhone,
            'sender_name': _userName,
            'body': body,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _messages.add(row);
        _chatMsgCtrl.clear();
      });
    } catch (e) {
      _snack('$e');
    }
  }

  // تسعير أوبر التقريبي للموتسيكل والملاكي، والربع نقل والجامبو بالاتفاق
  String _rideFareSummary() {
    if (_rideType == 'quarter_truck' || _rideType == 'jumbo') {
      final agreed = double.tryParse(_agreedPriceCtrl.text.trim()) ?? 0;
      return '${_t("التسعير: بالاتفاق", "Pricing: By Agreement")} (${agreed > 0 ? "${agreed.toStringAsFixed(0)} ${_t("ج.م", "EGP")}" : _t("حدد السعر المتفق عليه", "Set agreed price")})';
    }
    final km = double.tryParse(_kmCtrl.text.trim()) ?? 10;
    final safeKm = km <= 0 ? 5 : km;
    final fare = _rideType == 'motorcycle' ? (12.0 + safeKm * 3.2) : (22.0 + safeKm * 6.5);
    return '${_t("تقدير المشوار (أسلوب أوبر)", "Estimated Uber-style fare")}: ${fare.toStringAsFixed(0)} ${_t("ج.م", "EGP")}';
  }

  Future<void> _loadRides() async {
    try {
      final rows = await Supabase.instance.client.from('rides').select().order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _rides
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _orderTrip() async {
    final pick = _pickupCtrl.text.trim();
    final drop = _dropoffCtrl.text.trim();
    if (pick.isEmpty || drop.isEmpty) {
      _snack(_t('أدخل نقطة الانطلاق والوجهة', 'Enter pickup and dropoff'));
      return;
    }
    final isAgreement = _rideType == 'quarter_truck' || _rideType == 'jumbo';
    final km = double.tryParse(_kmCtrl.text.trim()) ?? 10;
    final fareText = isAgreement
        ? '${_t("بالاتفاق", "By agreement")} (${_agreedPriceCtrl.text.trim().isEmpty ? "-" : _agreedPriceCtrl.text.trim()} ${_t("ج.م", "EGP")})'
        : '${(12.0 + km * (_rideType == 'motorcycle' ? 3.2 : 6.5)).toStringAsFixed(0)} ${_t("ج.م", "EGP")}';

    try {
      final row = await Supabase.instance.client
          .from('rides')
          .insert({
            'rider_phone': _userPhone,
            'ride_type': _rideType,
            'pickup_location': pick,
            'dropoff_location': drop,
            'status': 'searching ($fareText)',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _rides.insert(0, row);
        _pickupCtrl.clear();
        _dropoffCtrl.clear();
      });
      _snack(_t('تم تسجيل طلبك في «اطلب مشوار»', 'Trip requested in Order a Ride'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadBookings() async {
    try {
      final rows = await Supabase.instance.client.from('bookings').select().eq('user_phone', _userPhone).order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _bookings
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _bookVenue(dynamic v) async {
    final name = _t(v['name_ar'].toString(), v['name_en'].toString());
    final price = double.tryParse(v['price'].toString()) ?? 250.0;
    try {
      final row = await Supabase.instance.client
          .from('bookings')
          .insert({
            'user_phone': _userPhone,
            'category': v['category'],
            'venue_name': name,
            'booking_date': '2026-12-20',
            'guests_count': 2,
            'notes': '$price ${_t("ج.م", "EGP")}',
            'status': 'confirmed',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() => _bookings.insert(0, row));
      _snack('${_t("تم تأكيد حجز", "Booked")}: $name');
    } catch (e) {
      _snack('$e');
    }
  }

  Widget _buildFacebookLikeFeedTab() {
    final filteredPosts = <dynamic>[];
    for (final p in _posts) {
      final authorPhone = p['author_phone']?.toString() ?? '';
      if (_isBlocked(authorPhone)) continue;
      if (_feedSection == 'videos' && p['media_type']?.toString() != 'video') continue;
      filteredPosts.add(p);
    }

    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        // شريط أقسام بأسلوب فيسبوك: الموجز، الفيديوهات، الأصدقاء، الإشعارات، الإعدادات
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(_t('الموجز', 'Feed')),
                  selected: _feedSection == 'feed',
                  onSelected: (_) => setState(() => _feedSection = 'feed'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(_t('الفيديوهات', 'Videos')),
                  selected: _feedSection == 'videos',
                  onSelected: (_) => setState(() => _feedSection = 'videos'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text('${_t("الأصدقاء والحظر", "Friends & Block")} (${_relations.length})'),
                  selected: _feedSection == 'friends',
                  onSelected: (_) => setState(() => _feedSection = 'friends'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text('${_t("الإشعارات", "Notifications")} (${_notifications.length})'),
                  selected: _feedSection == 'alerts',
                  onSelected: (_) => setState(() => _feedSection = 'alerts'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(_t('الإعدادات', 'Settings')),
                  selected: _feedSection == 'settings',
                  onSelected: (_) => setState(() => _feedSection = 'settings'),
                ),
              ],
            ),
          ),
        ),
        if (_feedSection == 'friends') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_t('إدارة الأصدقاء والحظر', 'Manage Friends & Blocks'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _friendNameCtrl,
                    decoration: InputDecoration(labelText: _t('الاسم', 'Name'), border: const OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _friendPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: _t('رقم الهاتف', 'Phone'), border: const OutlineInputBorder(), isDense: true),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: _fbBlue, foregroundColor: Colors.white),
                          onPressed: () => _setRelation(_friendNameCtrl.text, _friendPhoneCtrl.text, 'friend'),
                          child: Text(_t('إضافة صديق', 'Add Friend')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _setRelation(_friendNameCtrl.text, _friendPhoneCtrl.text, 'blocked'),
                          child: Text(_t('حظر', 'Block')),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  ..._relations.map(
                    (r) => ListTile(
                      dense: true,
                      title: Text('${r['target_name']} • ${r['target_phone']}'),
                      subtitle: Text('${_t("الحالة", "Status")}: ${r['relation_status']}'),
                      trailing: TextButton(
                        onPressed: () => _reportToController('${r['target_name']} (${r['target_phone']})'),
                        child: Text(_t('إبلاغ', 'Report'), style: const TextStyle(color: Colors.red)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_adminReports.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_t('صندوق بلاغات المتحكم بالتطبيق', 'Controller Reports Inbox'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                    const SizedBox(height: 6),
                    ..._adminReports.map(
                      (rep) => ListTile(
                        dense: true,
                        title: Text('${_t("ضد", "Target")}: ${rep['reported_target']}'),
                        subtitle: Text('${rep['reason']} • ${_t("من", "By")}: ${rep['reporter_phone']}'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ] else if (_feedSection == 'alerts') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_t('الإشعارات', 'Notifications'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 6),
                  ..._notifications.map((n) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text('• $n'))),
                ],
              ),
            ),
          ),
        ] else if (_feedSection == 'settings') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_t('الإعدادات والباركود الفريد للحساب', 'Settings & Unique Account QR/Code'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 8),
                  Text('${_t("الاسم", "Name")}: $_userName'),
                  Text('${_t("الهاتف", "Phone")}: $_userPhone'),
                  SelectableText('${_t("الباركود الفريد", "Unique Code")}: $_uniqueQrCode', style: const TextStyle(fontWeight: FontWeight.bold, color: _fbBlue)),
                  SelectableText('${_t("الحساب البنكي", "Bank Account")}: $_bankAccount'),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () => setState(() => _lang = _isAr ? 'en' : 'ar'),
                    child: Text(_t('تبديل اللغة إلى English', 'Switch Language to Arabic')),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          // صندوق النشر أعلى الموجز مثل فيسبوك
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(backgroundColor: _fbBlue, child: Icon(Icons.person, color: Colors.white)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _postCtrl,
                          decoration: InputDecoration(
                            hintText: _t('بماذا تفكر يا هاني؟', "What's on your mind, Hany?"),
                            filled: true,
                            fillColor: const Color(0xFFF0F2F5),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _postType,
                          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                          items: [
                            DropdownMenuItem(value: 'text', child: Text(_t('نص', 'Text'))),
                            DropdownMenuItem(value: 'image', child: Text(_t('صورة', 'Photo'))),
                            DropdownMenuItem(value: 'video', child: Text(_t('فيديو', 'Video'))),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _postType = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _postMediaCtrl,
                          decoration: InputDecoration(
                            hintText: _t('رابط فيديو أو صورة (اختياري)', 'Video/photo URL (optional)'),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _fbBlue, foregroundColor: Colors.white),
                    onPressed: _createPost,
                    child: Text(_t('نشر', 'Post')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          ...filteredPosts.map((p) {
            final id = p['id']?.toString() ?? p.hashCode.toString();
            final authorName = p['author_name']?.toString() ?? _userName;
            final authorPhone = p['author_phone']?.toString() ?? _userPhone;
            final liked = _likedIds.contains(id);
            final saved = _savedIds.contains(id);
            final mediaUrl = p['media_url']?.toString();
            final mediaType = p['media_type']?.toString() ?? 'text';

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(radius: 18, backgroundColor: _fbBlue, child: Icon(Icons.person, color: Colors.white, size: 18)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(authorName, style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text('$authorPhone • $mediaType', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'friend') _setRelation(authorName, authorPhone, 'friend');
                            if (action == 'block') _setRelation(authorName, authorPhone, 'blocked');
                            if (action == 'report') _reportToController('$authorName ($authorPhone)');
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'friend', child: Text(_t('إضافة صديق', 'Add Friend'))),
                            PopupMenuItem(value: 'block', child: Text(_t('حظر', 'Block'))),
                            PopupMenuItem(value: 'report', child: Text(_t('إبلاغ للمتحكم', 'Report to Admin'))),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(p['content']?.toString() ?? ''),
                    if (mediaUrl != null && mediaUrl.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      if (mediaType == 'image')
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(mediaUrl, height: 190, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Text(mediaUrl)),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: const Color(0xFFF0F2F5), borderRadius: BorderRadius.circular(10)),
                          child: Row(
                            children: [
                              const Icon(Icons.play_circle_fill, color: _fbBlue, size: 28),
                              const SizedBox(width: 8),
                              Expanded(child: SelectableText(mediaUrl, style: const TextStyle(fontSize: 12))),
                            ],
                          ),
                        ),
                    ],
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              if (liked) {
                                _likedIds.remove(id);
                              } else {
                                _likedIds.add(id);
                              }
                            });
                          },
                          icon: Icon(liked ? Icons.thumb_up : Icons.thumb_up_alt_outlined, color: liked ? _fbBlue : Colors.grey),
                          label: Text(_t('إعجاب', 'Like')),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              if (saved) {
                                _savedIds.remove(id);
                              } else {
                                _savedIds.add(id);
                              }
                            });
                          },
                          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? _fbBlue : Colors.grey),
                          label: Text(_t('حفظ', 'Save')),
                        ),
                        TextButton.icon(
                          onPressed: () => _reportToController('$authorName - ${p["content"]}'),
                          icon: const Icon(Icons.flag_outlined, color: Colors.red),
                          label: Text(_t('إبلاغ', 'Report'), style: const TextStyle(color: Colors.red)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildChatTab() {
    return Column(
      children: [
        Card(
          margin: const EdgeInsets.all(10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_t('شات شخصي أو جروب سريع', 'Direct Chat or Group Chat'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _roomType,
                        decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                        items: [
                          DropdownMenuItem(value: 'direct', child: Text(_t('شات شخصي', 'Direct'))),
                          DropdownMenuItem(value: 'group', child: Text(_t('جروب', 'Group'))),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _roomType = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _roomTitleCtrl,
                        decoration: InputDecoration(
                          labelText: _t('اسم الشخص أو الجروب', 'Person or group name'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _roomMembersCtrl,
                        decoration: InputDecoration(
                          labelText: _t('أرقام الأعضاء (اختياري)', 'Members phones (optional)'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                      onPressed: _createChatRoom,
                      child: Text(_t('بدء', 'Start')),
                    ),
                  ],
                ),
                if (_rooms.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _rooms.map((rm) {
                        final rId = rm['id']?.toString();
                        final selected = rId == _activeRoomId;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('${rm['title']} (${rm['room_type']})'),
                            selected: selected,
                            onSelected: (_) {
                              if (rId != null) {
                                setState(() => _activeRoomId = rId);
                                _loadMessages(rId);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _messages.length,
            itemBuilder: (_, idx) {
              final m = _messages[idx];
              final isMe = m['sender_phone']?.toString() == _userPhone;
              return Align(
                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isMe ? _green : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m['sender_name']?.toString() ?? '',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isMe ? Colors.white70 : Colors.grey),
                      ),
                      Text(
                        m['body']?.toString() ?? '',
                        style: TextStyle(color: isMe ? Colors.white : Colors.black87),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatMsgCtrl,
                  decoration: InputDecoration(
                    hintText: _t('اكتب رسالة سريعة...', 'Type a fast message...'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                backgroundColor: _green,
                child: IconButton(
                  icon: const Icon(Icons.send, color: Colors.white, size: 18),
                  onPressed: _sendMessage,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWalletAndServicesTab() {
    final visibleVenues = <dynamic>[];
    for (final v in _venues) {
      if (_venueCatFilter == 'all' || v['category'] == _venueCatFilter) {
        visibleVenues.add(v);
      }
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // بطاقة الباركود الفريد والرصيد والتحويل الفوري
        Card(
          color: _green,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_t('الرصيد والباركود الفريد للحساب', 'Balance & Unique Account QR/Code'), style: const TextStyle(color: Colors.white70)),
                Text('${_balance.toStringAsFixed(2)} ${_t("ج.م", "EGP")}', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                SelectableText('${_t("باركود الحساب", "Account QR")}: $_uniqueQrCode', style: const TextStyle(color: Colors.white, fontSize: 12)),
                SelectableText('${_t("رقم الحساب البنكي", "Bank Account")}: $_bankAccount', style: const TextStyle(color: Colors.white70, fontSize: 12)),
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
                Text(_t('تحويل أموال فوري (باركود / رقم هاتف / حساب بنكي)', 'Instant Transfer (QR / Phone / Bank Account)'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _transferMode,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                  items: [
                    DropdownMenuItem(value: 'qr', child: Text(_t('باركود الحساب / مسح فوري (اختياري)', 'Account QR / Instant Scan (Optional)'))),
                    DropdownMenuItem(value: 'phone', child: Text(_t('رقم الهاتف', 'Phone Number'))),
                    DropdownMenuItem(value: 'bank', child: Text(_t('رقم الحساب البنكي', 'Bank Account Number'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _transferMode = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _scanOrTargetCtrl,
                  decoration: InputDecoration(
                    labelText: _transferMode == 'qr'
                        ? _t('ألصق أو أدخل باركود الحساب للوصول أو التحويل', 'Paste/enter account QR code to locate or transfer')
                        : (_transferMode == 'phone' ? _t('رقم هاتف المستلم', 'Recipient phone') : _t('رقم الحساب البنكي للمستلم', 'Recipient bank account')),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _transferAmtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: _t('المبلغ بالجنيه', 'Amount in EGP'), border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _sendInstantTransfer,
                  child: Text(_t('تحويل فوري الآن', 'Transfer Now')),
                ),
                if (_transactions.isNotEmpty) ...[
                  const Divider(height: 16),
                  ..._transactions.take(4).map((tx) => Text('• ${tx['type']} | ${tx['amount']} ${_t("ج.م", "EGP")} | ${tx['note'] ?? ""}')),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // قسم «اطلب مشوار»
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_t('اطلب مشوار', 'Order a Ride'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _green)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _rideType,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                  items: [
                    DropdownMenuItem(value: 'motorcycle', child: Text(_t('موتسيكل (تسعير قريب من أوبر)', 'Motorcycle (Uber-like fare)'))),
                    DropdownMenuItem(value: 'car', child: Text(_t('ملاكي (تسعير قريب من أوبر)', 'Car (Uber-like fare)'))),
                    DropdownMenuItem(value: 'quarter_truck', child: Text(_t('ربع نقل (بالاتفاق)', 'Quarter Truck (By Agreement)'))),
                    DropdownMenuItem(value: 'jumbo', child: Text(_t('جامبو (بالاتفاق)', 'Jumbo Truck (By Agreement)'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _rideType = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pickupCtrl,
                  decoration: InputDecoration(labelText: _t('نقطة الانطلاق', 'Pickup'), border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _dropoffCtrl,
                  decoration: InputDecoration(labelText: _t('الوجهة', 'Dropoff'), border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                if (_rideType == 'motorcycle' || _rideType == 'car')
                  TextField(
                    controller: _kmCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: _t('المسافة التقريبية (كم)', 'Distance (km)'), border: const OutlineInputBorder(), isDense: true),
                  )
                else
                  TextField(
                    controller: _agreedPriceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: _t('السعر المتفق عليه (ج.م)', 'Agreed price (EGP)'), border: const OutlineInputBorder(), isDense: true),
                  ),
                const SizedBox(height: 8),
                Text(_rideFareSummary(), style: const TextStyle(fontWeight: FontWeight.bold, color: _fbBlue)),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _orderTrip,
                  child: Text(_t('تأكيد طلب المشوار', 'Confirm Ride Request')),
                ),
                if (_rides.isNotEmpty) ...[
                  const Divider(height: 16),
                  ..._rides.take(4).map((r) => Text('• ${r['ride_type']}: ${r['pickup_location']} -> ${r['dropoff_location']} (${r['status']})')),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        // قسم حجز الفنادق والمطاعم والكافيهات المنسق
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_t('حجز الفنادق والمطاعم والكافيهات', 'Hotels, Restaurants & Cafes Booking'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _green)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _venueCatFilter,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                  items: [
                    DropdownMenuItem(value: 'all', child: Text(_t('الكل', 'All'))),
                    DropdownMenuItem(value: 'hotel', child: Text(_t('فنادق', 'Hotels'))),
                    DropdownMenuItem(value: 'restaurant', child: Text(_t('مطاعم', 'Restaurants'))),
                    DropdownMenuItem(value: 'cafe', child: Text(_t('كافيهات', 'Cafes'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _venueCatFilter = v);
                  },
                ),
                const SizedBox(height: 8),
                ...visibleVenues.map(
                  (v) => Card(
                    color: const Color(0xFFF6F8F7),
                    child: ListTile(
                      title: Text(_t(v['name_ar'].toString(), v['name_en'].toString()), style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${_t(v['offer_ar'].toString(), v['offer_en'].toString())} • ${v['price']} ${_t("ج.م", "EGP")}'),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: _fbBlue, foregroundColor: Colors.white),
                        onPressed: () => _bookVenue(v),
                        child: Text(_t('احجز', 'Book')),
                      ),
                    ),
                  ),
                ),
                if (_bookings.isNotEmpty) ...[
                  const Divider(height: 16),
                  Text(_t('حجوزاتي المؤكدة:', 'Confirmed Bookings:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ..._bookings.take(4).map((b) => Text('• ${b['venue_name']} (${b['booking_date']}) - ${b['status']}')),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [_buildFacebookLikeFeedTab(), _buildChatTab(), _buildWalletAndServicesTab()];
    return Directionality(
      textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: _fbBlue,
          foregroundColor: Colors.white,
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: _syncEverything),
            TextButton(
              onPressed: () => setState(() => _lang = _isAr ? 'en' : 'ar'),
              child: Text(_isAr ? 'EN' : 'عربي', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        body: tabs[_tab],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _tab,
          selectedItemColor: _fbBlue,
          onTap: (i) => setState(() => _tab = i),
          items: [
            BottomNavigationBarItem(icon: const Icon(Icons.home), label: _t('الموجز', 'Feed')),
            BottomNavigationBarItem(icon: const Icon(Icons.chat), label: _t('المحادثات', 'Chat')),
            BottomNavigationBarItem(icon: const Icon(Icons.account_balance_wallet), label: _t('المحفظة والمشاوير', 'Wallet & Rides')),
          ],
        ),
      ),
    );
  }
}
