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

  final TextEditingController _busCodeCtrl = TextEditingController(text: 'BUS-101');
  final TextEditingController _busRouteCtrl = TextEditingController(text: 'العاشر من رمضان - القاهرة');
  final TextEditingController _busStopCtrl = TextEditingController(text: 'المحطة الرئيسية');
  final List<dynamic> _busRoutes = [];

  String _billType = 'electricity';
  final TextEditingController _billSubscriberCtrl = TextEditingController();
  final TextEditingController _billAmountCtrl = TextEditingController(text: '150');
  final List<dynamic> _billPayments = [];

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
    return '${pos.latitude.toStringAsFixed(5)},${pos.longitude.toStringAsFixed(5)}';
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
        _notifications.insert(0, '${_t("شحن محفظة", "Top-up")}: +$amt${_t("ج.م", "EGP")}');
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

