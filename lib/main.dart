import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1877F2)),
        scaffoldBackgroundColor: const Color(0xFFF0F2F5),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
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
  static const Color _fbBlue = Color(0xFF1877F2);
  static const Color _green = Color(0xFF006A4E);

  String _lang = 'ar';
  bool get _isAr => _lang == 'ar';
  String _t(String ar, String en) => _isAr ? ar : en;

  int _tab = 0;
  String _feedSection = 'feed';
  bool _isBusy = false;

  String _userName = 'Hany Mahdy';
  String _userPhone = '01012055498';
  String _userBio = 'EG MASR Member';
  String _accountRole = 'member';
  String _bankAccount = 'EG3800030000101205549801';
  late String _uniqueQrCode;
  String? _walletId;
  double _balance = 1500.00;
  late String _pinHash;
  double _dailyLimit = 1000.0;
  double _monthlyLimit = 10000.0;
  double _spentToday = 0.0;
  double _spentMonth = 0.0;

  String _postVisibility = 'all';
  bool _allowNonFriendMessages = true;
  bool _notifyTransfers = true;
  bool _notifyChats = true;
  bool _notifyTrips = true;

  final TextEditingController _regNameCtrl = TextEditingController();
  final TextEditingController _regPhoneCtrl = TextEditingController();
  final TextEditingController _regBankCtrl = TextEditingController();
  final TextEditingController _regPinCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();
  final TextEditingController _dailyLimCtrl = TextEditingController();
  final TextEditingController _monthlyLimCtrl = TextEditingController();

  final TextEditingController _postCtrl = TextEditingController();
  final TextEditingController _postMediaCtrl = TextEditingController();
  String _postType = 'text';
  final List<dynamic> _posts = [];
  final Set<String> _likedIds = <String>{};
  final Set<String> _savedIds = <String>{};
  final List<String> _notifications = [];

  final TextEditingController _friendNameCtrl = TextEditingController();
  final TextEditingController _friendPhoneCtrl = TextEditingController();
  final List<dynamic> _relations = [];
  final List<dynamic> _adminReports = [];

  final TextEditingController _roomTitleCtrl = TextEditingController();
  final TextEditingController _roomMembersCtrl = TextEditingController();
  final TextEditingController _chatMsgCtrl = TextEditingController();
  String _roomType = 'direct';
  final List<dynamic> _rooms = [];
  String? _activeRoomId;
  final List<dynamic> _messages = [];
  RealtimeChannel? _messagesChannel;

  final TextEditingController _transferTargetCtrl = TextEditingController();
  final TextEditingController _transferAmtCtrl = TextEditingController(text: '100');
  String _transferMode = 'qr';
  final List<dynamic> _transactions = [];

  String _rideType = 'motorcycle';
  final TextEditingController _pickupCtrl = TextEditingController();
  final TextEditingController _dropoffCtrl = TextEditingController();
  final TextEditingController _kmCtrl = TextEditingController(text: '10');
  final TextEditingController _agreedPriceCtrl = TextEditingController(text: '350');
  final List<dynamic> _rides = [];

  String _venueCatFilter = 'all';
  final TextEditingController _bookingDateCtrl = TextEditingController(text: '2026-12-22');
  final TextEditingController _bookingGuestsCtrl = TextEditingController(text: '2');
  final TextEditingController _bookingNotesCtrl = TextEditingController();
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
    _uniqueQrCode = _generateQrCode(_userPhone);
    _pinHash = _hashPin('1234');
    _bioCtrl.text = _userBio;
    _regBankCtrl.text = _bankAccount;
    _dailyLimCtrl.text = _dailyLimit.toStringAsFixed(0);
    _monthlyLimCtrl.text = _monthlyLimit.toStringAsFixed(0);
    _notifications.add(_t('مرحباً بك في EG MASR', 'Welcome to EG MASR'));
    unawaited(_initSession());
  }
Future<void> _initSession() async {
    await _loadLocalPreferences();
    await _syncTabData(0);
  }

  Future<void> _syncTabData(int tabIndex) async {
    if (_isBusy) return;
    if (mounted) setState(() => _isBusy = true);
    try {
      if (tabIndex == 0) {
        await Future.wait([
          _loadPosts(),
          _loadRelations(),
          _loadReports(),
        ]);
      } else if (tabIndex == 1) {
        await _loadRooms();
      } else {
        await Future.wait([
          _loadWallet(),
          _loadRides(),
          _loadBookings(),
        ]);
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  void dispose() {
    unawaited(_messagesChannel?.unsubscribe() ?? Future.value());
    _regNameCtrl.dispose();
    _regPhoneCtrl.dispose();
    _regBankCtrl.dispose();
    _regPinCtrl.dispose();
    _bioCtrl.dispose();
    _dailyLimCtrl.dispose();
    _monthlyLimCtrl.dispose();
    _postCtrl.dispose();
    _postMediaCtrl.dispose();
    _friendNameCtrl.dispose();
    _friendPhoneCtrl.dispose();
    _roomTitleCtrl.dispose();
    _roomMembersCtrl.dispose();
    _chatMsgCtrl.dispose();
    _transferTargetCtrl.dispose();
    _transferAmtCtrl.dispose();
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    _kmCtrl.dispose();
    _agreedPriceCtrl.dispose();
    _bookingDateCtrl.dispose();
    _bookingGuestsCtrl.dispose();
    _bookingNotesCtrl.dispose();
    super.dispose();
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode(pin.trim())).toString();

  String _normalizeLookup(String raw) => raw.replaceAll(RegExp(r'\s+'), '').trim();

  String _generateQrCode(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final tail = digits.length >= 6 ? digits.substring(digits.length - 6) : digits;
    final rnd = Random.secure().nextInt(899999) + 100000;
    return 'EGM-$tail-$rnd';
  }

  List<dynamic> _asList(dynamic raw) {
    if (raw is List) return List<dynamic>.from(raw);
    return [];
  }

  bool _isValidHttpUrl(String? url) {
    if (url == null || url.trim().isEmpty) return false;
    final uri = Uri.tryParse(url.trim());
    return uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: _fbBlue),
    );
  }

  Future<void> _loadLocalPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLang = prefs.getString('egm_lang');
      final savedName = prefs.getString('egm_user_name');
      final savedPhone = prefs.getString('egm_user_phone');
      final savedBio = prefs.getString('egm_user_bio');
      final savedBank = prefs.getString('egm_bank_account');
      final savedPinHash = prefs.getString('egm_pin_hash');
      final savedDaily = prefs.getDouble('egm_daily_limit');
      final savedMonthly = prefs.getDouble('egm_monthly_limit');
      final savedVis = prefs.getString('egm_post_visibility');
      final savedNonFriendMsg = prefs.getBool('egm_allow_non_friend_msg');
      final savedNotifTx = prefs.getBool('egm_notify_tx');
      final savedNotifChat = prefs.getBool('egm_notify_chat');
      final savedNotifTrip = prefs.getBool('egm_notify_trip');

      if (!mounted) return;
      setState(() {
        if (savedLang == 'ar' || savedLang == 'en') _lang = savedLang!;
        if (savedName != null && savedName.isNotEmpty) _userName = savedName;
        if (savedPhone != null && savedPhone.isNotEmpty) {
          _userPhone = savedPhone;
          _uniqueQrCode = _generateQrCode(_userPhone);
        }
        if (savedBio != null && savedBio.isNotEmpty) _userBio = savedBio;
        if (savedBank != null && savedBank.isNotEmpty) _bankAccount = savedBank;
        if (savedPinHash != null && savedPinHash.isNotEmpty) _pinHash = savedPinHash;
        if (savedDaily != null && savedDaily > 0) _dailyLimit = savedDaily;
        if (savedMonthly != null && savedMonthly > 0) _monthlyLimit = savedMonthly;
        if (savedVis == 'all' || savedVis == 'friends') _postVisibility = savedVis!;
        if (savedNonFriendMsg != null) _allowNonFriendMessages = savedNonFriendMsg;
        if (savedNotifTx != null) _notifyTransfers = savedNotifTx;
        if (savedNotifChat != null) _notifyChats = savedNotifChat;
        if (savedNotifTrip != null) _notifyTrips = savedNotifTrip;

        _bioCtrl.text = _userBio;
        _regBankCtrl.text = _bankAccount;
        _dailyLimCtrl.text = _dailyLimit.toStringAsFixed(0);
        _monthlyLimCtrl.text = _monthlyLimit.toStringAsFixed(0);
      });
    } catch (_) {}
  }

  Future<void> _saveLocalPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('egm_lang', _lang);
      await prefs.setString('egm_user_name', _userName);
      await prefs.setString('egm_user_phone', _userPhone);
      await prefs.setString('egm_user_bio', _userBio);
      await prefs.setString('egm_bank_account', _bankAccount);
      await prefs.setString('egm_pin_hash', _pinHash);
      await prefs.setDouble('egm_daily_limit', _dailyLimit);
      await prefs.setDouble('egm_monthly_limit', _monthlyLimit);
      await prefs.setString('egm_post_visibility', _postVisibility);
      await prefs.setBool('egm_allow_non_friend_msg', _allowNonFriendMessages);
      await prefs.setBool('egm_notify_tx', _notifyTransfers);
      await prefs.setBool('egm_notify_chat', _notifyChats);
      await prefs.setBool('egm_notify_trip', _notifyTrips);
    } catch (_) {}
  }

  void _subscribeRoomMessages(String roomId) {
    try {
      unawaited(_messagesChannel?.unsubscribe() ?? Future.value());
      _messagesChannel = Supabase.instance.client
          .channel('public:chat_room_$roomId')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'chat_messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'room_id',
              value: roomId,
            ),
            callback: (payload) {
              if (!mounted) return;
              final newRow = payload.newRecord;
              final sender = newRow['sender_phone']?.toString() ?? '';
              if (_isBlocked(sender)) return;
              final newId = newRow['id']?.toString();
              final exists = newId != null && _messages.any((m) => m['id']?.toString() == newId);
              if (!exists) {
                setState(() => _messages.add(newRow));
              }
            },
          )
          .subscribe();
    } catch (_) {}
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
              'pin_hash': _pinHash,
            })
            .select()
            .single();
      }
      final wId = w['id']?.toString();
      List<dynamic> txs = [];
      if (wId != null) {
        final rawTx = await db
            .from('wallet_transactions')
            .select()
            .eq('wallet_id', wId)
            .order('created_at', ascending: false)
            .limit(20);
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

  Future<void> _createOrSwitchAccount() async {
    final name = _regNameCtrl.text.trim();
    final phone = _normalizeLookup(_regPhoneCtrl.text);
    final bank = _normalizeLookup(_regBankCtrl.text);
    final pin = _regPinCtrl.text.trim();
    if (phone.length < 8) {
      _snack(_t('أدخل رقم هاتف صحيح', 'Enter a valid phone number'));
      return;
    }
    final newQr = _generateQrCode(phone);
    setState(() {
      if (name.isNotEmpty) _userName = name;
      _userPhone = phone;
      if (bank.isNotEmpty) _bankAccount = bank;
      if (pin.length >= 4) _pinHash = _hashPin(pin);
      _uniqueQrCode = newQr;
      _walletId = null;
      _balance = 1000.0;
      _spentToday = 0.0;
      _spentMonth = 0.0;
      _relations.clear();
      _bookings.clear();
      _transactions.clear();
      _regNameCtrl.clear();
      _regPhoneCtrl.clear();
      _regPinCtrl.clear();
    });
    await _saveLocalPreferences();
    await Future.wait([_loadWallet(), _loadRelations(), _loadBookings()]);
    _snack('${_t("تم تفعيل الحساب", "Account active")}: $_userName');
  }

  Future<void> _saveProfileAndSettings() async {
    final dLim = double.tryParse(_dailyLimCtrl.text.trim());
    final mLim = double.tryParse(_monthlyLimCtrl.text.trim());
    setState(() {
      _userBio = _bioCtrl.text.trim().isEmpty ? _userBio : _bioCtrl.text.trim();
      if (_regBankCtrl.text.trim().isNotEmpty) {
        _bankAccount = _normalizeLookup(_regBankCtrl.text);
      }
      if (_regPinCtrl.text.trim().length >= 4) {
        _pinHash = _hashPin(_regPinCtrl.text.trim());
        _regPinCtrl.clear();
      }
      if (dLim != null && dLim > 0) _dailyLimit = dLim;
      if (mLim != null && mLim > 0) _monthlyLimit = mLim;
    });
    _snack(_t('تم حفظ الإعدادات والأمان والخصوصية', 'Settings, security & privacy saved'));
    unawaited(_saveLocalPreferences());
    if (_walletId != null) {
      unawaited(
        Supabase.instance.client.from('wallets').update({
          'bank_account_no': _bankAccount,
          'unique_qr_code': _uniqueQrCode,
          'pin_hash': _pinHash,
        }).eq('id', _walletId!),
      );
    }
  }

  Future<bool> _confirmTransferPin(double amount) async {
    if (_spentToday + amount > _dailyLimit) {
      _snack(_t('تجاوزت الحد اليومي المحدد', 'Daily spending limit exceeded'));
      return false;
    }
    if (_spentMonth + amount > _monthlyLimit) {
      _snack(_t('تجاوزت الحد الشهري المحدد', 'Monthly spending limit exceeded'));
      return false;
    }
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(_t('تأكيد العملية (PIN)', 'Confirm Transaction (PIN)')),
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
                  labelText: _t('أدخل رمز PIN', 'Enter PIN'),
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
              onPressed: () => Navigator.pop(ctx, _hashPin(ctrl.text) == _pinHash),
              child: Text(_t('تأكيد', 'Confirm')),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    return ok == true;
  }

  Future<void> _executeTransfer() async {
    final target = _normalizeLookup(_transferTargetCtrl.text);
    final amt = double.tryParse(_transferAmtCtrl.text.trim()) ?? 0;
    if (target.isEmpty || amt <= 0) {
      _snack(_t('أدخل بيانات المستلم ومبلغاً صحيحاً', 'Enter recipient and valid amount'));
      return;
    }
    if (amt > _balance) {
      _snack(_t('الرصيد الحالي غير كافٍ', 'Insufficient balance'));
      return;
    }
    final allowed = await _confirmTransferPin(amt);
    if (!allowed) {
      _snack(_t('تم إلغاء العملية أو رمز PIN غير صحيح', 'Cancelled or wrong PIN'));
      return;
    }

    final modeLabel = _transferMode == 'qr'
        ? _t('باركود/مسح فوري', 'QR/Scan')
        : (_transferMode == 'phone' ? _t('رقم هاتف', 'Phone') : _t('حساب بنكي', 'Bank Account'));

    final newSenderBal = _balance - amt;
    try {
      final db = Supabase.instance.client;
      Map<String, dynamic>? recipientWallet;
      if (_transferMode == 'qr') {
        recipientWallet = await db
            .from('wallets')
            .select()
            .or('unique_qr_code.eq.$target,account_barcode.eq.$target')
            .maybeSingle();
      } else if (_transferMode == 'phone') {
        recipientWallet = await db.from('wallets').select().eq('user_phone', target).maybeSingle();
      } else {
        recipientWallet = await db.from('wallets').select().eq('bank_account_no', target).maybeSingle();
      }

      if (_walletId != null) {
        await db.from('wallets').update({'balance': newSenderBal}).eq('id', _walletId!);
        final tx = await db
            .from('wallet_transactions')
            .insert({
              'wallet_id': _walletId,
              'type': 'transfer_out',
              'amount': amt,
              'note': '$modeLabel -> $target',
            })
            .select()
            .single();
        if (mounted) {
          setState(() {
            _balance = newSenderBal;
            _spentToday += amt;
            _spentMonth += amt;
            _transactions.insert(0, tx);
            if (_notifyTransfers) {
              _notifications.insert(0, '${_t("تحويل", "Transfer")}: $amt ${_t("ج.م", "EGP")} -> $target');
            }
          });
        }
      }

      if (recipientWallet != null && recipientWallet['id'] != null) {
        final recId = recipientWallet['id'].toString();
        final recOldBal = double.tryParse(recipientWallet['balance'].toString()) ?? 0.0;
        await db.from('wallets').update({'balance': recOldBal + amt}).eq('id', recId);
        await db.from('wallet_transactions').insert({
          'wallet_id': recId,
          'type': 'transfer_in',
          'amount': amt,
          'note': '${_t("من", "From")} $_userPhone ($modeLabel)',
        });
      }

      _transferTargetCtrl.clear();
      _snack(_t('تم التحويل اللحظي بنجاح', 'Instant transfer completed'));
    } catch (e) {
      _snack('${_t("تعذر إتمام التحويل", "Transfer failed")}: $e');
    }
  }

  Future<void> _loadPosts() async {
    try {
      final rows = await Supabase.instance.client
          .from('posts')
          .select()
          .order('created_at', ascending: false)
          .limit(30);
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _publishPost() async {
    final txt = _postCtrl.text.trim();
    final media = _postMediaCtrl.text.trim();
    if (txt.isEmpty && media.isEmpty) {
      _snack(_t('اكتب منشوراً أو أضف رابط وسائط', 'Write a post or add media URL'));
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('posts')
          .insert({
            'author_phone': _userPhone,
            'author_name': _userName,
            'media_type': _postType,
            'content': txt.isEmpty ? _t('منشور وسائط', 'Media post') : txt,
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
      _snack(_t('تم النشر', 'Published'));
    } catch (e) {
      _snack('$e');
    }
  }

  bool _isBlocked(String phone) {
    final p = _normalizeLookup(phone);
    if (p.isEmpty) return false;
    for (final r in _relations) {
      if (_normalizeLookup(r['target_phone']?.toString() ?? '') == p &&
          r['relation_status']?.toString() == 'blocked') {
        return true;
      }
    }
    return false;
  }

  bool _isFriend(String phone) {
    final p = _normalizeLookup(phone);
    if (p.isEmpty) return false;
    for (final r in _relations) {
      if (_normalizeLookup(r['target_phone']?.toString() ?? '') == p &&
          r['relation_status']?.toString() == 'friend') {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadRelations() async {
    try {
      final rows = await Supabase.instance.client
          .from('friendships')
          .select()
          .eq('owner_phone', _userPhone)
          .order('created_at', ascending: false)
          .limit(50);
      if (!mounted) return;
      setState(() {
        _relations
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _setRelation(String name, String phone, String status) async {
    final p = _normalizeLookup(phone);
    if (p.isEmpty) {
      _snack(_t('أدخل رقم الهاتف', 'Enter phone number'));
      return;
    }
    final n = name.trim().isEmpty ? p : name.trim();
    try {
      final db = Supabase.instance.client;
      await db.from('friendships').delete().eq('owner_phone', _userPhone).eq('target_phone', p);
      final row = await db
          .from('friendships')
          .insert({
            'owner_phone': _userPhone,
            'target_phone': p,
            'target_name': n,
            'relation_status': status,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _relations.removeWhere((item) => _normalizeLookup(item['target_phone']?.toString() ?? '') == p);
        _relations.insert(0, row);
        _friendNameCtrl.clear();
        _friendPhoneCtrl.clear();
      });
      _snack(status == 'friend' ? _t('تمت إضافة الصديق', 'Friend added') : _t('تم الحظر', 'Blocked'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _unblockRelation(String phone) async {
    final p = _normalizeLookup(phone);
    try {
      await Supabase.instance.client
          .from('friendships')
          .delete()
          .eq('owner_phone', _userPhone)
          .eq('target_phone', p);
      if (!mounted) return;
      setState(() {
        _relations.removeWhere((item) => _normalizeLookup(item['target_phone']?.toString() ?? '') == p);
      });
      _snack(_t('تم فك الحظر', 'Unblocked'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _reportToController(String target) async {
    final reasonCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(_t('إبلاغ إلى متحكم التطبيق', 'Report to Controller')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(target),
              const SizedBox(height: 8),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: _t('سبب البلاغ', 'Reason'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_t('إلغاء', 'Cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_t('إرسال', 'Send')),
            ),
          ],
        ),
      ),
    );
    final reasonText = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (confirm != true) return;
    final reason = reasonText.isEmpty ? _t('بلاغ مخالفة', 'Policy report') : reasonText;
    try {
      final row = await Supabase.instance.client
          .from('admin_reports')
          .insert({
            'admin_phone': kAdminControllerPhone,
            'reporter_phone': _userPhone,
            'reported_target': target,
            'reason': reason,
            'status': 'open',
          })
          .select()
          .single();
      if (mounted) {
        setState(() {
          _adminReports.insert(0, row);
          _notifications.insert(0, '${_t("بلاغ مرسل للمتحكم", "Report sent")}: $target');
        });
      }
      _snack(_t('تم إرسال البلاغ للمتحكم', 'Report sent to controller'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadReports() async {
    try {
      final rows = await Supabase.instance.client
          .from('admin_reports')
          .select()
          .order('created_at', ascending: false)
          .limit(30);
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
      final rows = await Supabase.instance.client
          .from('chat_rooms')
          .select()
          .order('created_at', ascending: false)
          .limit(25);
      if (!mounted) return;
      final list = _asList(rows);
      final chosen = _activeRoomId ?? (list.isNotEmpty ? list.first['id']?.toString() : null);
      setState(() {
        _rooms
          ..clear()
          ..addAll(list);
        _activeRoomId = chosen;
      });
      if (chosen != null) {
        _subscribeRoomMessages(chosen);
        await _loadMessages(chosen);
      }
    } catch (_) {}
  }

  Future<void> _createRoom() async {
    final title = _roomTitleCtrl.text.trim();
    final members = _normalizeLookup(_roomMembersCtrl.text);
    if (title.isEmpty) {
      _snack(_t('أدخل اسم الشات أو الجروب', 'Enter room or group name'));
      return;
    }
    if (!_allowNonFriendMessages && members.isNotEmpty && !_isFriend(members)) {
      _snack(_t('إعدادات الخصوصية تسمح بالتواصل مع الأصدقاء فقط', 'Privacy settings allow friends only'));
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
      final id = row['id']?.toString();
      if (!mounted) return;
      setState(() {
        _rooms.insert(0, row);
        _activeRoomId = id;
        _roomTitleCtrl.clear();
        _roomMembersCtrl.clear();
      });
      if (id != null) {
        _subscribeRoomMessages(id);
        await _loadMessages(id);
      }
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
          .order('created_at', ascending: false)
          .limit(50);
      if (!mounted) return;
      final filtered = <dynamic>[];
      for (final m in _asList(rows).reversed) {
        final sender = m['sender_phone']?.toString() ?? '';
        if (!_isBlocked(sender)) filtered.add(m);
      }
      setState(() {
        _messages
          ..clear()
          ..addAll(filtered);
      });
    } catch (_) {}
  }

  Future<void> _sendChatMessage() async {
    final text = _chatMsgCtrl.text.trim();
    final roomId = _activeRoomId;
    if (roomId == null || text.isEmpty) return;

    final tempMsg = {
      'id': 'local_${DateTime.now().microsecondsSinceEpoch}',
      'room_id': roomId,
      'sender_phone': _userPhone,
      'sender_name': _userName,
      'body': text,
    };
    _chatMsgCtrl.clear();
    setState(() {
      _messages.add(tempMsg);
      if (_notifyChats) {
        _notifications.insert(0, '${_t("رسالة مرسلة", "Sent message")}: $text');
      }
    });

    try {
      final row = await Supabase.instance.client
          .from('chat_messages')
          .insert({
            'room_id': roomId,
            'sender_phone': _userPhone,
            'sender_name': _userName,
            'body': text,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        final idx = _messages.indexWhere((m) => m['id'] == tempMsg['id']);
        if (idx != -1) _messages[idx] = row;
      });
    } catch (e) {
      _snack('$e');
    }
  }

  String _estimateTripPrice() {
    if (_rideType == 'quarter_truck' || _rideType == 'jumbo') {
      final agreed = _agreedPriceCtrl.text.trim();
      return '${_t("بالاتفاق", "By Agreement")}: ${agreed.isEmpty ? "-" : agreed} ${_t("ج.م", "EGP")}';
    }
    final km = double.tryParse(_kmCtrl.text.trim()) ?? 10;
    final safeKm = km <= 0 ? 5 : km;
    final fare = _rideType == 'motorcycle' ? (12.0 + safeKm * 3.2) : (22.0 + safeKm * 6.5);
    return '${_t("تقدير أوبر", "Uber estimate")}: ${fare.toStringAsFixed(0)} ${_t("ج.م", "EGP")}';
  }

  Future<void> _loadRides() async {
    try {
      final rows = await Supabase.instance.client
          .from('rides')
          .select()
          .order('created_at', ascending: false)
          .limit(20);
      if (!mounted) return;
      setState(() {
        _rides
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _createRideOrder() async {
    final p = _pickupCtrl.text.trim();
    final d = _dropoffCtrl.text.trim();
    if (p.isEmpty || d.isEmpty) {
      _snack(_t('أدخل نقطة الانطلاق والوجهة', 'Enter pickup and dropoff'));
      return;
    }
    final statusLabel = 'searching (${_estimateTripPrice()})';
    try {
      final row = await Supabase.instance.client
          .from('rides')
          .insert({
            'rider_phone': _userPhone,
            'ride_type': _rideType,
            'pickup_location': p,
            'dropoff_location': d,
            'status': statusLabel,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _rides.insert(0, row);
        _pickupCtrl.clear();
        _dropoffCtrl.clear();
        if (_notifyTrips) {
          _notifications.insert(0, '${_t("طلب مشوار", "Ride order")}: $p -> $d');
        }
      });
      _snack(_t('تم طلب المشوار', 'Ride requested'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _changeRideStatus(dynamic ride, String nextStatus) async {
    final id = ride['id']?.toString();
    if (id == null) return;
    try {
      await Supabase.instance.client.from('rides').update({
        'captain_phone': _userPhone,
        'status': nextStatus,
      }).eq('id', id);
      await _loadRides();
      if (_notifyTrips && mounted) {
        setState(() => _notifications.insert(0, '${_t("تحديث مشوار", "Trip update")}: $nextStatus'));
      }
      _snack('${_t("حالة المشوار", "Ride status")}: $nextStatus');
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadBookings() async {
    try {
      final rows = await Supabase.instance.client
          .from('bookings')
          .select()
          .eq('user_phone', _userPhone)
          .order('created_at', ascending: false)
          .limit(20);
      if (!mounted) return;
      setState(() {
        _bookings
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _bookPlace(dynamic v) async {
    final name = _t(v['name_ar'].toString(), v['name_en'].toString());
    final dateStr = _bookingDateCtrl.text.trim().isEmpty ? '2026-12-22' : _bookingDateCtrl.text.trim();
    final guests = (int.tryParse(_bookingGuestsCtrl.text.trim()) ?? 2).clamp(1, 50);
    final extraNote = _bookingNotesCtrl.text.trim();
    final price = double.tryParse(v['price'].toString()) ?? 250.0;

    try {
      final row = await Supabase.instance.client
          .from('bookings')
          .insert({
            'user_phone': _userPhone,
            'category': v['category'],
            'venue_name': name,
            'booking_date': dateStr,
            'guests_count': guests,
            'notes': extraNote.isEmpty ? '$price ${_t("ج.م", "EGP")}' : '$price ${_t("ج.م", "EGP")} • $extraNote',
            'status': 'confirmed',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _bookings.insert(0, row);
        _bookingNotesCtrl.clear();
        _notifications.insert(0, '${_t("تأكيد حجز", "Booking confirmed")}: $name ($dateStr)');
      });
      _snack('${_t("تم حجز", "Booked")}: $name');
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _updateBookingStatus(String bookingId, String newStatus) async {
    try {
      await Supabase.instance.client.from('bookings').update({'status': newStatus}).eq('id', bookingId);
      await _loadBookings();
      _snack('${_t("حالة الحجز", "Booking status")}: $newStatus');
    } catch (e) {
      _snack('$e');
    }
  }  
  Widget _buildFeedTab() {
    final posts = <dynamic>[];
    for (final p in _posts) {
      final authorPhone = p['author_phone']?.toString() ?? '';
      if (_isBlocked(authorPhone)) continue;
      if (_postVisibility == 'friends' && authorPhone != _userPhone && !_isFriend(authorPhone)) continue;
      if (_feedSection == 'videos' && p['media_type']?.toString() != 'video') continue;
      posts.add(p);
    }

    return ListView(
      padding: const EdgeInsets.all(10),
      cacheExtent: 600,
      children: [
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
                  label: Text('${_t("الإشعارات", "Alerts")} (${_notifications.length})'),
                  selected: _feedSection == 'alerts',
                  onSelected: (_) => setState(() => _feedSection = 'alerts'),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(_t('الحساب والإعدادات', 'Account & Settings')),
                  selected: _feedSection == 'profile',
                  onSelected: (_) => setState(() => _feedSection = 'profile'),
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
                  Text(
                    _t('إضافة صديق / حظر / إبلاغ للمتحكم', 'Add Friend / Block / Report'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _friendNameCtrl,
                    decoration: InputDecoration(
                      labelText: _t('الاسم', 'Name'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _friendPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: _t('رقم الهاتف', 'Phone'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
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
                  ..._relations.map((r) {
                    final phoneStr = r['target_phone']?.toString() ?? '';
                    final isBlk = r['relation_status']?.toString() == 'blocked';
                    return ListTile(
                      dense: true,
                      title: Text('${r['target_name']} • $phoneStr'),
                      subtitle: Text('${r['relation_status']}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isBlk)
                            TextButton(
                              onPressed: () => _unblockRelation(phoneStr),
                              child: Text(_t('فك الحظر', 'Unblock')),
                            ),
                          TextButton(
                            onPressed: () => _reportToController('${r['target_name']} ($phoneStr)'),
                            child: Text(_t('إبلاغ', 'Report'), style: const TextStyle(color: Colors.red)),
                          ),
                        ],
                      ),
                    );
                  }),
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
                    Text(
                      _t('بلاغات المتحكم بالتطبيق', 'Controller Reports'),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
                    ),
                    ..._adminReports.map(
                      (rep) => ListTile(
                        dense: true,
                        title: Text('${rep['reported_target']}'),
                        subtitle: Text('${rep['reason']} • ${rep['reporter_phone']}'),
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
        ] else if (_feedSection == 'profile') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _t('الملف الشخصي والأمان والخصوصية', 'Profile, Security & Privacy'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  Text('${_t("الاسم", "Name")}: $_userName • ${_t("الهاتف", "Phone")}: $_userPhone'),
                  SelectableText(
                    '${_t("الباركود الفريد", "Unique Code")}: $_uniqueQrCode',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: _fbBlue),
                  ),
                  SelectableText('${_t("الحساب البنكي", "Bank Account")}: $_bankAccount'),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _bioCtrl,
                    decoration: InputDecoration(
                      labelText: _t('النبذة التعريفية', 'Bio'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _regBankCtrl,
                    decoration: InputDecoration(
                      labelText: _t('رقم الحساب البنكي', 'Bank account'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _regPinCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _t('رمز PIN جديد (4 أرقام أو أكثر)', 'New PIN (4+ digits)'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _dailyLimCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: _t('الحد اليومي', 'Daily limit'),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _monthlyLimCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: _t('الحد الشهري', 'Monthly limit'),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _postVisibility,
                    decoration: InputDecoration(
                      labelText: _t('من يرى منشوراتي', 'Post visibility'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem(value: 'all', child: Text(_t('الجميع', 'Everyone'))),
                      DropdownMenuItem(value: 'friends', child: Text(_t('الأصدقاء فقط', 'Friends only'))),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _postVisibility = v);
                    },
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(_t('السماح بالرسائل من غير الأصدقاء', 'Allow messages from non-friends')),
                    value: _allowNonFriendMessages,
                    onChanged: (v) => setState(() => _allowNonFriendMessages = v),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(_t('تنبيهات التحويلات المالية', 'Transfer notifications')),
                    value: _notifyTransfers,
                    onChanged: (v) => setState(() => _notifyTransfers = v),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(_t('تنبيهات المحادثات', 'Chat notifications')),
                    value: _notifyChats,
                    onChanged: (v) => setState(() => _notifyChats = v),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(_t('تنبيهات المشاوير', 'Ride notifications')),
                    value: _notifyTrips,
                    onChanged: (v) => setState(() => _notifyTrips = v),
                  ),
                  const SizedBox(height: 6),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                    onPressed: _saveProfileAndSettings,
                    child: Text(_t('حفظ الإعدادات محلياً وربطها', 'Save Settings')),
                  ),
                  const Divider(height: 20),
                  Text(
                    _t('إنشاء حساب أو التبديل لحساب آخر', 'Create or Switch Account'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _regNameCtrl,
                    decoration: InputDecoration(
                      labelText: _t('الاسم الكامل', 'Full Name'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _regPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: _t('رقم الهاتف', 'Phone Number'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _accountRole,
                    decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                    items: [
                      DropdownMenuItem(value: 'member', child: Text(_t('مستخدم', 'Member'))),
                      DropdownMenuItem(value: 'captain', child: Text(_t('كابتن / سائق', 'Captain'))),
                      DropdownMenuItem(value: 'org', child: Text(_t('جهة / باص', 'Organization'))),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _accountRole = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _createOrSwitchAccount,
                    child: Text(_t('تفعيل الحساب وتوليد باركود فريد', 'Activate Account & Unique Code')),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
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
                            hintText: _t('بماذا تفكر يا هاني؟', "What's on your mind?"),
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
                            hintText: _t('رابط فيديو أو صورة (اختياري)', 'Media URL (optional)'),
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
                    onPressed: _publishPost,
                    child: Text(_t('نشر', 'Post')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          ...posts.map((p) {
            final id = p['id']?.toString() ?? p.hashCode.toString();
            final authorName = p['author_name']?.toString() ?? _userName;
            final authorPhone = p['author_phone']?.toString() ?? _userPhone;
            final liked = _likedIds.contains(id);
            final saved = _savedIds.contains(id);
            final mediaUrl = p['media_url']?.toString();
            final mediaType = p['media_type']?.toString() ?? 'text';
            final hasValidUrl = _isValidHttpUrl(mediaUrl);

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 18,
                          backgroundColor: _fbBlue,
                          child: Icon(Icons.person, color: Colors.white, size: 18),
                        ),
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
                          onSelected: (act) {
                            if (act == 'friend') _setRelation(authorName, authorPhone, 'friend');
                            if (act == 'block') _setRelation(authorName, authorPhone, 'blocked');
                            if (act == 'report') _reportToController('$authorName ($authorPhone)');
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
                      if (mediaType == 'image' && hasValidUrl)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            mediaUrl,
                            height: 190,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Text(mediaUrl),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: const Color(0xFFF0F2F5), borderRadius: BorderRadius.circular(10)),
                          child: SelectableText(mediaUrl, style: const TextStyle(fontSize: 12)),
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
                Text(
                  _t('محادثات فورية (شخصي / جروب)', 'Instant Chat (Direct / Group)'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _roomType,
                        decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                        items: [
                          DropdownMenuItem(value: 'direct', child: Text(_t('شخصي', 'Direct'))),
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
                          labelText: _t('اسم الشات أو الجروب', 'Chat or group name'),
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
                          labelText: _t('أرقام الأعضاء (اختياري)', 'Member phones (optional)'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                      onPressed: _createRoom,
                      child: Text(_t('إنشاء', 'Create')),
                    ),
                  ],
                ),
                if (_rooms.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _rooms.map((rm) {
                        final id = rm['id']?.toString();
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text('${rm['title']} (${rm['room_type']})'),
                            selected: id == _activeRoomId,
                            onSelected: (_) {
                              if (id != null) {
                                setState(() => _activeRoomId = id);
                                _subscribeRoomMessages(id);
                                unawaited(_loadMessages(id));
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
            cacheExtent: 500,
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final m = _messages[i];
              final mine = m['sender_phone']?.toString() == _userPhone;
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: mine ? _green : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m['sender_name']?.toString() ?? '',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: mine ? Colors.white70 : Colors.grey),
                      ),
                      Text(m['body']?.toString() ?? '', style: TextStyle(color: mine ? Colors.white : Colors.black87)),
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
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendChatMessage(),
                  decoration: InputDecoration(
                    hintText: _t('اكتب رسالتك...', 'Write a message...'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                backgroundColor: _green,
                child: IconButton(icon: const Icon(Icons.send, color: Colors.white, size: 18), onPressed: _sendChatMessage),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServicesTab() {
    final venues = <dynamic>[];
    for (final v in _venues) {
      if (_venueCatFilter == 'all' || v['category'] == _venueCatFilter) venues.add(v);
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      cacheExtent: 600,
      children: [
        Card(
          color: _green,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_t('المحفظة والباركود الفريد', 'Wallet & Unique QR Code'), style: const TextStyle(color: Colors.white70)),
                Text(
                  '${_balance.toStringAsFixed(2)} ${_t("ج.م", "EGP")}',
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                SelectableText(
                  '${_t("الباركود الفريد", "Unique Code")}: $_uniqueQrCode',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                SelectableText(
                  '${_t("الحساب البنكي", "Bank Account")}: $_bankAccount',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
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
                Text(
                  _t('تحويل أموال فوري (باركود / هاتف / حساب بنكي)', 'Instant Transfer (QR / Phone / Bank)'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _transferMode,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                  items: [
                    DropdownMenuItem(value: 'qr', child: Text(_t('باركود الحساب / مسح فوري (اختياري)', 'Account QR / Scan (Optional)'))),
                    DropdownMenuItem(value: 'phone', child: Text(_t('رقم الهاتف', 'Phone Number'))),
                    DropdownMenuItem(value: 'bank', child: Text(_t('رقم الحساب البنكي', 'Bank Account'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _transferMode = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _transferTargetCtrl,
                  decoration: InputDecoration(
                    labelText: _transferMode == 'qr'
                        ? _t('باركود الحساب للوصول أو التحويل الفوري', 'Account QR code to locate or transfer')
                        : (_transferMode == 'phone' ? _t('رقم هاتف المستلم', 'Recipient phone') : _t('رقم الحساب البنكي', 'Bank account')),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _transferAmtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: _t('المبلغ', 'Amount'), border: const OutlineInputBorder(), isDense: true),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _executeTransfer,
                  child: Text(_t('تحويل فوري', 'Transfer Now')),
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
                    DropdownMenuItem(value: 'motorcycle', child: Text(_t('موتسيكل (تسعير قريب من أوبر)', 'Motorcycle (Uber-style)'))),
                    DropdownMenuItem(value: 'car', child: Text(_t('ملاكي (تسعير قريب من أوبر)', 'Car (Uber-style)'))),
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
                    decoration: InputDecoration(labelText: _t('المسافة (كم)', 'Distance (km)'), border: const OutlineInputBorder(), isDense: true),
                  )
                else
                  TextField(
                    controller: _agreedPriceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _t('السعر المتفق عليه (ج.م)', 'Agreed price (EGP)'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(_estimateTripPrice(), style: const TextStyle(fontWeight: FontWeight.bold, color: _fbBlue)),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _createRideOrder,
                  child: Text(_t('تأكيد طلب المشوار', 'Confirm Ride')),
                ),
                if (_rides.isNotEmpty) ...[
                  const Divider(height: 16),
                  ..._rides.take(5).map((r) {
                    final st = r['status']?.toString() ?? '';
                    final isDone = st == 'completed' || st == 'cancelled';
                    return ListTile(
                      dense: true,
                      title: Text('${r['ride_type']}: ${r['pickup_location']} -> ${r['dropoff_location']}'),
                      subtitle: Text(st),
                      trailing: isDone
                          ? null
                          : (st.startsWith('searching')
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TextButton(onPressed: () => _changeRideStatus(r, 'accepted'), child: Text(_t('قبول', 'Accept'))),
                                    TextButton(
                                      onPressed: () => _changeRideStatus(r, 'cancelled'),
                                      child: Text(_t('إلغاء', 'Cancel'), style: const TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (st == 'accepted')
                                      TextButton(onPressed: () => _changeRideStatus(r, 'in_progress'), child: Text(_t('بدء', 'Start'))),
                                    TextButton(onPressed: () => _changeRideStatus(r, 'completed'), child: Text(_t('إنهاء', 'Complete'))),
                                  ],
                                )),
                    );
                  }),
                ],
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
                Text(
                  _t('حجز الفنادق والمطاعم والكافيهات', 'Hotels, Restaurants & Cafes'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _green),
                ),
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
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _bookingDateCtrl,
                        decoration: InputDecoration(labelText: _t('التاريخ', 'Date'), border: const OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _bookingGuestsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('العدد', 'Guests'), border: const OutlineInputBorder(), isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bookingNotesCtrl,
                  decoration: InputDecoration(
                    labelText: _t('ملاحظات الحجز (اختياري)', 'Booking notes (optional)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                ...venues.map(
                  (v) => Card(
                    color: const Color(0xFFF6F8F7),
                    child: ListTile(
                      title: Text(
                        _t(v['name_ar'].toString(), v['name_en'].toString()),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text('${_t(v['offer_ar'].toString(), v['offer_en'].toString())} • ${v['price']} ${_t("ج.م", "EGP")}'),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: _fbBlue, foregroundColor: Colors.white),
                        onPressed: () => _bookPlace(v),
                        child: Text(_t('احجز', 'Book')),
                      ),
                    ),
                  ),
                ),
                if (_bookings.isNotEmpty) ...[
                  const Divider(height: 16),
                  ..._bookings.take(5).map((b) {
                    final bId = b['id']?.toString() ?? '';
                    final statusStr = b['status']?.toString() ?? '';
                    return ListTile(
                      dense: true,
                      title: Text('${b['venue_name']} (${b['booking_date']})'),
                      subtitle: Text('${_t("العدد", "Guests")}: ${b['guests_count']} • $statusStr'),
                      trailing: (bId.isNotEmpty && statusStr != 'cancelled')
                          ? TextButton(
                              onPressed: () => _updateBookingStatus(bId, 'cancelled'),
                              child: Text(_t('إلغاء', 'Cancel'), style: const TextStyle(color: Colors.red)),
                            )
                          : null,
                    );
                  }),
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
    final tabs = [_buildFeedTab(), _buildChatTab(), _buildServicesTab()];
    return Directionality(
      textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR', style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: _fbBlue,
          foregroundColor: Colors.white,
          actions: [
            if (_isBusy)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                ),
              ),
            IconButton(icon: const Icon(Icons.refresh), onPressed: () => unawaited(_syncTabData(_tab))),
            TextButton(
              onPressed: () {
                setState(() => _lang = _isAr ? 'en' : 'ar');
                unawaited(_saveLocalPreferences());
              },
              child: Text(_isAr ? 'EN' : 'عربي', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        body: tabs[_tab],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _tab,
          selectedItemColor: _fbBlue,
          onTap: (i) {
            if (_tab == i) return;
            setState(() => _tab = i);
            unawaited(_syncTabData(i));
          },
          items: [
            BottomNavigationBarItem(icon: const Icon(Icons.home), label: _t('الموجز', 'Feed')),
            BottomNavigationBarItem(icon: const Icon(Icons.chat), label: _t('المحادثات', 'Chat')),
            BottomNavigationBarItem(icon: const Icon(Icons.account_balance_wallet), label: _t('المحفظة والخدمات', 'Wallet & Rides')),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
final ImagePicker _imagePicker = ImagePicker();

Future<bool> _ensurePermission(Permission permission) async {
  final status = await permission.status;
  if (status.isGranted) return true;
  final result = await permission.request();
  if (result.isGranted) return true;
  if (result.isPermanentlyDenied) {
    _snack(_t('يرجى تفعيل الصلاحية من إعدادات الهاتف', 'Please enable permission in device settings'));
    await openAppSettings();
  }
  return false;
}

Future<void> _pickAndUploadMedia({required bool isVideo, bool fromCamera = false}) async {
  final permOk = fromCamera
      ? await _ensurePermission(Permission.camera)
      : await _ensurePermission(isVideo ? Permission.videos : Permission.photos);
  if (!permOk) return;

  final XFile? file = isVideo
      ? await _imagePicker.pickVideo(
          source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        )
      : await _imagePicker.pickImage(
          source: fromCamera ? ImageSource.camera : ImageSource.gallery,
          imageQuality: 80,
        );
  if (file == null) return;

  try {
    final bytes = await file.readAsBytes();
    final ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : (isVideo ? 'mp4' : 'jpg');
    final path = 'media/$_userPhone/${DateTime.now().millisecondsSinceEpoch}.$ext';

    await Supabase.instance.client.storage
        .from('eg_masr_media')
        .uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));

    final publicUrl = Supabase.instance.client.storage
        .from('eg_masr_media')
        .getPublicUrl(path);

    if (!mounted) return;
    setState(() {
      _postType = isVideo ? 'video' : 'image';
      _postMediaCtrl.text = publicUrl;
    });
    _snack(_t('تم رفع الملف بنجاح', 'Media uploaded successfully'));
  } catch (e) {
    _snack('${_t("تعذر رفع الملف", "Upload failed")}: $e');
  }
}

Future<String?> _getCurrentCoordinatesText() async {
  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    _snack(_t('يرجى تشغيل خدمة الموقع GPS في الهاتف', 'Please enable GPS location service'));
    return null;
  }
  final permOk = await _ensurePermission(Permission.locationWhenInUse);
  if (!permOk) return null;

  final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  return '${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
}

Future<void> _pickContactIntoFriendFields() async {
  final permOk = await _ensurePermission(Permission.contacts);
  if (!permOk) return;

  final contact = await FlutterContacts.openExternalPick();
  if (contact == null) return;

  final full = await FlutterContacts.getContact(contact.id, withProperties: true);
  final phone = full?.phones.isNotEmpty == true ? full!.phones.first.number : '';
  final name = full?.displayName ?? '';

  if (!mounted) return;
  setState(() {
    if (name.isNotEmpty) _friendNameCtrl.text = name;
    if (phone.isNotEmpty) _friendPhoneCtrl.text = phone;
  });
}
Wrap(
  spacing: 8,
  runSpacing: 6,
  children: [
    OutlinedButton.icon(
      onPressed: () => unawaited(_pickAndUploadMedia(isVideo: false, fromCamera: false)),
      icon: const Icon(Icons.photo_library, size: 18),
      label: Text(_t('صورة من المعرض', 'Gallery Photo')),
    ),
    OutlinedButton.icon(
      onPressed: () => unawaited(_pickAndUploadMedia(isVideo: false, fromCamera: true)),
      icon: const Icon(Icons.camera_alt, size: 18),
      label: Text(_t('تصوير كاميرا', 'Camera')),
    ),
    OutlinedButton.icon(
      onPressed: () => unawaited(_pickAndUploadMedia(isVideo: true, fromCamera: false)),
      icon: const Icon(Icons.video_library, size: 18),
      label: Text(_t('فيديو', 'Video')),
    ),
  ],
),
OutlinedButton.icon(
  onPressed: () => unawaited(_pickContactIntoFriendFields()),
  icon: const Icon(Icons.contacts, size: 18),
  label: Text(_t('اختيار من جهات الاتصال', 'Pick from Contacts')),
),
TextButton.icon(
  onPressed: () async {
    final coords = await _getCurrentCoordinatesText();
    if (coords != null && mounted) {
      setState(() => _pickupCtrl.text = coords);
    }
  },
  icon: const Icon(Icons.my_location, size: 18),
  label: Text(_t('تحديد موقعي GPS', 'Use Current GPS')),
),
