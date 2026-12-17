import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String kSupabaseUrl = 'https://bdbdimphbrsezftindck.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_Zik6vfMWUdxgdws1wrshjg_GeiJiqcq';
const String kAdminControllerPhone = '01012055498';
const String kMediaBucketName = 'eg_masr_media';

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

  final ImagePicker _imagePicker = ImagePicker();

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
  final TextEditingController _topupAmtCtrl = TextEditingController(text: '250');
  String _transferMode = 'qr';
  final List<dynamic> _transactions = [];

  String _rideType = 'motorcycle';
  final TextEditingController _pickupCtrl = TextEditingController();
  final TextEditingController _dropoffCtrl = TextEditingController();
  final TextEditingController _kmCtrl = TextEditingController(text: '10');
  final TextEditingController _agreedPriceCtrl = TextEditingController(text: '350');
  final List<dynamic> _rides = [];

  // متابعة الباص
  final TextEditingController _busCodeCtrl = TextEditingController(text: 'BUS-101');
  final TextEditingController _busRouteCtrl = TextEditingController(text: 'العاشر من رمضان - القاهرة');
  final TextEditingController _busStopCtrl = TextEditingController(text: 'المحطة الرئيسية');
  final List<dynamic> _busRoutes = [];

  // دفع الفواتير
  String _billType = 'electricity';
  final TextEditingController _billSubscriberCtrl = TextEditingController();
  final TextEditingController _billAmountCtrl = TextEditingController(text: '150');
  final List<dynamic> _billPayments = [];

  // الخدمات الحكومية
  String _govServiceType = 'civil_record';
  final TextEditingController _govRefCtrl = TextEditingController();
  final TextEditingController _govDetailsCtrl = TextEditingController();
  final List<dynamic> _govRequests = [];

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
          _loadBusRoutes(),
          _loadBillPayments(),
          _loadGovRequests(),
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
    _topupAmtCtrl.dispose();
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    _kmCtrl.dispose();
    _agreedPriceCtrl.dispose();
    _busCodeCtrl.dispose();
    _busRouteCtrl.dispose();
    _busStopCtrl.dispose();
    _billSubscriberCtrl.dispose();
    _billAmountCtrl.dispose();
    _govRefCtrl.dispose();
    _govDetailsCtrl.dispose();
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
      final cleanPhone = _userPhone.replaceAll(RegExp(r'\D'), '');
      final path = 'media/${cleanPhone.isEmpty ? "user" : cleanPhone}/${DateTime.now().millisecondsSinceEpoch}.$ext';

      await Supabase.instance.client.storage
          .from(kMediaBucketName)
          .uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));

      final publicUrl = Supabase.instance.client.storage
          .from(kMediaBucketName)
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

  Future<void> _topUpWallet() async {
    final amt = double.tryParse(_topupAmtCtrl.text.trim()) ?? 0;
    if (amt <= 0) {
      _snack(_t('أدخل مبلغ شحن صحيح', 'Enter a valid top-up amount'));
      return;
    }
    final newBal = _balance + amt;
    try {
      final db = Supabase.instance.client;
      if (_walletId != null) {
        await db.from('wallets').update({'balance': newBal}).eq('id', _walletId!);
        await db.from('wallet_transactions').insert({
          'wallet_id': _walletId,
          'type': 'top_up',
          'amount': amt,
          'note': _t('شحن محفظة فوري', 'Instant wallet top-up'),
        });
      }
      if (!mounted) return;
      setState(() {
        _balance = newBal;
        _notifications.insert(0, '${_t("شحن محفظة", "Top-up")}: +$amt ${_t("ج.م", "EGP")}');
      });
      await _loadWallet();
      _snack(_t('تم شحن المحفظة بنجاح', 'Wallet topped up successfully'));
    } catch (e) {
      _snack('${_t("تعذر الشحن", "Top-up failed")}: $e');
    }
  }

  Future<void> _loadBusRoutes() async {
    try {
      final rows = await Supabase.instance.client
          .from('bus_routes')
          .select()
          .order('created_at', ascending: false)
          .limit(15);
      if (!mounted) return;
      setState(() {
        _busRoutes
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _trackOrAddBusRoute() async {
    final code = _busCodeCtrl.text.trim();
    final route = _busRouteCtrl.text.trim();
    final stop = _busStopCtrl.text.trim();
    if (code.isEmpty || route.isEmpty) {
      _snack(_t('أدخل كود الباص وخط السير', 'Enter bus code and route'));
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('bus_routes')
          .insert({
            'user_phone': _userPhone,
            'bus_code': code,
            'route_name': route,
            'current_stop': stop.isEmpty ? _t('نقطة الانطلاق', 'Departure') : stop,
            'next_stop': _t('المحطة التالية', 'Next stop'),
            'eta_minutes': 8,
            'status': 'en_route',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _busRoutes.insert(0, row);
        _notifications.insert(0, '${_t("متابعة باص", "Bus tracking")}: $code ($route)');
      });
      _snack(_t('تم تحديث متابعة الباص', 'Bus tracking updated'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadBillPayments() async {
    try {
      final rows = await Supabase.instance.client
          .from('bill_payments')
          .select()
          .eq('user_phone', _userPhone)
          .order('created_at', ascending: false)
          .limit(15);
      if (!mounted) return;
      setState(() {
        _billPayments
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _payBill() async {
    final sub = _billSubscriberCtrl.text.trim();
    final amt = double.tryParse(_billAmountCtrl.text.trim()) ?? 0;
    if (sub.isEmpty || amt <= 0) {
      _snack(_t('أدخل رقم المشترك وقيمة الفاتورة', 'Enter subscriber number and amount'));
      return;
    }
    if (amt > _balance) {
      _snack(_t('الرصيد غير كافٍ لدفع الفاتورة', 'Insufficient balance for bill payment'));
      return;
    }
    final allowed = await _confirmTransferPin(amt);
    if (!allowed) {
      _snack(_t('تم إلغاء الدفع أو رمز PIN غير صحيح', 'Cancelled or wrong PIN'));
      return;
    }
    final refNo = 'BILL-${DateTime.now().millisecondsSinceEpoch % 1000000}';
    final newBal = _balance - amt;
    try {
      final db = Supabase.instance.client;
      if (_walletId != null) {
        await db.from('wallets').update({'balance': newBal}).eq('id', _walletId!);
        await db.from('wallet_transactions').insert({
          'wallet_id': _walletId,
          'type': 'bill_payment',
          'amount': amt,
          'note': '$_billType ($sub) • $refNo',
        });
      }
      final row = await db
          .from('bill_payments')
          .insert({
            'user_phone': _userPhone,
            'bill_type': _billType,
            'subscriber_no': sub,
            'amount': amt,
            'reference_no': refNo,
            'status': 'paid',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _balance = newBal;
        _spentToday += amt;
        _spentMonth += amt;
        _billPayments.insert(0, row);
        _billSubscriberCtrl.clear();
        _notifications.insert(0, '${_t("دفع فاتورة", "Bill paid")}: $amt ${_t("ج.م", "EGP")} ($refNo)');
      });
      await _loadWallet();
      _snack('${_t("تم دفع الفاتورة بنجاح", "Bill paid")}: $refNo');
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadGovRequests() async {
    try {
      final rows = await Supabase.instance.client
          .from('gov_requests')
          .select()
          .eq('user_phone', _userPhone)
          .order('created_at', ascending: false)
          .limit(15);
      if (!mounted) return;
      setState(() {
        _govRequests
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _submitGovRequest() async {
    final refText = _govRefCtrl.text.trim();
    final details = _govDetailsCtrl.text.trim();
    if (refText.isEmpty) {
      _snack(_t('أدخل الرقم القومي أو رقم الطلب', 'Enter National ID or request reference'));
      return;
    }
    final code = 'GOV-${DateTime.now().millisecondsSinceEpoch % 1000000}';
    try {
      final row = await Supabase.instance.client
          .from('gov_requests')
          .insert({
            'user_phone': _userPhone,
            'service_type': _govServiceType,
            'national_id_or_ref': refText,
            'details': details,
            'tracking_code': code,
            'status': 'processing',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _govRequests.insert(0, row);
        _govRefCtrl.clear();
        _govDetailsCtrl.clear();
        _notifications.insert(0, '${_t("طلب خدمة حكومية", "Gov service request")}: $code');
      });
      _snack('${_t("تم تسجيل الطلب", "Request submitted")}: $code');
    } catch (e) {
      _snack('$e');
    }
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
      _billPayments.clear();
      _govRequests.clear();
      _regNameCtrl.clear();
      _regPhoneCtrl.clear();
      _regPinCtrl.clear();
    });
    await _saveLocalPreferences();
    await Future.wait([
      _loadWallet(),
      _loadRelations(),
      _loadBookings(),
      _loadBillPayments(),
      _loadGovRequests(),
    ]);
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
              Text('${_t("المبلغ", "Amount")}: ${amount.toStringAsFixed(2)}${_t("ج.م", "EGP")}'),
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
              'note': '$modeLabel ->$target',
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
      _snack(_t('اكتب منشوراً أو أضف وسائط', 'Write a post or add media'));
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
            'reported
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
                  OutlinedButton.icon(
                    onPressed: () => unawaited(_pickContactIntoFriendFields()),
                    icon: const Icon(Icons.contacts, size: 18),
                    label: Text(_t('اختيار من جهات الاتصال', '
