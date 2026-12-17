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
  bool _isSubmitting = false;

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
  final TextEditingController _reportTitleCtrl = TextEditingController();
  final TextEditingController _reportDetailsCtrl = TextEditingController();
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
  final TextEditingController _transferPinCtrl = TextEditingController();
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
    _syncControllersFromState();
    _notifications.add(_t('مرحباً بك في EG MASR', 'Welcome to EG MASR'));
    unawaited(_initSession());
  }

  void _syncControllersFromState() {
    _regNameCtrl.text = _userName;
    _regPhoneCtrl.text = _userPhone;
    _regBankCtrl.text = _bankAccount;
    _bioCtrl.text = _userBio;
    _dailyLimCtrl.text = _dailyLimit.toStringAsFixed(0);
    _monthlyLimCtrl.text = _monthlyLimit.toStringAsFixed(0);
  }

  Future<void> _initSession() async {
    await _loadLocalPreferences();
    await _syncTabData(_tab);
  }

  Future<void> _loadLocalPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _lang = prefs.getString('eg_masr_lang') ?? _lang;
        _userName = prefs.getString('eg_masr_user_name') ?? _userName;
        _userPhone = prefs.getString('eg_masr_user_phone') ?? _userPhone;
        _userBio = prefs.getString('eg_masr_user_bio') ?? _userBio;
        _accountRole = prefs.getString('eg_masr_account_role') ?? _accountRole;
        _bankAccount = prefs.getString('eg_masr_bank_account') ?? _bankAccount;
        _dailyLimit = prefs.getDouble('eg_masr_daily_limit') ?? _dailyLimit;
        _monthlyLimit = prefs.getDouble('eg_masr_monthly_limit') ?? _monthlyLimit;
        _spentToday = prefs.getDouble('eg_masr_spent_today') ?? _spentToday;
        _spentMonth = prefs.getDouble('eg_masr_spent_month') ?? _spentMonth;
        _postVisibility = prefs.getString('eg_masr_post_visibility') ?? _postVisibility;
        _allowNonFriendMessages = prefs.getBool('eg_masr_allow_non_friend_msg') ?? _allowNonFriendMessages;
        _notifyTransfers = prefs.getBool('eg_masr_notify_transfers') ?? _notifyTransfers;
        _notifyChats = prefs.getBool('eg_masr_notify_chats') ?? _notifyChats;
        _notifyTrips = prefs.getBool('eg_masr_notify_trips') ?? _notifyTrips;
        _pinHash = prefs.getString('eg_masr_pin_hash') ?? _pinHash;
        _uniqueQrCode = prefs.getString('eg_masr_qr_code') ?? _generateQrCode(_userPhone);
        _syncControllersFromState();
      });
    } catch (_) {}
  }

  Future<void> _saveLocalPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('eg_masr_lang', _lang);
      await prefs.setString('eg_masr_user_name', _userName);
      await prefs.setString('eg_masr_user_phone', _userPhone);
      await prefs.setString('eg_masr_user_bio', _userBio);
      await prefs.setString('eg_masr_account_role', _accountRole);
      await prefs.setString('eg_masr_bank_account', _bankAccount);
      await prefs.setDouble('eg_masr_daily_limit', _dailyLimit);
      await prefs.setDouble('eg_masr_monthly_limit', _monthlyLimit);
      await prefs.setDouble('eg_masr_spent_today', _spentToday);
      await prefs.setDouble('eg_masr_spent_month', _spentMonth);
      await prefs.setString('eg_masr_post_visibility', _postVisibility);
      await prefs.setBool('eg_masr_allow_non_friend_msg', _allowNonFriendMessages);
      await prefs.setBool('eg_masr_notify_transfers', _notifyTransfers);
      await prefs.setBool('eg_masr_notify_chats', _notifyChats);
      await prefs.setBool('eg_masr_notify_trips', _notifyTrips);
      await prefs.setString('eg_masr_pin_hash', _pinHash);
      await prefs.setString('eg_masr_qr_code', _uniqueQrCode);
    } catch (_) {}
  }

  Future<void> _saveAccountAndSecurity() async {
    final name = _regNameCtrl.text.trim();
    final phone = _normalizeLookup(_regPhoneCtrl.text);
    final bio = _bioCtrl.text.trim();
    final bank = _regBankCtrl.text.trim();
    final pin = _regPinCtrl.text.trim();
    final daily = double.tryParse(_dailyLimCtrl.text.trim()) ?? _dailyLimit;
    final monthly = double.tryParse(_monthlyLimCtrl.text.trim()) ?? _monthlyLimit;

    if (name.isEmpty || phone.length < 8) {
      _snack(_t('أدخل اسماً ورقم هاتف صحيحاً', 'Enter a valid name and phone number'));
      return;
    }
    if (daily <= 0 || monthly < daily) {
      _snack(_t('تحقق من حدود التحويل اليومية والشهرية', 'Check daily and monthly limits'));
      return;
    }
    if (pin.isNotEmpty && pin.length < 4) {
      _snack(_t('الرقم السري يجب أن يكون 4 أرقام أو أكثر', 'PIN must be at least 4 characters'));
      return;
    }

    setState(() {
      _userName = name;
      _userPhone = phone;
      if (bio.isNotEmpty) _userBio = bio;
      if (bank.isNotEmpty) _bankAccount = bank;
      _dailyLimit = daily;
      _monthlyLimit = monthly;
      if (pin.isNotEmpty) _pinHash = _hashPin(pin);
      if (_normalizeLookup(phone) == _normalizeLookup(kAdminControllerPhone)) {
        _accountRole = 'admin';
      }
      _regPinCtrl.clear();
    });

    await _saveLocalPreferences();
    await _loadWallet();
    _snack(_t('تم حفظ بيانات الحساب والأمان بنجاح', 'Account and security settings saved'));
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
    _reportTitleCtrl.dispose();
    _reportDetailsCtrl.dispose();
    _roomTitleCtrl.dispose();
    _roomMembersCtrl.dispose();
    _chatMsgCtrl.dispose();
    _transferTargetCtrl.dispose();
    _transferAmtCtrl.dispose();
    _topupAmtCtrl.dispose();
    _transferPinCtrl.dispose();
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

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : _fbBlue,
      ),
    );
  }

  Future<bool> _ensurePermission(Permission permission) async {
    final status = await permission.status;
    if (status.isGranted) return true;
    final result = await permission.request();
    if (result.isGranted) return true;
    if (result.isPermanentlyDenied) {
      _snack(_t('يرجى تفعيل الصلاحية من إعدادات الهاتف', 'Please enable permission in device settings'), isError: true);
      await openAppSettings();
    }
    return false;
  }

  Future<void> _pickAndUploadMedia({required bool isVideo, bool fromCamera = false}) async {
    if (_isSubmitting) return;
    final permOk = fromCamera
        ? await _ensurePermission(Permission.camera)
        : await _ensurePermission(isVideo ? Permission.videos : Permission.photos);
    if (!permOk) return;
    final XFile? file = isVideo
        ? await _imagePicker.pickVideo(source: fromCamera ? ImageSource.camera : ImageSource.gallery)
        : await _imagePicker.pickImage(source: fromCamera ? ImageSource.camera : ImageSource.gallery, imageQuality: 80);
    if (file == null) return;
    setState(() => _isSubmitting = true);
    try {
      final bytes = await file.readAsBytes();
      final ext = file.name.contains('.') ? file.name.split('.').last.toLowerCase() : (isVideo ? 'mp4' : 'jpg');
      final cleanPhone = _userPhone.replaceAll(RegExp(r'\D'), '');
      final path = 'media/${cleanPhone.isEmpty ? "user" : cleanPhone}/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await Supabase.instance.client.storage
          .from(kMediaBucketName)
          .uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
      final publicUrl = Supabase.instance.client.storage.from(kMediaBucketName).getPublicUrl(path);
      if (!mounted) return;
      setState(() {
        _postType = isVideo ? 'video' : 'image';
        _postMediaCtrl.text = publicUrl;
      });
      _snack(_t('تم رفع الملف بنجاح', 'Media uploaded successfully'));
    } catch (e) {
      _snack('${_t("تعذر رفع الملف", "Upload failed")}: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<String?> _getCurrentCoordinatesText() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _snack(_t('يرجى تشغيل خدمة الموقع GPS في الهاتف', 'Please enable GPS location service'), isError: true);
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

  Future<void> _loadPosts() async {
    try {
      final rows = await Supabase.instance.client
          .from('posts')
          .select()
          .order('created_at', ascending: false)
          .limit(25);
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _createPost() async {
    if (_isSubmitting) return;
    final content = _postCtrl.text.trim();
    final mediaUrl = _postMediaCtrl.text.trim();
    if (content.isEmpty && mediaUrl.isEmpty) {
      _snack(_t('اكتب منشوراً أو أضف رابط وسائط', 'Write a post or attach media URL'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('posts')
          .insert({
            'author_name': _userName,
            'author_phone': _userPhone,
            'content': content,
            'media_url': mediaUrl.isEmpty ? null : mediaUrl,
            'post_type': _postType,
            'visibility': _postVisibility,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _posts.insert(0, row);
        _postCtrl.clear();
        _postMediaCtrl.clear();
        _postType = 'text';
        _notifications.insert(0, _t('تم نشر منشورك بنجاح', 'Your post has been published'));
      });
      _snack(_t('تم النشر', 'Published'));
    } catch (e) {
      _snack('${_t("تعذر النشر", "Post failed")}: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadRelations() async {
    try {
      final rows = await Supabase.instance.client
          .from('relations')
          .select()
          .eq('owner_phone', _normalizeLookup(_userPhone))
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _relations
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _addRelation() async {
    if (_isSubmitting) return;
    final name = _friendNameCtrl.text.trim();
    final phone = _normalizeLookup(_friendPhoneCtrl.text);
    if (phone.isEmpty) {
      _snack(_t('أدخل رقم الهاتف', 'Enter phone number'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('relations')
          .insert({
            'owner_phone': _normalizeLookup(_userPhone),
            'friend_name': name.isEmpty ? phone : name,
            'friend_phone': phone,
            'status': 'connected',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _relations.insert(0, row);
        _friendNameCtrl.clear();
        _friendPhoneCtrl.clear();
      });
      _snack(_t('تمت الإضافة', 'Added'));
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadReports() async {
    try {
      final rows = await Supabase.instance.client
          .from('admin_reports')
          .select()
          .order('created_at', ascending: false)
          .limit(20);
      if (!mounted) return;
      setState(() {
        _adminReports
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _submitAdminReport() async {
    if (_isSubmitting) return;
    final title = _reportTitleCtrl.text.trim();
    final details = _reportDetailsCtrl.text.trim();
    if (title.isEmpty && details.isEmpty) {
      _snack(_t('أدخل عنوان البلاغ أو تفاصيله', 'Enter report title or details'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('admin_reports')
          .insert({
            'reporter_phone': _normalizeLookup(_userPhone),
            'title': title.isEmpty ? _t('بلاغ مستخدم', 'User Report') : title,
            'details': details,
            'status': 'open',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _adminReports.insert(0, row);
        _reportTitleCtrl.clear();
        _reportDetailsCtrl.clear();
      });
      _snack(_t('تم إرسال البلاغ للإدارة', 'Report sent to admin'));
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadRooms() async {
    try {
      final rows = await Supabase.instance.client
          .from('chat_rooms')
          .select()
          .order('created_at', ascending: false)
          .limit(20);
      if (!mounted) return;
      setState(() {
        _rooms
          ..clear()
          ..addAll(_asList(rows));
        if (_activeRoomId == null && _rooms.isNotEmpty) {
          _activeRoomId = '${_rooms.first['id']}';
        }
      });
      if (_activeRoomId != null) {
        await _openRoom(_activeRoomId!);
      }
    } catch (_) {}
  }

  Future<void> _createRoom() async {
    if (_isSubmitting) return;
    final title = _roomTitleCtrl.text.trim();
    if (title.isEmpty) {
      _snack(_t('أدخل اسم الغرفة أو المحادثة', 'Enter room or chat title'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('chat_rooms')
          .insert({
            'title': title,
            'room_type': _roomType,
            'created_by_phone': _normalizeLookup(_userPhone),
            'members': _roomMembersCtrl.text.trim(),
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _rooms.insert(0, row);
        _activeRoomId = '${row['id']}';
        _roomTitleCtrl.clear();
        _roomMembersCtrl.clear();
      });
      await _openRoom('${row['id']}');
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openRoom(String roomId) async {
    _activeRoomId = roomId;
    await _messagesChannel?.unsubscribe();
    try {
      final rows = await Supabase.instance.client
          .from('chat_messages')
          .select()
          .eq('room_id', roomId)
          .order('created_at', ascending: true)
          .limit(50);
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}

    _messagesChannel = Supabase.instance.client
        .channel('public:chat_messages:$roomId')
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
            setState(() => _messages.add(payload.newRecord));
          },
        )
        .subscribe();
  }

  Future<void> _sendChatMessage() async {
    if (_isSubmitting) return;
    final text = _chatMsgCtrl.text.trim();
    if (text.isEmpty || _activeRoomId == null) return;
    setState(() => _isSubmitting = true);
    try {
      await Supabase.instance.client.from('chat_messages').insert({
        'room_id': _activeRoomId,
        'sender_phone': _normalizeLookup(_userPhone),
        'sender_name': _userName,
        'body': text,
      });
      if (!mounted) return;
      _chatMsgCtrl.clear();
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadWallet() async {
    try {
      final cleanPhone = _normalizeLookup(_userPhone);
      final existing = await Supabase.instance.client
          .from('wallets')
          .select()
          .eq('owner_phone', cleanPhone)
          .maybeSingle();
      if (existing != null) {
        if (!mounted) return;
        setState(() {
          _walletId = '${existing['id']}';
          _balance = (existing['balance'] as num?)?.toDouble() ?? _balance;
        });
      } else {
        final created = await Supabase.instance.client
            .from('wallets')
            .insert({
              'owner_phone': cleanPhone,
              'owner_name': _userName,
              'balance': _balance,
              'qr_code': _uniqueQrCode,
            })
            .select()
            .single();
        if (!mounted) return;
        setState(() {
          _walletId = '${created['id']}';
          _balance = (created['balance'] as num?)?.toDouble() ?? _balance;
        });
      }
      if (_walletId != null) {
        final txRows = await Supabase.instance.client
            .from('wallet_transactions')
            .select()
            .eq('wallet_id', _walletId!)
            .order('created_at', ascending: false)
            .limit(15);
        if (!mounted) return;
        setState(() {
          _transactions
            ..clear()
            ..addAll(_asList(txRows));
        });
      }
    } catch (_) {}
  }

  Future<void> _topUpWallet() async {
    if (_isSubmitting) return;
    final amt = double.tryParse(_topupAmtCtrl.text.trim()) ?? 0;
    if (amt <= 0) {
      _snack(_t('أدخل مبلغ شحن صحيح', 'Enter a valid top-up amount'), isError: true);
      return;
    }
    final newBal = _balance + amt;
    setState(() => _isSubmitting = true);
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
        if (_notifyTransfers) {
          _notifications.insert(0, '${_t("شحن محفظة", "Top-up")}: +$amt ${_t("ج.م", "EGP")}');
        }
      });
      await _loadWallet();
      _snack(_t('تم شحن المحفظة بنجاح', 'Wallet topped up successfully'));
    } catch (e) {
      _snack('${_t("تعذر الشحن", "Top-up failed")}: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _sendTransfer() async {
    if (_isSubmitting) return;
    final target = _transferTargetCtrl.text.trim();
    final amt = double.tryParse(_transferAmtCtrl.text.trim()) ?? 0;
    final pin = _transferPinCtrl.text.trim();

    if (target.isEmpty || amt <= 0) {
      _snack(_t('أدخل المستلم والمبلغ الصحيح', 'Enter recipient and valid amount'), isError: true);
      return;
    }
    if (pin.isNotEmpty && _hashPin(pin) != _pinHash) {
      _snack(_t('الرقم السري غير صحيح', 'Incorrect PIN'), isError: true);
      return;
    }
    if (amt > _balance) {
      _snack(_t('الرصيد غير كافٍ', 'Insufficient balance'), isError: true);
      return;
    }
    if (amt > _dailyLimit || (_spentToday + amt) > _dailyLimit) {
      _snack(_t('تجاوزت الحد اليومي للتحويل', 'Daily transfer limit exceeded'), isError: true);
      return;
    }
    if (amt > _monthlyLimit || (_spentMonth + amt) > _monthlyLimit) {
      _snack(_t('تجاوزت الحد الشهري للتحويل', 'Monthly transfer limit exceeded'), isError: true);
      return;
    }

    final newBal = _balance - amt;
    setState(() => _isSubmitting = true);
    try {
      final db = Supabase.instance.client;
      if (_walletId != null) {
        await db.from('wallets').update({'balance': newBal}).eq('id', _walletId!);
        await db.from('wallet_transactions').insert({
          'wallet_id': _walletId,
          'type': 'transfer_out',
          'amount': amt,
          'note': '${_t("تحويل عبر", "Transfer via")} $_transferMode -> $target',
        });
      }
      if (!mounted) return;
      setState(() {
        _balance = newBal;
        _spentToday += amt;
        _spentMonth += amt;
        _transferTargetCtrl.clear();
        _transferPinCtrl.clear();
        if (_notifyTransfers) {
          _notifications.insert(0, '${_t("تحويل", "Transfer")}: -$amt ${_t("ج.م", "EGP")} ($target)');
        }
      });
      await _saveLocalPreferences();
      await _loadWallet();
      _snack(_t('تم إرسال التحويل بنجاح', 'Transfer sent successfully'));
    } catch (e) {
      _snack('${_t("تعذر التحويل", "Transfer failed")}: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadRides() async {
    try {
      final rows = await Supabase.instance.client
          .from('rides')
          .select()
          .order('created_at', ascending: false)
          .limit(15);
      if (!mounted) return;
      setState(() {
        _rides
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _createRide() async {
    if (_isSubmitting) return;
    final pickup = _pickupCtrl.text.trim();
    final dropoff = _dropoffCtrl.text.trim();
    final price = double.tryParse(_agreedPriceCtrl.text.trim()) ?? 0;
    if (pickup.isEmpty || dropoff.isEmpty || price <= 0) {
      _snack(_t('أدخل نقطة الانطلاق والوجهة والسعر', 'Enter pickup, dropoff, and price'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('rides')
          .insert({
            'rider_phone': _normalizeLookup(_userPhone),
            'ride_type': _rideType,
            'pickup': pickup,
            'dropoff': dropoff,
            'distance_km': double.tryParse(_kmCtrl.text.trim()) ?? 10,
            'agreed_price': price,
            'status': 'requested',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _rides.insert(0, row);
        _pickupCtrl.clear();
        _dropoffCtrl.clear();
        if (_notifyTrips) {
          _notifications.insert(0, '${_t("طلب مشوار", "Ride")}: $pickup -> $dropoff');
        }
      });
      _snack(_t('تم تسجيل طلب المشوار', 'Ride request created'));
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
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
    if (_isSubmitting) return;
    final code = _busCodeCtrl.text.trim();
    final route = _busRouteCtrl.text.trim();
    final stop = _busStopCtrl.text.trim();
    if (code.isEmpty || route.isEmpty) {
      _snack(_t('أدخل كود الباص وخط السير', 'Enter bus code and route'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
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
        if (_notifyTrips) {
          _notifications.insert(0, '${_t("متابعة باص", "Bus tracking")}: $code ($route)');
        }
      });
      _snack(_t('تم تحديث متابعة الباص', 'Bus tracking updated'));
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadBillPayments() async {
    try {
      final rows = await Supabase.instance.client
          .from('bill_payments')
          .select()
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
    if (_isSubmitting) return;
    final sub = _billSubscriberCtrl.text.trim();
    final amt = double.tryParse(_billAmountCtrl.text.trim()) ?? 0;
    if (sub.isEmpty || amt <= 0) {
      _snack(_t('أدخل رقم المشترك والمبلغ', 'Enter subscriber number and amount'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('bill_payments')
          .insert({
            'user_phone': _normalizeLookup(_userPhone),
            'bill_type': _billType,
            'subscriber_code': sub,
            'amount': amt,
            'status': 'paid',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _billPayments.insert(0, row);
        _billSubscriberCtrl.clear();
      });
      _snack(_t('تم تسجيل سداد الفاتورة', 'Bill payment recorded'));
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadGovRequests() async {
    try {
      final rows = await Supabase.instance.client
          .from('gov_requests')
          .select()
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
    if (_isSubmitting) return;
    final ref = _govRefCtrl.text.trim();
    final details = _govDetailsCtrl.text.trim();
    if (ref.isEmpty && details.isEmpty) {
      _snack(_t('أدخل رقم المرجع أو تفاصيل الطلب', 'Enter reference number or request details'), isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('gov_requests')
          .insert({
            'user_phone': _normalizeLookup(_userPhone),
            'service_type': _govServiceType,
            'reference_code': ref,
            'details': details,
            'status': 'submitted',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _govRequests.insert(0, row);
        _govRefCtrl.clear();
        _govDetailsCtrl.clear();
      });
      _snack(_t('تم إرسال الطلب الحكومي', 'Government request submitted'));
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _loadBookings() async {
    try {
      final rows = await Supabase.instance.client
          .from('bookings')
          .select()
          .order('created_at', ascending: false)
          .limit(15);
      if (!mounted) return;
      setState(() {
        _bookings
          ..clear()
          ..addAll(_asList(rows));
      });
    } catch (_) {}
  }

  Future<void> _createBooking(Map<String, dynamic> venue) async {
    if (_isSubmitting) return;
    final guests = int.tryParse(_bookingGuestsCtrl.text.trim()) ?? 1;
    setState(() => _isSubmitting = true);
    try {
      final row = await Supabase.instance.client
          .from('bookings')
          .insert({
            'user_phone': _normalizeLookup(_userPhone),
            'venue_id': venue['id'],
            'venue_name': _isAr ? venue['name_ar'] : venue['name_en'],
            'category': venue['category'],
            'booking_date': _bookingDateCtrl.text.trim(),
            'guests': guests,
            'notes': _bookingNotesCtrl.text.trim(),
            'status': 'confirmed',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _bookings.insert(0, row);
        _bookingNotesCtrl.clear();
      });
      _snack(_t('تم تأكيد الحجز', 'Booking confirmed'));
    } catch (e) {
      _snack('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _normalizeLookup(_userPhone) == _normalizeLookup(kAdminControllerPhone) || _accountRole == 'admin';
    return Directionality(
      textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: _fbBlue,
          foregroundColor: Colors.white,
          title: Row(
            children: [
              const Text('EG MASR', style: TextStyle(fontWeight: FontWeight.bold)),
              if (isAdmin) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(8)),
                  child: Text(_t('إدارة', 'ADMIN'), style: const TextStyle(fontSize: 11)),
                ),
              ],
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.language),
              tooltip: _t('تغيير اللغة', 'Switch Language'),
              onPressed: () async {
                setState(() => _lang = _isAr ? 'en' : 'ar');
                await _saveLocalPreferences();
              },
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: _t('تحديث', 'Refresh'),
              onPressed: () => _syncTabData(_tab),
            ),
          ],
        ),
        body: _isBusy && _posts.isEmpty && _rooms.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : IndexedStack(
                index: _tab,
                children: [
                  _buildCommunityTab(),
                  _buildChatTab(),
                  _buildServicesTab(),
                ],
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (idx) async {
            setState(() => _tab = idx);
            await _syncTabData(idx);
          },
          destinations: [
            NavigationDestination(icon: const Icon(Icons.dynamic_feed), label: _t('المجتمع', 'Feed')),
            NavigationDestination(icon: const Icon(Icons.chat_bubble), label: _t('الدردشة', 'Chat')),
            NavigationDestination(icon: const Icon(Icons.account_balance_wallet), label: _t('المحفظة والخدمات', 'Wallet & Services')),
          ],
        ),
      ),
    );
  }

  Widget _buildCommunityTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text(_t('المنشورات', 'Feed')),
              selected: _feedSection == 'feed',
              onSelected: (_) => setState(() => _feedSection = 'feed'),
            ),
            ChoiceChip(
              label: Text(_t('العلاقات', 'Relations')),
              selected: _feedSection == 'relations',
              onSelected: (_) => setState(() => _feedSection = 'relations'),
            ),
            ChoiceChip(
              label: Text(_t('الإشعارات', 'Alerts (${_notifications.length})')),
              selected: _feedSection == 'alerts',
              onSelected: (_) => setState(() => _feedSection = 'alerts'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_feedSection == 'feed') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _postCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: _t('بماذا تفكر يا $_userName؟', 'What is on your mind, $_userName?'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _postMediaCtrl,
                    decoration: InputDecoration(
                      labelText: _t('رابط صورة أو فيديو (اختياري)', 'Image or video URL (optional)'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(_t('الخصوصية:', 'Visibility:')),
                      const SizedBox(width: 8),
                      DropdownButton<String>(
                        value: _postVisibility,
                        items: [
                          DropdownMenuItem(value: 'all', child: Text(_t('الكل', 'Public'))),
                          DropdownMenuItem(value: 'friends', child: Text(_t('الأصدقاء', 'Friends'))),
                        ],
                        onChanged: (v) => setState(() => _postVisibility = v ?? 'all'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _pickAndUploadMedia(isVideo: false),
                        icon: const Icon(Icons.photo),
                        label: Text(_t('رفع صورة', 'Upload Image')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickAndUploadMedia(isVideo: true),
                        icon: const Icon(Icons.videocam),
                        label: Text(_t('رفع فيديو', 'Upload Video')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final coords = await _getCurrentCoordinatesText();
                          if (coords != null) {
                            _postCtrl.text = '${_postCtrl.text} 📍 $coords'.trim();
                          }
                        },
                        icon: const Icon(Icons.my_location),
                        label: Text(_t('موقعي', 'Location')),
                      ),
                      FilledButton.icon(
                        onPressed: _createPost,
                        icon: const Icon(Icons.send),
                        label: Text(_t('نشر', 'Post')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ..._posts.map((raw) {
            final post = raw is Map ? raw : <String, dynamic>{};
            final id = '${post['id'] ?? ''}';
            final liked = _likedIds.contains(id);
            final saved = _savedIds.contains(id);
            final mediaUrl = '${post['media_url'] ?? ''}';
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${post['author_name'] ?? _userName}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    if ('${post['content'] ?? ''}'.isNotEmpty) Text('${post['content']}'),
                    if (_isValidHttpUrl(mediaUrl)) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          mediaUrl,
                          height: 190,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Text(mediaUrl),
                        ),
                      ),
                    ],
                    const Divider(),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => setState(() {
                            if (liked) {
                              _likedIds.remove(id);
                            } else {
                              _likedIds.add(id);
                            }
                          }),
                          icon: Icon(liked ? Icons.thumb_up : Icons.thumb_up_outlined),
                          label: Text(_t('إعجاب', 'Like')),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() {
                            if (saved) {
                              _savedIds.remove(id);
                            } else {
                              _savedIds.add(id);
                            }
                          }),
                          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                          label: Text(_t('حفظ', 'Save')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ] else if (_feedSection == 'relations') ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  TextField(
                    controller: _friendNameCtrl,
                    decoration: InputDecoration(labelText: _t('الاسم', 'Name'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _friendPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(labelText: _t('رقم الهاتف', 'Phone'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickContactIntoFriendFields,
                        icon: const Icon(Icons.contacts),
                        label: Text(_t('من جهات الاتصال', 'From Contacts')),
                      ),
                      FilledButton(onPressed: _addRelation, child: Text(_t('إضافة', 'Add'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          ..._relations.map((r) => Card(
                child: ListTile(
                  leading: const Icon(Icons.person),
                  title: Text('${r['friend_name'] ?? ''}'),
                  subtitle: Text('${r['friend_phone'] ?? ''}'),
                ),
              )),
        ] else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_t('إرسال بلاغ للإدارة', 'Send Admin Report'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reportTitleCtrl,
                    decoration: InputDecoration(labelText: _t('عنوان البلاغ', 'Report title'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reportDetailsCtrl,
                    decoration: InputDecoration(labelText: _t('تفاصيل البلاغ', 'Report details'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonal(onPressed: _submitAdminReport, child: Text(_t('إرسال بلاغ', 'Submit Report'))),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ..._notifications.map((n) => Card(child: ListTile(leading: const Icon(Icons.notifications), title: Text(n)))),
          if (_adminReports.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_t('بلاغات الإدارة', 'Admin Reports'), style: const TextStyle(fontWeight: FontWeight.bold)),
            ..._adminReports.map(
              (rep) => Card(
                child: ListTile(
                  title: Text('${rep['title'] ?? rep['id'] ?? ''}'),
                  subtitle: Text('${rep['details'] ?? ''}'),
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildChatTab() {
    return Column(
      children: [
        Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: _roomTitleCtrl,
                  decoration: InputDecoration(labelText: _t('اسم غرفة أو محادثة جديدة', 'New room or chat title'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _roomMembersCtrl,
                  decoration: InputDecoration(labelText: _t('أرقام الأعضاء (اختياري)', 'Members phones (optional)'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    DropdownButton<String>(
                      value: _roomType,
                      items: [
                        DropdownMenuItem(value: 'direct', child: Text(_t('مباشرة', 'Direct'))),
                        DropdownMenuItem(value: 'group', child: Text(_t('مجموعة', 'Group'))),
                      ],
                      onChanged: (v) => setState(() => _roomType = v ?? 'direct'),
                    ),
                    const Spacer(),
                    FilledButton(onPressed: _createRoom, child: Text(_t('إنشاء غرفة', 'Create Room'))),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _rooms.length,
            itemBuilder: (_, i) {
              final room = _rooms[i];
              final id = '${room['id']}';
              final selected = id == _activeRoomId;
              return Padding(
                padding: const EdgeInsets.only(left: 8),
                child: ChoiceChip(
                  label: Text('${room['title'] ?? id}'),
                  selected: selected,
                  onSelected: (_) => _openRoom(id),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final m = _messages[i];
              final isMine = _normalizeLookup('${m['sender_phone'] ?? ''}') == _normalizeLookup(_userPhone);
              return Align(
                alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                child: Card(
                  color: isMine ? _fbBlue.withValues(alpha: 0.12) : Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${m['sender_name'] ?? m['sender_phone'] ?? ''}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text('${m['body'] ?? ''}'),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatMsgCtrl,
                  decoration: InputDecoration(hintText: _t('اكتب رسالة...', 'Type a message...'), border: const OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _sendChatMessage, icon: const Icon(Icons.send)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServicesTab() {
    final filteredVenues = _venueCatFilter == 'all'
        ? _venues
        : _venues.where((v) => v['category'] == _venueCatFilter).toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: _green,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_t('رصيد المحفظة', 'Wallet Balance'), style: const TextStyle(color: Colors.white70)),
                Text(
                  '${_balance.toStringAsFixed(2)} ${_t("ج.م", "EGP")}',
                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text('QR: $_uniqueQrCode', style: const TextStyle(color: Colors.white)),
                const SizedBox(height: 4),
                Text(
                  '${_t("الحد اليومي", "Daily")}: ${_dailyLimit.toStringAsFixed(0)} | ${_t("الحد الشهري", "Monthly")}: ${_monthlyLimit.toStringAsFixed(0)}',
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
                Text(_t('شحن وتحويل الرصيد', 'Top-up & Transfer'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _topupAmtCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('مبلغ الشحن', 'Top-up amount'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _topUpWallet, child: Text(_t('شحن', 'Top Up'))),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _transferTargetCtrl,
                  decoration: InputDecoration(labelText: _t('رقم المستلم أو كود QR', 'Recipient phone or QR'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _transferPinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: _t('الرقم السري للتأكيد (اختياري)', 'PIN to confirm (optional)'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _transferAmtCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('مبلغ التحويل', 'Transfer amount'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _transferMode,
                      items: const [
                        DropdownMenuItem(value: 'qr', child: Text('QR')),
                        DropdownMenuItem(value: 'phone', child: Text('Phone')),
                      ],
                      onChanged: (v) => setState(() => _transferMode = v ?? 'qr'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _sendTransfer, child: Text(_t('تحويل', 'Send'))),
                  ],
                ),
                ..._transactions.take(5).map((tx) => ListTile(
                      dense: true,
                      title: Text('${tx['note'] ?? tx['type'] ?? ''}'),
                      trailing: Text('${tx['amount'] ?? ''}'),
                    )),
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
                Text(_t('المشاوير ومتابعة الباصات', 'Rides & Bus Tracking'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _pickupCtrl,
                  decoration: InputDecoration(labelText: _t('نقطة الانطلاق', 'Pickup'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _dropoffCtrl,
                  decoration: InputDecoration(labelText: _t('الوجهة', 'Dropoff'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _agreedPriceCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('السعر المتفق عليه', 'Agreed price'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _rideType,
                      items: [
                        DropdownMenuItem(value: 'motorcycle', child: Text(_t('موتوسيكل', 'Moto'))),
                        DropdownMenuItem(value: 'car', child: Text(_t('سيارة', 'Car'))),
                      ],
                      onChanged: (v) => setState(() => _rideType = v ?? 'motorcycle'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _createRide, child: Text(_t('طلب مشوار', 'Book Ride'))),
                  ],
                ),
                ..._rides.take(3).map((rd) => ListTile(
                      dense: true,
                      title: Text('${rd['pickup'] ?? ''} -> ${rd['dropoff'] ?? ''}'),
                      subtitle: Text('${rd['agreed_price'] ?? ''} ${_t("ج.م", "EGP")} (${rd['status'] ?? ''})'),
                    )),
                const Divider(height: 20),
                TextField(
                  controller: _busCodeCtrl,
                  decoration: InputDecoration(labelText: _t('كود الباص', 'Bus Code'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _busRouteCtrl,
                  decoration: InputDecoration(labelText: _t('خط السير', 'Route Name'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(onPressed: _trackOrAddBusRoute, child: Text(_t('متابعة / إضافة خط باص', 'Track / Add Bus Route'))),
                ..._busRoutes.take(4).map((b) => ListTile(
                      dense: true,
                      title: Text('${b['bus_code'] ?? ''} — ${b['route_name'] ?? ''}'),
                      subtitle: Text('${b['current_stop'] ?? ''} (${b['status'] ?? ''})'),
                    )),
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
                Text(_t('الفواتير والخدمات الحكومية', 'Bills & Gov Services'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _billSubscriberCtrl,
                  decoration: InputDecoration(labelText: _t('رقم المشترك / العداد', 'Subscriber code'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _billAmountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('قيمة الفاتورة', 'Bill amount'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _billType,
                      items: [
                        DropdownMenuItem(value: 'electricity', child: Text(_t('كهرباء', 'Electric'))),
                        DropdownMenuItem(value: 'water', child: Text(_t('مياه', 'Water'))),
                        DropdownMenuItem(value: 'gas', child: Text(_t('غاز', 'Gas'))),
                      ],
                      onChanged: (v) => setState(() => _billType = v ?? 'electricity'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(onPressed: _payBill, child: Text(_t('سداد', 'Pay'))),
                  ],
                ),
                ..._billPayments.take(3).map((bp) => ListTile(
                      dense: true,
                      title: Text('${bp['bill_type'] ?? ''} — ${bp['subscriber_code'] ?? ''}'),
                      trailing: Text('${bp['amount'] ?? ''}'),
                    )),
                const Divider(height: 20),
                TextField(
                  controller: _govRefCtrl,
                  decoration: InputDecoration(labelText: _t('رقم المرجع الحكومي', 'Gov reference'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _govDetailsCtrl,
                  decoration: InputDecoration(labelText: _t('تفاصيل الخدمة المطلوبة', 'Service details'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    DropdownButton<String>(
                      value: _govServiceType,
                      items: [
                        DropdownMenuItem(value: 'civil_record', child: Text(_t('أحوال مدنية', 'Civil'))),
                        DropdownMenuItem(value: 'traffic', child: Text(_t('مرور', 'Traffic'))),
                      ],
                      onChanged: (v) => setState(() => _govServiceType = v ?? 'civil_record'),
                    ),
                    const Spacer(),
                    FilledButton.tonal(onPressed: _submitGovRequest, child: Text(_t('إرسال طلب حكومي', 'Submit Gov Request'))),
                  ],
                ),
                ..._govRequests.take(3).map((gr) => ListTile(
                      dense: true,
                      title: Text('${gr['service_type'] ?? ''} — ${gr['reference_code'] ?? ''}'),
                      subtitle: Text('${gr['details'] ?? ''} (${gr['status'] ?? ''})'),
                    )),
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
                Text(_t('حجز الفنادق والمطاعم والكافيهات', 'Hotels, Restaurants & Cafes'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(label: Text(_t('الكل', 'All')), selected: _venueCatFilter == 'all', onSelected: (_) => setState(() => _venueCatFilter = 'all')),
                    ChoiceChip(label: Text(_t('فنادق', 'Hotels')), selected: _venueCatFilter == 'hotel', onSelected: (_) => setState(() => _venueCatFilter = 'hotel')),
                    ChoiceChip(label: Text(_t('مطاعم', 'Restaurants')), selected: _venueCatFilter == 'restaurant', onSelected: (_) => setState(() => _venueCatFilter = 'restaurant')),
                    ChoiceChip(label: Text(_t('كافيهات', 'Cafes')), selected: _venueCatFilter == 'cafe', onSelected: (_) => setState(() => _venueCatFilter = 'cafe')),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _bookingDateCtrl,
                        decoration: InputDecoration(labelText: _t('التاريخ', 'Date'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: _bookingGuestsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('الأفراد', 'Guests'), border: const OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...filteredVenues.map((v) => ListTile(
                      title: Text('${_isAr ? v['name_ar'] : v['name_en']}'),
                      subtitle: Text('${_isAr ? v['offer_ar'] : v['offer_en']} — ${v['price']} ${_t("ج.م", "EGP")}'),
                      trailing: FilledButton(
                        onPressed: () => _createBooking(Map<String, dynamic>.from(v)),
                        child: Text(_t('احجز', 'Book')),
                      ),
                    )),
                if (_bookings.isNotEmpty) ...[
                  const Divider(),
                  ..._bookings.take(3).map((bk) => ListTile(
                        dense: true,
                        title: Text('${bk['venue_name'] ?? ''}'),
                        subtitle: Text('${bk['booking_date'] ?? ''} — ${_t("الأفراد", "Guests")}: ${bk['guests'] ?? 1}'),
                      )),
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
                Text(_t('إعدادات الحساب والأمان والخصوصية', 'Account, Security & Privacy'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                  controller: _regNameCtrl,
                  decoration: InputDecoration(labelText: _t('الاسم الكامل', 'Full Name'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _regPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(labelText: _t('رقم الهاتف', 'Phone Number'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bioCtrl,
                  decoration: InputDecoration(labelText: _t('النبذة التعريفية', 'Bio'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _regBankCtrl,
                  decoration: InputDecoration(labelText: _t('الحساب البنكي / IBAN', 'Bank Account / IBAN'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _dailyLimCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('الحد اليومي', 'Daily Limit'), border: const OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _monthlyLimCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: _t('الحد الشهري', 'Monthly Limit'), border: const OutlineInputBorder()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _regPinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: _t('تغيير الرقم السري (اتركه فارغاً للإبقاء)', 'New PIN (leave blank to keep)'), border: const OutlineInputBorder()),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_t('السماح برسائل غير الأصدقاء', 'Allow messages from non-friends')),
                  value: _allowNonFriendMessages,
                  onChanged: (v) async {
                    setState(() => _allowNonFriendMessages = v);
                    await _saveLocalPreferences();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_t('إشعارات التحويلات والمحفظة', 'Transfer & wallet alerts')),
                  value: _notifyTransfers,
                  onChanged: (v) async {
                    setState(() => _notifyTransfers = v);
                    await _saveLocalPreferences();
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_t('إشعارات المشاوير والباصات', 'Rides & bus alerts')),
                  value: _notifyTrips,
                  onChanged: (v) async {
                    setState(() => _notifyTrips = v);
                    await _saveLocalPreferences();
                  },
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _saveAccountAndSecurity,
                  icon: const Icon(Icons.save),
                  label: Text(_t('حفظ إعدادات الحساب والأمان', 'Save Account & Security')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
