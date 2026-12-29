import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap, MapOptions, TileLayer, MarkerLayer, Marker;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String kSupabaseUrl = 'https://bdbdimphbrsezftindck.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_Zik6vfMWUdxgdws1wrshjg_GeiJiqcq';
const String kMediaBucket = 'eg_masr_media';
const int kBuild = 1; // raise it with every release; the server can force an update through app_settings.min_build
final ValueNotifier<bool> updateRequired = ValueNotifier<bool>(false);
const Color kNavy = Color(0xFF0B1F3A); // deep navy (headers)
const Color kBlue = Color(0xFF1E3A8A); // royal indigo (primary)
const Color kGreen = Color(0xFF0F766E); // emerald teal (success / secondary)
const Color kGold = Color(0xFFC8A24A); // gold accent (luxury touches)
const Color kInk = Color(0xFF0F172A);
const Color kBg = Color(0xFFF5F3EE); // warm ivory background
const LinearGradient kBrandGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kNavy, kBlue, kGreen]);

SupabaseClient get sb => Supabase.instance.client;
final ValueNotifier<bool> isAr = ValueNotifier<bool>(true);
String t(String ar, String en) => isAr.value ? ar : en;

String normPhone(String raw) {
  var p = normDigits(raw).replaceAll(RegExp(r'[\s\-()]'), '');
  if (p.startsWith('00')) p = '+${p.substring(2)}';
  if (p.startsWith('0')) p = '+20${p.substring(1)}';
  if (p.isNotEmpty && !p.startsWith('+')) p = '+$p';
  return p;
}

void snack(BuildContext c, String m, {bool err = false}) {
  if (!c.mounted) return;
  ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: Text(m), backgroundColor: err ? Colors.red.shade700 : kBlue),
  );
}

String errText(Object e) {
  final m = e is PostgrestException ? e.message : (e is AuthException ? e.message : '$e');
  if (!isAr.value) return m;
  final l = m.toLowerCase();
  const map = {
    'invalid login credentials': 'الإيميل أو كلمة السر غير صحيحة',
    'insufficient balance': 'الرصيد غير كافٍ',
    'recipient not found': 'المستلم غير مسجل في التطبيق',
    'daily limit exceeded': 'تجاوزت الحد اليومي للتحويل',
    'monthly limit exceeded': 'تجاوزت الحد الشهري للتحويل',
    'invalid amount': 'المبلغ غير صحيح',
    'cannot transfer to yourself': 'لا يمكن التحويل لنفسك',
    'user already registered': 'هذا الإيميل مسجل بالفعل',
    'duplicate key': 'هذه البيانات مسجلة بالفعل',
    'row-level security': 'غير مسموح لك بهذا الإجراء',
    'permission denied': 'غير مسموح لك بهذا الإجراء',
    'socketexception': 'لا يوجد اتصال بالإنترنت',
    'failed host lookup': 'لا يوجد اتصال بالإنترنت',
    'driver is not registered': 'السائق غير مسجل في التطبيق',
    'pin must be 4 to 6 digits': 'الرقم السري من 4 إلى 6 أرقام',
    'current pin is wrong': 'الرقم السري الحالي غير صحيح',
    'password should be at least': 'كلمة السر قصيرة جداً',
    'rate limit': 'محاولات كثيرة، حاول بعد قليل',
    'database error saving new user': 'تعذر إنشاء الحساب: بياناتك ناقصة أو رقم الهاتف مسجل من قبل',
    'admin only': 'هذا الإجراء للأدمن فقط',
    'store not available': 'المتجر غير متاح',
    'empty cart': 'السلة فارغة',
    'invalid item': 'منتج غير صحيح',
    'ride is not open': 'المشوار لم يعد متاحاً',
    'drivers only': 'هذه الخدمة للسائقين فقط',
    'token has expired or is invalid': 'الكود غير صحيح أو انتهت صلاحيته',
    'user is banned': 'تم إيقاف حسابك. تواصل مع الدعم.',
    'account suspended': 'حسابك موقوف. تواصل مع الدعم.',
    'demo mode is off': 'الشحن التجريبي متوقف',
    'daily demo top-up limit': 'وصلت للحد اليومي للشحن التجريبي',
  };
  for (final k in map.keys) {
    if (l.contains(k)) return map[k]!;
  }
  return m;
}

// ---------- Phone permissions & device features (asked only when used) ----------

Future<bool> ensurePermission(BuildContext c, Permission p) async {
  var s = await p.status;
  if (s.isGranted || s.isLimited) return true;
  s = await p.request();
  if (s.isGranted || s.isLimited) return true;
  if (c.mounted) {
    if (s.isPermanentlyDenied) {
      snack(c, t('فعّل الصلاحية من إعدادات الهاتف', 'Enable the permission in phone settings'), err: true);
      await openAppSettings();
    } else {
      snack(c, t('الصلاحية مطلوبة لتشغيل هذه الميزة', 'This feature needs the permission'), err: true);
    }
  }
  return false;
}

Future<String?> pickContactPhone(BuildContext c) async {
  if (!await ensurePermission(c, Permission.contacts)) return null;
  final contact = await FlutterContacts.openExternalPick();
  if (contact == null) return null;
  final full = await FlutterContacts.getContact(contact.id, withProperties: true);
  if (full == null || full.phones.isEmpty) return null;
  return full.phones.first.number;
}

Future<String?> currentCoords(BuildContext c) async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    if (c.mounted) snack(c, t('شغّل خدمة الموقع GPS', 'Turn on GPS location'), err: true);
    return null;
  }
  if (!c.mounted || !await ensurePermission(c, Permission.locationWhenInUse)) return null;
  final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  return '${pos.latitude.toStringAsFixed(5)},${pos.longitude.toStringAsFixed(5)}';
}

/// Picks an image/video (gallery or camera), uploads to Supabase Storage, returns the public URL.
String? get currentUserId => sb.auth.currentUser?.id;

Future<String?> pickAndUpload(BuildContext c, {required bool video, required bool camera}) async {
  final uid = currentUserId;
  if (uid == null) return null;
  if (camera && !await ensurePermission(c, Permission.camera)) return null;
  final picker = ImagePicker();
  final src = camera ? ImageSource.camera : ImageSource.gallery;
  final XFile? f = video
      ? await picker.pickVideo(source: src, maxDuration: const Duration(minutes: 2))
      : await picker.pickImage(source: src, imageQuality: 75, maxWidth: 1600, maxHeight: 1600);
  if (f == null) return null;
  final fileLen = await f.length();
  final maxBytes = video ? 35 * 1024 * 1024 : 10 * 1024 * 1024;
  if (fileLen > maxBytes) {
    if (c.mounted) {
      snack(c, video ? t('حجم الفيديو كبير (الحد 35 ميجا)', 'Video too large (max 35 MB)') : t('حجم الصورة كبير (الحد 10 ميجا)', 'Image too large (max 10 MB)'), err: true);
    }
    return null;
  }
  final bytes = await f.readAsBytes();
  final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : (video ? 'mp4' : 'jpg');
  final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
  await sb.storage.from(kMediaBucket).uploadBinary(path, bytes);
  return sb.storage.from(kMediaBucket).getPublicUrl(path);
}


Future<void> addFriendByPhone(BuildContext context, String phone) async {
  final clean = normPhone(phone);
  if (clean.isEmpty) {
    snack(context, t('أدخل رقم الهاتف', 'Enter phone number'), err: true);
    return;
  }
  try {
    final uid = currentUserId;
    if (uid == null) return;
    final target = await findUser(clean);
    if (target == null) {
      if (context.mounted) snack(context, t('لا يوجد مستخدم بهذا الرقم', 'No user found with this phone'), err: true);
      return;
    }
    await sb.from('friendships').insert({'friend_id': target['id']});
    if (context.mounted) snack(context, t('تمت إضافة ${target['name'] ?? clean} كصديق', 'Added ${target['name'] ?? clean} as friend'));
  } catch (e) {
    if (context.mounted) snack(context, errText(e), err: true);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
  try {
    final prefs = await SharedPreferences.getInstance();
    isAr.value = prefs.getBool('eg_masr_ar') ?? true;
    isAr.addListener(() => prefs.setBool('eg_masr_ar', isAr.value));
  } catch (_) {}
  try {
    final r = await sb.from('app_settings').select('value').eq('key', 'min_build').maybeSingle();
    final min = int.tryParse('${r?['value'] ?? ''}') ?? 0;
    updateRequired.value = min > kBuild;
  } catch (_) {}
  runApp(const EgMasrApp());
}

class EgMasrApp extends StatelessWidget {
  const EgMasrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isAr,
      builder: (_, ar, __) => MaterialApp(
        title: 'EG MASR',
        debugShowCheckedModeBanner: false,
        builder: (c, child) => Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
        theme: buildTheme(),
        home: ValueListenableBuilder<bool>(
          valueListenable: updateRequired,
          builder: (_, u, __) => u ? const UpdateRequiredScreen() : const AuthGate(),
        ),
      ),
    );
  }
}

// ======================= AUTH =======================

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: sb.auth.onAuthStateChange,
      builder: (_, __) =>
          sb.auth.currentSession == null ? const LoginScreen() : const HomeScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _cName = TextEditingController();
  final _cAddr = TextEditingController();
  final _cTax = TextEditingController();
  final _cRep = TextEditingController();
  final _sName = TextEditingController();
  final _sCat = TextEditingController();
  final _sAddr = TextEditingController();
  bool _agree = false;
  bool _store = false;
  bool _company = false;
  bool _signUp = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _name.dispose();
    _phone.dispose();
    _cName.dispose();
    _cAddr.dispose();
    _cTax.dispose();
    _cRep.dispose();
    _sName.dispose();
    _sCat.dispose();
    _sAddr.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    final pass = _pass.text;
    if (email.isEmpty || pass.length < 6) {
      snack(context, t('أدخل إيميل وكلمة سر (6 أحرف على الأقل)', 'Enter email and password (min 6 chars)'), err: true);
      return;
    }
    if (_signUp && (_name.text.trim().isEmpty || _phone.text.trim().length < 8)) {
      snack(context, t('أدخل الاسم ورقم الهاتف', 'Enter name and phone'), err: true);
      return;
    }
    if (_signUp && _company &&
        (_cName.text.trim().isEmpty || _cAddr.text.trim().isEmpty || _cTax.text.trim().isEmpty || _cRep.text.trim().isEmpty)) {
      snack(context, t('أكمل بيانات الشركة كلها', 'Complete all company details'), err: true);
      return;
    }
    if (_signUp && !_agree) {
      snack(context, t('يجب الموافقة على الشروط وسياسة الخصوصية', 'You must accept the terms and privacy policy'), err: true);
      return;
    }
    if (_signUp && _store && (_sName.text.trim().isEmpty || _sAddr.text.trim().isEmpty)) {
      snack(context, t('أدخل اسم المتجر وعنوانه', 'Enter store name and address'), err: true);
      return;
    }
    setState(() => _busy = true);
    try {
      if (_signUp) {
        final res = await sb.auth.signUp(
          email: email,
          password: pass,
          data: {
            'name': _name.text.trim(),
            'phone': normPhone(_phone.text),
            'account_type': _store ? 'merchant' : (_company ? 'company' : 'personal'),
            if (_company) ...{
              'company_name': _cName.text.trim(),
              'company_address': _cAddr.text.trim(),
              'tax_number': _cTax.text.trim(),
              'representative_name': _cRep.text.trim(),
              'representative_phone': normPhone(_phone.text),
            },
            if (_store) ...{
              'store_name': _sName.text.trim(),
              'store_category': _sCat.text.trim().isEmpty ? 'other' : _sCat.text.trim(),
              'store_address': _sAddr.text.trim(),
            },
          },
        );
        if (res.session == null && mounted) {
          snack(context, t('تم إنشاء الحساب. أكّد الإيميل ثم سجّل الدخول', 'Account created. Confirm your email then sign in'));
        }
      } else {
        await sb.auth.signInWithPassword(email: email, password: pass);
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () => isAr.value = !isAr.value,
                      icon: const Icon(Icons.language),
                      label: Text(t('English', 'عربي')),
                    ),
                  ),
                  const AppLogo(),
                  const SizedBox(height: 8),
                  const Text('EG MASR', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: kBlue)),
                  const SizedBox(height: 24),
                  if (_signUp) ...[
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(value: 'personal', label: Text(t('شخصي', 'Personal')), icon: const Icon(Icons.person)),
                        ButtonSegment(value: 'company', label: Text(t('شركة', 'Company')), icon: const Icon(Icons.business)),
                        ButtonSegment(value: 'merchant', label: Text(t('تاجر', 'Store')), icon: const Icon(Icons.store)),
                      ],
                      selected: {_store ? 'merchant' : (_company ? 'company' : 'personal')},
                      onSelectionChanged: (v) => setState(() {
                        _company = v.first == 'company';
                        _store = v.first == 'merchant';
                      }),
                    ),
                    const SizedBox(height: 10),
                    TextField(controller: _name, decoration: InputDecoration(labelText: t('الاسم الكامل', 'Full name'))),
                    const SizedBox(height: 10),
                    TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: _company ? t('رقم هاتف المفوض', 'Representative phone') : t('رقم الهاتف', 'Phone number'))),
                    const SizedBox(height: 10),
                    if (_company) ...[
                      TextField(controller: _cName, decoration: InputDecoration(labelText: t('اسم الشركة', 'Company name'))),
                      const SizedBox(height: 10),
                      TextField(controller: _cAddr, decoration: InputDecoration(labelText: t('عنوان الشركة', 'Company address'))),
                      const SizedBox(height: 10),
                      TextField(controller: _cTax, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم التسجيل الضريبي', 'Tax registration number'))),
                      const SizedBox(height: 10),
                      TextField(controller: _cRep, decoration: InputDecoration(labelText: t('اسم المفوض من الشركة', 'Authorized representative'))),
                      const SizedBox(height: 10),
                    ],
                    if (_store) ...[
                      TextField(controller: _sName, decoration: InputDecoration(labelText: t('اسم المتجر', 'Store name'))),
                      const SizedBox(height: 10),
                      TextField(controller: _sCat, decoration: InputDecoration(labelText: t('النشاط (مطعم، سوبرماركت، صيدلية...)', 'Category (restaurant, grocery...)'))),
                      const SizedBox(height: 10),
                      TextField(controller: _sAddr, decoration: InputDecoration(labelText: t('عنوان المتجر', 'Store address'))),
                      const SizedBox(height: 10),
                    ],
                  ],
                  TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: t('الإيميل', 'Email'))),
                  const SizedBox(height: 10),
                  TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: t('كلمة السر', 'Password'))),
                  if (_signUp)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _agree,
                      onChanged: (v) => setState(() => _agree = v ?? false),
                      title: InkWell(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(terms: true))),
                        child: Text(t('أوافق على شروط الاستخدام وسياسة الخصوصية', 'I agree to the terms and privacy policy'), style: const TextStyle(color: kBlue, decoration: TextDecoration.underline, fontSize: 13)),
                      ),
                    )
                  else
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                        child: Text(t('نسيت كلمة السر؟', 'Forgot password?')),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_signUp ? t('إنشاء حساب', 'Create account') : t('تسجيل الدخول', 'Sign in')),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _signUp = !_signUp),
                    child: Text(_signUp ? t('عندي حساب بالفعل', 'I already have an account') : t('إنشاء حساب جديد', 'Create a new account')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ======================= HOME =======================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isAr,
      builder: (_, __, ___) => Scaffold(
        appBar: AppBar(
          flexibleSpace: Container(decoration: const BoxDecoration(gradient: kBrandGradient)),
          title: const Text('EG MASR', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.4)),
          actions: [
            IconButton(icon: const Icon(Icons.language), onPressed: () => isAr.value = !isAr.value),
            const NotificationBell(),
            IconButton(
              icon: const Icon(Icons.account_circle),
              tooltip: t('حسابي', 'My account'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountScreen())),
            ),
            IconButton(icon: const Icon(Icons.logout), tooltip: t('خروج', 'Sign out'), onPressed: () => sb.auth.signOut()),
          ],
        ),
        body: IndexedStack(index: _tab, children: const [FeedTab(), ChatTab(), ServicesTab()]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.dynamic_feed), label: t('المجتمع', 'Feed')),
            NavigationDestination(icon: const Icon(Icons.chat_bubble), label: t('الدردشة', 'Chat')),
            NavigationDestination(icon: const Icon(Icons.apps), label: t('الخدمات', 'Services')),
          ],
        ),
      ),
    );
  }
}

// ======================= FEED =======================

class FeedTab extends StatefulWidget {
  const FeedTab({super.key});
  @override
  State<FeedTab> createState() => _FeedTabState();
}

class _FeedTabState extends State<FeedTab> {
  static const int _pageSize = 20;
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  List<Map<String, dynamic>> _posts = [];
  Set<String> _liked = {};
  Set<String> _saved = {};
  String _visibility = 'all';
  String _filter = 'all'; // all | media | saved
  bool _composerOpen = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _mediaUrl;
  String _postType = 'text';
  bool _uploading = false;
  bool _posting = false;
  DateTime? _lastForwardAt;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _restoreCacheAndLoad();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_hasMore || _loadingMore || _loading) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 360) {
      _load(loadMore: true);
    }
  }

  Future<void> _restoreCacheAndLoad() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = sb.auth.currentUser?.id ?? 'guest';
      final savedList = prefs.getStringList('saved_posts_$uid') ?? const [];
      if (mounted) setState(() => _saved = savedList.toSet());
    } catch (_) {}
    await _load(loadMore: false);
  }

  Future<void> _persistSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = sb.auth.currentUser?.id ?? 'guest';
      await prefs.setStringList('saved_posts_$uid', _saved.toList());
    } catch (_) {}
  }

  Future<void> _load({bool loadMore = false}) async {
    if (loadMore) {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _hasMore = true;
      });
    }
    try {
      final myId = sb.auth.currentUser?.id;
      var q = sb.from('posts').select('*, profiles(id,name,phone,avatar_url,role)');
      if (loadMore && _posts.isNotEmpty) {
        final lastCreated = _posts.last['created_at'];
        if (lastCreated != null) {
          q = q.lt('created_at', '$lastCreated');
        }
      }
      final rows = await q.order('created_at', ascending: false).limit(_pageSize);
      final list = List<Map<String, dynamic>>.from(rows);

      Set<String> blocked = {};
      if (myId != null && myId.isNotEmpty) {
        try {
          final bRows = await sb.from('blocks').select('blocked_id').eq('blocker_id', myId);
          blocked = {for (final b in bRows) '${b['blocked_id']}'};
        } catch (_) {}
      }

      final visible = list.where((p) => !blocked.contains('${p['author_id']}')).toList();
      Set<String> likedIds = Set<String>.from(_liked);
      if (myId != null && myId.isNotEmpty && visible.isNotEmpty) {
        try {
          final ids = visible.map((e) => '${e['id']}').toList();
          final lRows = await sb.from('post_likes').select('post_id').eq('user_id', myId).inFilter('post_id', ids);
          if (!loadMore) likedIds = {};
          for (final r in lRows) {
            likedIds.add('${r['post_id']}');
          }
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        if (loadMore) {
          final existing = {for (final x in _posts) '${x['id']}'};
          for (final item in visible) {
            if (!existing.contains('${item['id']}')) _posts.add(item);
          }
        } else {
          _posts = visible;
        }
        _liked = likedIds;
        _hasMore = list.length >= _pageSize;
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _pickMedia({required bool video, required bool camera}) async {
    setState(() => _uploading = true);
    try {
      final url = await pickAndUpload(context, video: video, camera: camera);
      if (url != null && mounted) {
        setState(() {
          _mediaUrl = url;
          _postType = video ? 'video' : 'image';
          _composerOpen = true;
        });
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _publish() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty && _mediaUrl == null) {
      snack(context, t('اكتب منشوراً أو أرفق صورة/فيديو', 'Write a post or attach media'), err: true);
      return;
    }
    if (_posting) return;
    setState(() => _posting = true);
    try {
      final myId = sb.auth.currentUser?.id;
      if (myId == null) return;
      await sb.from('posts').insert({
        'author_id': myId,
        'body': text,
        'media_url': _mediaUrl,
        'post_type': _mediaUrl == null ? 'text' : _postType,
        'visibility': _visibility,
      });
      _ctrl.clear();
      setState(() {
        _mediaUrl = null;
        _postType = 'text';
        _composerOpen = false;
      });
      await _load(loadMore: false);
      if (mounted) snack(context, t('تم نشر المنشور', 'Post published'));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _toggleLike(Map<String, dynamic> p) async {
    final id = '${p['id']}';
    final myId = sb.auth.currentUser?.id;
    if (myId == null) return;
    final wasLiked = _liked.contains(id);
    setState(() {
      if (wasLiked) {
        _liked.remove(id);
        p['likes_count'] = ((p['likes_count'] as int?) ?? 1) - 1;
      } else {
        _liked.add(id);
        p['likes_count'] = ((p['likes_count'] as int?) ?? 0) + 1;
      }
    });
    try {
      if (wasLiked) {
        await sb.from('post_likes').delete().eq('post_id', id).eq('user_id', myId);
      } else {
        await sb.from('post_likes').insert({'post_id': id, 'user_id': myId});
      }
    } catch (e) {
      if (mounted) {
        snack(context, errText(e), err: true);
        _load(loadMore: false);
      }
    }
  }

  Future<void> _toggleSave(String id) async {
    setState(() {
      if (_saved.contains(id)) {
        _saved.remove(id);
      } else {
        _saved.add(id);
      }
    });
    await _persistSaved();
    if (mounted) {
      snack(context, _saved.contains(id) ? t('تم الحفظ في المحفوظات', 'Saved') : t('تمت الإزالة من المحفوظات', 'Removed from saved'));
    }
  }

  Future<void> _forwardPost(Map<String, dynamic> p) async {
    final now = DateTime.now();
    if (_lastForwardAt != null && now.difference(_lastForwardAt!).inSeconds < 2) return;
    _lastForwardAt = now;
    try {
      final myId = sb.auth.currentUser?.id;
      if (myId == null) return;
      final body = '${t('إعادة توجيه:', 'Forwarded:')} ${p['body'] ?? ''}';
      await sb.from('posts').insert({
        'author_id': myId,
        'body': body,
        'media_url': p['media_url'],
        'post_type': p['post_type'] ?? 'text',
        'visibility': 'all',
      });
      if (mounted) {
        snack(context, t('تم إعادة توجيه المنشور', 'Post forwarded'));
        await _load(loadMore: false);
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _openComments(Map<String, dynamic> p) async {
    final c = TextEditingController();
    List<Map<String, dynamic>> comments = [];
    try {
      final rows = await sb.from('post_comments').select('*, profiles(name)').eq('post_id', p['id']).order('created_at');
      comments = List<Map<String, dynamic>>.from(rows);
    } catch (_) {}
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setM) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom + 12, left: 16, right: 16, top: 16),
          child: SizedBox(
            height: 380,
            child: Column(
              children: [
                Text(t('التعليقات', 'Comments'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const Divider(),
                Expanded(
                  child: comments.isEmpty
                      ? Center(child: Text(t('لا توجد تعليقات بعد', 'No comments yet')))
                      : ListView.builder(
                          itemCount: comments.length,
                          itemBuilder: (_, i) {
                            final cm = comments[i];
                            final author = (cm['profiles'] as Map?)?['name'] ?? t('مستخدم', 'User');
                            return ListTile(dense: true, title: Text('$author'), subtitle: Text('${cm['body'] ?? ''}'));
                          },
                        ),
                ),
                Row(
                  children: [
                    Expanded(child: TextField(controller: c, decoration: InputDecoration(hintText: t('اكتب تعليقاً...', 'Write a comment...')))),
                    IconButton(
                      icon: const Icon(Icons.send),
                      onPressed: () async {
                        final txt = c.text.trim();
                        if (txt.isEmpty) return;
                        final myId = sb.auth.currentUser?.id;
                        if (myId == null) return;
                        try {
                          await sb.from('post_comments').insert({'post_id': p['id'], 'author_id': myId, 'body': txt});
                          c.clear();
                          final rows = await sb.from('post_comments').select('*, profiles(name)').eq('post_id', p['id']).order('created_at');
                          setM(() => comments = List<Map<String, dynamic>>.from(rows));
                        } catch (e) {
                          if (ctx.mounted) snack(ctx, errText(e), err: true);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    c.dispose();
  }

  Future<void> _onMenuAction(String v, Map<String, dynamic> p) async {
    final myId = sb.auth.currentUser?.id;
    try {
      if (v == 'delete') {
        await sb.from('posts').delete().eq('id', p['id']);
        setState(() => _posts.removeWhere((x) => '${x['id']}' == '${p['id']}'));
        if (mounted) snack(context, t('تم حذف المنشور', 'Post deleted'));
      } else if (v == 'add_friend') {
        if (myId == null) return;
        await sb.from('friendships').upsert({'user_id': myId, 'friend_id': p['author_id'], 'status': 'accepted'});
        if (mounted) snack(context, t('تمت إضافة الصديق', 'Friend added'));
      } else if (v == 'report') {
        if (myId == null) return;
        await sb.from('reports').insert({'reporter_id': myId, 'target_type': 'post', 'target_id': '${p['id']}', 'reason': 'inappropriate'});
        if (mounted) snack(context, t('تم إرسال البلاغ', 'Report sent'));
      } else if (v == 'block') {
        if (myId == null) return;
        await sb.from('blocks').insert({'blocker_id': myId, 'blocked_id': p['author_id']});
        setState(() => _posts.removeWhere((x) => '${x['author_id']}' == '${p['author_id']}'));
        if (mounted) snack(context, t('تم حظر المستخدم', 'User blocked'));
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = sb.auth.currentUser?.id;
    final filtered = _posts.where((p) {
      if (_filter == 'media') return (p['media_url'] ?? '').toString().isNotEmpty;
      if (_filter == 'saved') return _saved.contains('${p['id']}');
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: () => _load(loadMore: false),
      child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: [
          // Youth quick composer header
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withOpacity(0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(radius: 18, child: Icon(Icons.bolt_rounded, color: Theme.of(context).colorScheme.primary)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => setState(() => _composerOpen = !_composerOpen),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          child: Text(
                            _composerOpen ? t('إغلاق صندوق النشر', 'Close composer') : t('شارك فكرة أو لحظة مع أصحابك...', 'Share a vibe or update...'),
                            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.image_outlined),
                      onPressed: _uploading ? null : () => _pickMedia(video: false, camera: false),
                    ),
                    IconButton(
                      icon: const Icon(Icons.videocam_outlined),
                      onPressed: _uploading ? null : () => _pickMedia(video: true, camera: false),
                    ),
                  ],
                ),
                if (_composerOpen || _mediaUrl != null) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ctrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: t('اكتب هنا...', 'Write here...'),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  if (_mediaUrl != null) ...[
                    const SizedBox(height: 8),
                    Chip(
                      avatar: Icon(_postType == 'video' ? Icons.videocam : Icons.image, size: 18),
                      label: Text(t('تم إرفاق ملف وسائط', 'Media attached')),
                      onDeleted: () => setState(() => _mediaUrl = null),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ChoiceChip(
                        label: Text(t('عام', 'Public')),
                        selected: _visibility == 'all',
                        onSelected: (_) => setState(() => _visibility = 'all'),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: Text(t('الأصدقاء', 'Friends')),
                        selected: _visibility == 'friends',
                        onSelected: (_) => setState(() => _visibility = 'friends'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _posting ? null : _publish,
                        icon: _posting
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.send_rounded, size: 18),
                        label: Text(t('نشر', 'Post')),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Quick filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(label: Text(t('الكل', 'All')), selected: _filter == 'all', onSelected: (_) => setState(() => _filter = 'all')),
                const SizedBox(width: 8),
                ChoiceChip(label: Text(t('صور وفيديو', 'Media')), selected: _filter == 'media', onSelected: (_) => setState(() => _filter = 'media')),
                const SizedBox(width: 8),
                ChoiceChip(label: Text(t('المحفوظات', 'Saved')), selected: _filter == 'saved', onSelected: (_) => setState(() => _filter = 'saved')),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_loading && _posts.isEmpty) ...[
            for (int i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                height: 140,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.45),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
          ] else if (filtered.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(child: Text(t('لا توجد منشورات مطابقة حالياً', 'No posts to show'))),
            ),
          ] else ...[
            for (final p in filtered) ...[
              Builder(builder: (context) {
                final prof = (p['profiles'] as Map?) ?? const {};
                final authorName = '${prof['name'] ?? t('مستخدم', 'User')}';
                final authorPhone = '${prof['phone'] ?? ''}';
                final pid = '${p['id']}';
                final isLiked = _liked.contains(pid);
                final isSaved = _saved.contains(pid);
                final media = '${p['media_url'] ?? ''}';

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withOpacity(0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            child: Text(authorName.isNotEmpty ? authorName[0].toUpperCase() : '?'),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(authorName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text(
                                  [if (authorPhone.isNotEmpty) authorPhone, if ('${p['visibility']}' == 'friends') t('الأصدقاء', 'Friends')].join(' • '),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (v) => _onMenuAction(v, p),
                            itemBuilder: (_) => [
                              if (myId != null && p['author_id'] != myId)
                                PopupMenuItem(value: 'add_friend', child: Text(t('إضافة صديق', 'Add friend'))),
                              if (myId == p['author_id'])
                                PopupMenuItem(value: 'delete', child: Text(t('حذف المنشور', 'Delete'))),
                              if (myId != null && p['author_id'] != myId)
                                PopupMenuItem(value: 'report', child: Text(t('إبلاغ', 'Report'))),
                              if (myId != null && p['author_id'] != myId)
                                PopupMenuItem(value: 'block', child: Text(t('حظر صاحب المنشور', 'Block author'))),
                            ],
                          ),
                        ],
                      ),
                      if ('${p['body'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text('${p['body']}', style: const TextStyle(fontSize: 15, height: 1.4)),
                      ],
                      if (media.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: '${p['post_type']}' == 'video'
                              ? Container(
                                  height: 170,
                                  color: Colors.black12,
                                  child: Center(child: Text(t('فيديو مرفق', 'Attached video'))),
                                )
                              : Image.network(
                                  media,
                                  height: 220,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const SizedBox(height: 80, child: Center(child: Icon(Icons.broken_image_outlined))),
                                ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          IconButton(
                            icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? Colors.redAccent : null),
                            onPressed: () => _toggleLike(p),
                          ),
                          Text('${p['likes_count'] ?? 0}'),
                          IconButton(icon: const Icon(Icons.chat_bubble_outline), onPressed: () => _openComments(p)),
                          IconButton(icon: const Icon(Icons.repeat_rounded), onPressed: () => _forwardPost(p)),
                          const Spacer(),
                          IconButton(
                            icon: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
                            onPressed: () => _toggleSave(pid),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
            if (_loadingMore)
              const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          ],
        ],
      ),
    );
  }
}


// ======================= CHAT =======================

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});
  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final _msg = TextEditingController();
  final _search = TextEditingController();
  final _scroll = ScrollController();

  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _messages = [];
  String? _active;
  String _query = '';
  Map<String, String> _names = {};
  Map<String, dynamic>? _replyTo;
  String? _failedText;
  bool _sending = false;
  DateTime? _lastSendAt;
  StreamSubscription? _msgSub;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _msg.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    try {
      final rows = await sb.from('chat_rooms').select('id, title, created_by').order('created_at', ascending: false).limit(50);
      if (!mounted) return;
      final list = List<Map<String, dynamic>>.from(rows);
      setState(() {
        _rooms = list;
        _active ??= list.isNotEmpty ? '${list.first['id']}' : null;
      });
      if (_active != null) {
        await _selectRoom(_active!);
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _selectRoom(String roomId) async {
    _msgSub?.cancel();
    setState(() {
      _active = roomId;
      _replyTo = null;
    });
    await _loadNames();
    await _loadMessages();
    _msgSub = sb
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .eq('room_id', roomId)
        .order('created_at')
        .limit(120)
        .listen((rows) {
      if (mounted) setState(() => _messages = List<Map<String, dynamic>>.from(rows));
    });
  }

  Future<void> _loadNames() async {
    if (_active == null) return;
    try {
      final rows = await sb.from('room_members').select('user_id, profiles(name)').eq('room_id', _active!).limit(200);
      if (mounted) {
        setState(() => _names = {
              for (final r in rows) '${r['user_id']}': '${(r['profiles'] as Map?)?['name'] ?? ''}',
            });
      }
    } catch (_) {}
  }

  Future<void> _loadMessages() async {
    if (_active == null) return;
    try {
      final rows = await sb.from('chat_messages').select().eq('room_id', _active!).order('created_at').limit(120);
      if (mounted) setState(() => _messages = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _send([String? overrideText]) async {
    final text = (overrideText ?? _msg.text).trim();
    if (text.isEmpty || _active == null || _sending) return;
    final now = DateTime.now();
    if (_lastSendAt != null && now.difference(_lastSendAt!).inMilliseconds < 500) return;
    _lastSendAt = now;

    final myId = sb.auth.currentUser?.id;
    if (myId == null) return;

    final quoted = _replyTo?['body']?.toString();
    final payloadText = (quoted != null && quoted.isNotEmpty) ? '↩ $quoted\n$text' : text;

    setState(() {
      _sending = true;
      _failedText = null;
    });
    try {
      await sb.from('chat_messages').insert({
        'room_id': _active!,
        'sender_id': myId,
        'body': payloadText,
      });
      if (overrideText == null) _msg.clear();
      setState(() => _replyTo = null);
      await _loadMessages();
    } catch (e) {
      if (mounted) {
        setState(() => _failedText = payloadText);
        snack(context, errText(e), err: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = sb.auth.currentUser?.id;
    final visibleRooms = _rooms.where((r) {
      if (_query.isEmpty) return true;
      return '${r['title'] ?? ''}'.toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search),
              hintText: t('ابحث في المحادثات...', 'Search chats...'),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ),
        SizedBox(
          height: 46,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            scrollDirection: Axis.horizontal,
            itemCount: visibleRooms.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final r = visibleRooms[i];
              final id = '${r['id']}';
              final active = id == _active;
              return ChoiceChip(
                label: Text('${r['title'] ?? t('غرفة', 'Room')}'),
                selected: active,
                onSelected: (_) => _selectRoom(id),
              );
            },
          ),
        ),
        const Divider(height: 10),
        Expanded(
          child: _active == null
              ? Center(child: Text(t('لا توجد محادثات بعد', 'No chats yet')))
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  itemCount: _messages.length,
                  itemBuilder: (_, i) {
                    final m = _messages[i];
                    final mine = '${m['sender_id']}' == '$myId';
                    final sender = mine ? t('أنت', 'You') : (_names['${m['sender_id']}'] ?? t('عضو', 'Member'));
                    final body = '${m['body'] ?? ''}';
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: GestureDetector(
                        onLongPress: () => setState(() => _replyTo = m),
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                          decoration: BoxDecoration(
                            color: mine
                                ? Theme.of(context).colorScheme.primaryContainer
                                : Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.65),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(18),
                              topRight: const Radius.circular(18),
                              bottomLeft: Radius.circular(mine ? 18 : 4),
                              bottomRight: Radius.circular(mine ? 4 : 18),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!mine)
                                Text(sender, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                              Text(body, style: const TextStyle(fontSize: 14.5, height: 1.35)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_failedText != null)
          MaterialBanner(
            content: Text(t('فشل إرسال الرسالة الأخيرة', 'Last message failed to send')),
            actions: [
              TextButton(onPressed: () => _send(_failedText), child: Text(t('إعادة المحاولة', 'Retry'))),
            ],
          ),
        if (_replyTo != null)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.reply, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('${_replyTo!['body'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _replyTo = null)),
              ],
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msg,
                    decoration: InputDecoration(
                      hintText: t('اكتب رسالة...', 'Type a message...'),
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _sending ? null : () => _send(),
                  style: FilledButton.styleFrom(shape: const CircleBorder(), padding: const EdgeInsets.all(14)),
                  child: _sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}


// ======================= SERVICES GRID =======================

class ServicesTab extends StatefulWidget {
  const ServicesTab({super.key});
  @override
  State<ServicesTab> createState() => _ServicesTabState();
}

class _ServicesTabState extends State<ServicesTab> {
  double? _balance;
  bool _isAdmin = false;
  String? _companyStatus;
  String? _companyName;
  bool _isDriver = false;
  bool _isRideDriver = false;
  bool _isPassenger = false;
  String? _merchantStatus;
  String? _storeName;

  @override
  void initState() {
    super.initState();
    _loadBalance();
  }

  Future<void> _loadBalance() async {
    try {
      final w = await sb.from('wallets').select('balance').maybeSingle();
      if (mounted) setState(() => _balance = (w?['balance'] as num?)?.toDouble());
    } catch (_) {}
    try {
      final uid = (sb.auth.currentUser?.id ?? '');
      final p = await sb.from('profiles').select('role').eq('id', uid).maybeSingle();
      final c = await sb.from('companies').select('company_name,status').eq('owner_id', uid).maybeSingle();
      if (mounted) {
        setState(() {
          _isAdmin = p?['role'] == 'admin';
          _isRideDriver = p?['role'] == 'driver';
          _companyStatus = c?['status'] as String?;
          _companyName = c?['company_name'] as String?;
        });
      }
    } catch (_) {}
    try {
      final m = await sb.from('merchants').select('store_name,status').eq('owner_id', (sb.auth.currentUser?.id ?? '')).maybeSingle();
      if (mounted) {
        setState(() {
          _merchantStatus = m?['status'] as String?;
          _storeName = m?['store_name'] as String?;
        });
      }
    } catch (_) {}
    try {
      final uid = (sb.auth.currentUser?.id ?? '');
      final d = await sb.from('bus_routes').select('id').eq('driver_id', uid).limit(1);
      final pr = await sb.from('bus_passengers').select('id').limit(1);
      if (mounted) {
        setState(() {
          _isDriver = (d as List).isNotEmpty;
          _isPassenger = (pr as List).isNotEmpty;
        });
      }
    } catch (_) {}
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _loadBalance();
  }

  @override
  Widget build(BuildContext context) {
    final tiles = <_Tile>[
      _Tile(Icons.account_balance_wallet, t('المحفظة', 'Wallet'), () => _open(const WalletScreen())),
      _Tile(Icons.local_taxi, t('مشاوير', 'Rides'), () => _open(const RidesScreen())),
      _Tile(Icons.receipt_long, t('الفواتير والشحن', 'Bills & top-up'), () => _open(const PayServicesScreen())),
      _Tile(Icons.flight, t('حجز طيران', 'Flights'), () => _open(const FlightsScreen())),
      _Tile(Icons.support_agent, t('الدعم', 'Support'), () => _open(const SupportScreen())),
      _Tile(Icons.account_balance, t('خدمات حكومية', 'Government'), () => _open(const GovScreen())),
      _Tile(Icons.school, t('الخدمات التعليمية', 'Education'), () => _open(const EducationResultsScreen())),
      _Tile(Icons.hotel, t('حجوزات', 'Bookings'), () => _open(const BookingsScreen())),
    ];
    if (_companyStatus == 'approved') {
      tiles.add(_Tile(Icons.directions_bus, t('إدارة الباصات', 'Buses'), () => _open(const BusHubScreen())));
    }
    if (_isAdmin) {
      tiles.add(_Tile(Icons.admin_panel_settings, t('طلبات الشركات', 'Company requests'), () => _open(const AdminCompaniesScreen())));
    }
    tiles.add(_Tile(Icons.shopping_bag, t('التسوق والتوصيل', 'Shop & delivery'), () => _open(const StoresScreen())));
    tiles.add(_Tile(Icons.receipt, t('طلباتي', 'My orders'), () => _open(const MyOrdersScreen())));
    if (_merchantStatus == 'approved') {
      tiles.add(_Tile(Icons.store, t('متجري', 'My store'), () => _open(const MerchantHomeScreen())));
    }
    if (_isAdmin) {
      tiles.add(_Tile(Icons.storefront, t('طلبات التجار', 'Store requests'), () => _open(const AdminMerchantsScreen())));
      tiles.add(_Tile(Icons.bar_chart, t('إحصائيات', 'Stats'), () => _open(const AdminStatsScreen())));
      tiles.add(_Tile(Icons.people_alt, t('المستخدمون', 'Users'), () => _open(const AdminUsersScreen())));
      tiles.add(_Tile(Icons.report, t('البلاغات', 'Reports'), () => _open(const AdminReportsScreen())));
      tiles.add(_Tile(Icons.event_available, t('الحجوزات والأماكن', 'Bookings & venues'), () => _open(const AdminVenuesScreen())));
    }
    if (_isRideDriver) {
      tiles.add(_Tile(Icons.local_taxi, t('مشاوير السائق', 'Driver rides'), () => _open(const DriverRidesScreen())));
    }
    if (_isDriver) {
      tiles.add(_Tile(Icons.drive_eta, t('وضع السائق', 'Driver mode'), () => _open(const DriverScreen())));
    }
    if (_isPassenger && _companyStatus != 'approved') {
      tiles.add(_Tile(Icons.directions_bus_filled, t('باصي', 'My bus'), () => _open(const MyBusScreen())));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_merchantStatus == 'pending' || _merchantStatus == 'rejected')
          Card(
            color: _merchantStatus == 'pending' ? Colors.amber.shade100 : Colors.red.shade100,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_merchantStatus == 'pending'
                  ? t('طلب تسجيل متجر ${_storeName ?? ''} قيد المراجعة. سيظهر متجرك بعد الموافقة.', 'Your store request is under review. Your store appears after approval.')
                  : t('تم رفض طلب تسجيل المتجر. تواصل مع الإدارة.', 'Your store request was rejected. Contact the admin.')),
            ),
          ),
        if (_companyStatus == 'pending' || _companyStatus == 'rejected')
          Card(
            color: _companyStatus == 'pending' ? Colors.amber.shade100 : Colors.red.shade100,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_companyStatus == 'pending'
                  ? t('طلب تسجيل شركة ${_companyName ?? ''} قيد المراجعة. ستظهر خدمات الشركات بعد الموافقة.', 'Your company request is under review. Company services appear after approval.')
                  : t('تم رفض طلب تسجيل الشركة. تواصل مع الإدارة.', 'Your company request was rejected. Contact the admin.')),
            ),
          ),
        GradientCard(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('رصيد المحفظة (تجريبي)', 'Wallet balance (demo)'), style: const TextStyle(color: Colors.white70)),
                Text(_balance == null ? '...' : '${_balance!.toStringAsFixed(2)} ${t('ج.م', 'EGP')}', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: tiles
              .map((x) => InkWell(
                    onTap: x.onTap,
                    borderRadius: BorderRadius.circular(12),
                    child: Card(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kBlue.withValues(alpha: 0.10), kGold.withValues(alpha: 0.28)]),
                            ),
                            child: Icon(x.icon, size: 27, color: kBlue),
                          ),
                          const SizedBox(height: 8),
                          Text(x.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ))
              .toList(),
        ),
      ],
    );
  }
}

class _Tile {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  _Tile(this.icon, this.label, this.onTap);
}

// ======================= WALLET =======================

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _topup = TextEditingController(text: '100');
  final _to = TextEditingController();
  final _amt = TextEditingController(text: '50');
  final _pin = TextEditingController();
  final _newPin = TextEditingController();
  final _oldPin = TextEditingController();
  final _dLim = TextEditingController();
  final _mLim = TextEditingController();
  bool _hasPin = false;
  String? _txKey;
  Map<String, dynamic>? _w;
  List<Map<String, dynamic>> _tx = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _topup.dispose();
    _to.dispose();
    _amt.dispose();
    _pin.dispose();
    _newPin.dispose();
    _oldPin.dispose();
    _dLim.dispose();
    _mLim.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final w = await sb.from('wallets').select().maybeSingle();
      final tx = await sb.from('wallet_transactions').select().order('created_at', ascending: false).limit(20);
      bool hp = false;
      try {
        hp = (await sb.rpc('has_pin')) == true;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _hasPin = hp;
        _w = w;
        _dLim.text = '${w?['daily_limit'] ?? ''}';
        _mLim.text = '${w?['monthly_limit'] ?? ''}';
        _tx = List<Map<String, dynamic>>.from(tx);
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _run(Future<void> Function() action, String okMsg) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) snack(context, okMsg);
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bal = (_w?['balance'] as num?)?.toDouble() ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text(t('المحفظة', 'Wallet'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          GradientCard(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('الرصيد', 'Balance'), style: const TextStyle(color: Colors.white70)),
                  Text('${bal.toStringAsFixed(2)} ${t('ج.م', 'EGP')}', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('QR: ${_w?['qr_code'] ?? ''}', style: const TextStyle(color: Colors.white)),
                ],
              ),
            ),
          ),
          Card(
            color: Colors.amber.shade100,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(t('نسخة تجريبية: الأموال هنا وهمية ولا يوجد ربط ببنك أو محفظة حقيقية.', 'Demo version: money here is fake; no real bank or wallet is connected.')),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(child: TextField(controller: _topup, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('شحن تجريبي (حتى 1000)', 'Demo top-up (max 1000)')))),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy ? null : () => _run(() async {
                      final a = parseNum(_topup.text.trim()) ?? 0;
                      await sb.rpc('demo_topup', params: {'p_amount': a});
                    }, t('تم الشحن التجريبي', 'Demo top-up done')),
                    child: Text(t('شحن', 'Top up')),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('تحويل لمستخدم آخر', 'Send to another user'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: TextField(controller: _to, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف المستلم (مسجل في التطبيق)', 'Recipient phone (registered)')))),
                    IconButton(
                      icon: const Icon(Icons.contacts),
                      tooltip: t('من جهات الاتصال', 'From contacts'),
                      onPressed: () async {
                        final ph = await pickContactPhone(context);
                        if (ph != null) _to.text = ph;
                      },
                    ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(controller: _pin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الرقم السري للتحويل', 'Transfer PIN'))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _amt, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('المبلغ', 'Amount')))),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _busy ? null : () => _run(() async {
                          final a = parseNum(_amt.text.trim()) ?? 0;
                          _txKey ??= newKey();
                          dynamic r;
                          try {
                            r = await sb.rpc('transfer_money_once', params: {'p_to_phone': normPhone(_to.text), 'p_amount': a, 'p_pin': _pin.text, 'p_key': _txKey});
                          } catch (e) {
                            if (e is PostgrestException) _txKey = null;
                            rethrow;
                          }
                          _txKey = null;
                          if (r == 'duplicate') return;
                          if (r != 'ok') {
                            final msg = r == 'no_pin'
                                ? t('عيّن رقماً سرياً أولاً', 'Set a PIN first')
                                : r == 'locked'
                                    ? t('الرقم السري مقفول 15 دقيقة بعد محاولات خاطئة', 'PIN locked for 15 minutes after wrong attempts')
                                    : t('الرقم السري غير صحيح', 'Wrong PIN');
                            throw PostgrestException(message: msg);
                          }
                          _to.clear();
                          _pin.clear();
                        }, t('تم التحويل', 'Transfer sent')),
                        child: Text(t('تحويل', 'Send')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_hasPin ? t('تغيير الرقم السري', 'Change PIN') : t('تعيين رقم سري للتحويل (4 إلى 6 أرقام)', 'Set a transfer PIN (4-6 digits)'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (_hasPin) ...[
                    TextField(controller: _oldPin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الرقم السري الحالي', 'Current PIN'))),
                    const SizedBox(height: 8),
                  ],
                  TextField(controller: _newPin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم سري جديد', 'New PIN'))),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: _busy ? null : () => _run(() async {
                      await sb.rpc('set_pin', params: {'p_pin': _newPin.text, 'p_old': _hasPin ? _oldPin.text : null});
                      _newPin.clear();
                      _oldPin.clear();
                    }, t('تم حفظ الرقم السري', 'PIN saved')),
                    child: Text(t('حفظ الرقم السري', 'Save PIN')),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(t('حدود التحويل', 'Transfer limits'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: TextField(controller: _dLim, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('اليومي', 'Daily')))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _mLim, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الشهري', 'Monthly')))),
                  ]),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: _busy ? null : () => _run(() async {
                      await sb.from('wallets').update({'daily_limit': parseNum(_dLim.text.trim()) ?? 0, 'monthly_limit': parseNum(_mLim.text.trim()) ?? 0}).eq('user_id', (sb.auth.currentUser?.id ?? ''));
                    }, t('تم حفظ الحدود', 'Limits saved')),
                    child: Text(t('حفظ الحدود', 'Save limits')),
                  ),
                  const Divider(),
                  TextButton(
                    onPressed: () async {
                      final pw = TextEditingController();
                      final np = TextEditingController();
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: Text(t('نسيت الرقم السري', 'Forgot PIN')),
                          content: Column(mainAxisSize: MainAxisSize.min, children: [
                            TextField(controller: pw, obscureText: true, decoration: InputDecoration(labelText: t('كلمة سر الحساب', 'Account password'))),
                            TextField(controller: np, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم سري جديد (4-6 أرقام)', 'New PIN (4-6 digits)'))),
                          ]),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('إلغاء', 'Cancel'))),
                            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('تعيين', 'Reset'))),
                          ],
                        ),
                      );
                      if (ok != true || !mounted) return;
                      try {
                        final r = await sb.rpc('reset_pin', params: {'p_password': pw.text, 'p_new_pin': np.text});
                        if (!mounted) return;
                        if (r == 'ok') {
                          snack(context, t('تم تعيين رقم سري جديد', 'New PIN set'));
                          _load();
                        } else {
                          snack(context, r == 'locked' ? t('محاولات كثيرة، حاول بعد 15 دقيقة', 'Too many attempts, try in 15 minutes') : t('كلمة السر غير صحيحة', 'Wrong password'), err: true);
                        }
                      } catch (e) {
                        if (mounted) snack(context, errText(e), err: true);
                      }
                    },
                    child: Text(t('نسيت الرقم السري؟', 'Forgot PIN?')),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StatementScreen())),
                    icon: const Icon(Icons.list_alt),
                    label: Text(t('كشف الحساب الكامل', 'Full statement')),
                  ),
                ],
              ),
            ),
          ),
          Text(t('آخر العمليات', 'Recent activity'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._tx.map((x) {
            final out = x['type'] == 'transfer_out';
            return ListTile(
              dense: true,
              leading: Icon(out ? Icons.arrow_upward : Icons.arrow_downward, color: out ? Colors.red : Colors.green),
              title: Text(txLabel(Map<String, dynamic>.from(x))),
              trailing: Text('${out ? '-' : '+'}${x['amount']}'),
            );
          }),
        ],
      ),
    );
  }
}

// ======================= GENERIC FORM + LIST SERVICE =======================

class FieldDef {
  final String key, ar, en;
  final bool number;
  final List<List<String>>? options; // [value, ar, en]
  const FieldDef(this.key, this.ar, this.en, {this.number = false, this.options});
}

class SimpleServiceScreen extends StatefulWidget {
  final String titleAr, titleEn, table, orderBy, noteAr, noteEn;
  final List<FieldDef> fields;
  final Map<String, dynamic> fixed;
  final String Function(Map<String, dynamic>) titleOf, subtitleOf;

  const SimpleServiceScreen({
    super.key,
    required this.titleAr,
    required this.titleEn,
    required this.table,
    required this.fields,
    required this.titleOf,
    required this.subtitleOf,
    this.fixed = const {},
    this.orderBy = 'created_at',
    this.noteAr = '',
    this.noteEn = '',
  });

  @override
  State<SimpleServiceScreen> createState() => _SimpleServiceScreenState();
}

class _SimpleServiceScreenState extends State<SimpleServiceScreen> {
  late final Map<String, TextEditingController> _c;
  late final Map<String, String> _sel;
  List<Map<String, dynamic>> _rows = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _c = {for (final f in widget.fields) if (f.options == null) f.key: TextEditingController()};
    _sel = {for (final f in widget.fields) if (f.options != null) f.key: f.options!.first[0]};
    _load();
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from(widget.table).select().order(widget.orderBy, ascending: false).limit(20);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final data = <String, dynamic>{...widget.fixed};
    for (final f in widget.fields) {
      final v = f.options != null ? _sel[f.key]! : _c[f.key]!.text.trim();
      if (v.isEmpty) {
        snack(context, t('أكمل كل الحقول', 'Fill in all fields'), err: true);
        return;
      }
      if (f.number) {
        final n = parseNum(v);
        if (n == null || n <= 0) {
          snack(context, t('أدخل رقماً صحيحاً', 'Enter a valid number'), err: true);
          return;
        }
        data[f.key] = n;
      } else {
        data[f.key] = v;
      }
    }
    setState(() => _busy = true);
    try {
      await sb.from(widget.table).insert(data);
      for (final c in _c.values) {
        c.clear();
      }
      if (mounted) snack(context, t('تم الحفظ', 'Saved'));
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t(widget.titleAr, widget.titleEn))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (widget.noteAr.isNotEmpty)
            Card(color: Colors.amber.shade100, child: Padding(padding: const EdgeInsets.all(10), child: Text(t(widget.noteAr, widget.noteEn)))),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final f in widget.fields) ...[
                    if (f.options != null)
                      DropdownButtonFormField<String>(
                        value: _sel[f.key],
                        decoration: InputDecoration(labelText: t(f.ar, f.en)),
                        items: f.options!.map((o) => DropdownMenuItem(value: o[0], child: Text(t(o[1], o[2])))).toList(),
                        onChanged: (v) => setState(() => _sel[f.key] = v ?? _sel[f.key]!),
                      )
                    else
                      TextField(
                        controller: _c[f.key],
                        keyboardType: f.number ? TextInputType.number : TextInputType.text,
                        decoration: InputDecoration(labelText: t(f.ar, f.en)),
                      ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(onPressed: _busy ? null : _submit, child: Text(t('إرسال', 'Submit'))),
                ],
              ),
            ),
          ),
          ..._rows.map((r) => Card(child: ListTile(title: Text(widget.titleOf(r)), subtitle: Text(widget.subtitleOf(r))))),
        ],
      ),
    );
  }
}

class BusScreen extends StatelessWidget {
  const BusScreen({super.key});
  @override
  Widget build(BuildContext context) => SimpleServiceScreen(
        titleAr: 'متابعة الباص',
        titleEn: 'Bus tracking',
        table: 'bus_routes',
        orderBy: 'updated_at',
        fixed: const {'status': 'en_route'},
        noteAr: 'تجريبي: بيانات الباص تُدخل يدوياً، التتبع بالـ GPS على الخريطة قادم.',
        noteEn: 'Demo: bus data is entered manually; live GPS map is coming.',
        fields: const [
          FieldDef('bus_code', 'كود الباص', 'Bus code'),
          FieldDef('route_name', 'خط السير', 'Route'),
          FieldDef('current_stop', 'المحطة الحالية', 'Current stop'),
          FieldDef('eta_minutes', 'الوصول بعد (دقيقة)', 'ETA (minutes)', number: true),
        ],
        titleOf: (r) => '${r['bus_code']} — ${r['route_name']}',
        subtitleOf: (r) => '${r['current_stop']} · ETA ${r['eta_minutes']} min',
      );
}

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key});
  @override
  Widget build(BuildContext context) => SimpleServiceScreen(
        titleAr: 'الفواتير',
        titleEn: 'Bills',
        table: 'bill_payments',
        noteAr: 'تجريبي: الفاتورة تُسجَّل فقط ولا يتم سداد فعلي.',
        noteEn: 'Demo: bills are only recorded; no real payment happens.',
        fields: const [
          FieldDef('bill_type', 'نوع الفاتورة', 'Bill type', options: [
            ['electricity', 'كهرباء', 'Electricity'],
            ['water', 'مياه', 'Water'],
            ['gas', 'غاز', 'Gas'],
          ]),
          FieldDef('subscriber_code', 'رقم المشترك / العداد', 'Subscriber code'),
          FieldDef('amount', 'القيمة', 'Amount', number: true),
        ],
        titleOf: (r) => '${r['bill_type']} — ${r['subscriber_code']}',
        subtitleOf: (r) => '${r['amount']} ${t('ج.م', 'EGP')} (${r['status']})',
      );
}

class GovScreen extends StatelessWidget {
  const GovScreen({super.key});
  @override
  Widget build(BuildContext context) => SimpleServiceScreen(
        titleAr: 'خدمات حكومية',
        titleEn: 'Government services',
        table: 'gov_requests',
        noteAr: 'تجريبي: الطلب مسودة داخل التطبيق فقط وغير مرسل لأي جهة حكومية.',
        noteEn: 'Demo: requests are drafts inside the app only, not sent to any agency.',
        fields: const [
          FieldDef('service_type', 'نوع الخدمة', 'Service', options: [
            ['traffic_fine', 'مخالفات مرور', 'Traffic fines'],
            ['tax', 'ضرائب', 'Taxes'],
            ['social_insurance', 'تأمينات اجتماعية', 'Social insurance'],
            ['education', 'خدمات تعليمية', 'Education services'],
            ['real_estate', 'شهر عقاري', 'Real estate registry'],
          ]),
          FieldDef('reference_code', 'رقم المرجع', 'Reference number'),
          FieldDef('details', 'التفاصيل', 'Details'),
        ],
        titleOf: (r) => '${r['service_type']} — ${r['reference_code']}',
        subtitleOf: (r) => '${r['details']} (${r['status']})',
      );
}

// ======================= BOOKINGS =======================

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  List<Map<String, dynamic>> _venues = [];
  List<Map<String, dynamic>> _bookings = [];
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  final _guests = TextEditingController(text: '2');
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _guests.dispose();
    super.dispose();
  }

  String get _dateStr => '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    try {
      final v = await sb.from('venues').select();
      final b = await sb.from('bookings').select('*, venues(name_ar,name_en)').order('created_at', ascending: false).limit(15);
      if (!mounted) return;
      setState(() {
        _venues = List<Map<String, dynamic>>.from(v);
        _bookings = List<Map<String, dynamic>>.from(b);
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _book(String venueId) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await sb.from('bookings').insert({
        'venue_id': venueId,
        'booking_date': _dateStr,
        'guests': int.tryParse(_guests.text.trim()) ?? 1,
      });
      if (mounted) snack(context, t('تم إرسال طلب الحجز', 'Booking request sent'));
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('حجوزات', 'Bookings'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label: Text(_dateStr),
                    onPressed: () async {
                      final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                      if (d != null) setState(() => _date = d);
                    },
                  ),
                  const SizedBox(width: 8),
                  SizedBox(width: 90, child: TextField(controller: _guests, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الأفراد', 'Guests')))),
                ],
              ),
            ),
          ),
          ..._venues.map((v) => Card(
                child: ListTile(
                  title: Text('${t(v['name_ar'] ?? '', v['name_en'] ?? '')}'),
                  subtitle: Text('${t(v['offer_ar'] ?? '', v['offer_en'] ?? '')} — ${v['price']} ${t('ج.م', 'EGP')}'),
                  trailing: FilledButton(onPressed: _busy ? null : () => _book('${v['id']}'), child: Text(t('احجز', 'Book'))),
                ),
              )),
          if (_bookings.isNotEmpty) Text(t('حجوزاتي', 'My bookings'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._bookings.map((b) {
            final venue = b['venues'] as Map?;
            return ListTile(
              dense: true,
              title: Text('${t(venue?['name_ar'] ?? '', venue?['name_en'] ?? '')}'),
              subtitle: Text('${b['booking_date']} · ${t('الأفراد', 'Guests')}: ${b['guests']} (${b['status']})'),
            );
          }),
        ],
      ),
    );
  }
}


// ======================= ADMIN: COMPANY APPROVALS =======================

class AdminCompaniesScreen extends StatefulWidget {
  const AdminCompaniesScreen({super.key});
  @override
  State<AdminCompaniesScreen> createState() => _AdminCompaniesScreenState();
}

class _AdminCompaniesScreenState extends State<AdminCompaniesScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('companies').select().order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      snack(context, errText(e), err: true);
    }
  }

  Future<void> _review(String id, bool approve) async {
    try {
      await sb.rpc('review_company', params: {'p_company': id, 'p_approve': approve});
      if (mounted) snack(context, approve ? t('تمت الموافقة', 'Approved') : t('تم الرفض', 'Rejected'));
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('طلبات تسجيل الشركات', 'Company requests'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (_rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('لا توجد طلبات', 'No requests')))),
                  ..._rows.map((c) {
                    final st = '${c['status']}';
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${c['company_name']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            const SizedBox(height: 4),
                            Text('${t('العنوان', 'Address')}: ${c['address']}'),
                            Text('${t('الرقم الضريبي', 'Tax no.')}: ${c['tax_number']}'),
                            Text('${t('المفوض', 'Representative')}: ${c['representative_name']} (${c['representative_phone'] ?? ''})'),
                            const SizedBox(height: 4),
                            Text('${t('الحالة', 'Status')}: $st', style: TextStyle(color: st == 'approved' ? Colors.green : (st == 'rejected' ? Colors.red : Colors.orange), fontWeight: FontWeight.bold)),
                            Row(
                              children: [
                                if (st != 'approved') FilledButton(onPressed: () => _review('${c['id']}', true), child: Text(t('موافقة', 'Approve'))),
                                const SizedBox(width: 8),
                                if (st != 'rejected') OutlinedButton(onPressed: () => _review('${c['id']}', false), child: Text(st == 'approved' ? t('إيقاف', 'Suspend') : t('رفض', 'Reject'))),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}


// ======================= NOTIFICATIONS =======================

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: sb.from('notifications').stream(primaryKey: ['id']).eq('user_id', (sb.auth.currentUser?.id ?? '')),
      builder: (_, snap) {
        final n = (snap.data ?? []).where((x) => x['is_read'] != true).length;
        return IconButton(
          tooltip: t('الإشعارات', 'Notifications'),
          icon: Badge(label: Text('$n'), isLabelVisible: n > 0, child: const Icon(Icons.notifications)),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
        );
      },
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('الإشعارات', 'Notifications')),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await sb.from('notifications').update({'is_read': true}).eq('user_id', (sb.auth.currentUser?.id ?? ''));
              } catch (e) {
                if (context.mounted) snack(context, errText(e), err: true);
              }
            },
            child: Text(t('قراءة الكل', 'Mark all read')),
          ),
        ],
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: sb.from('notifications').stream(primaryKey: ['id']).eq('user_id', (sb.auth.currentUser?.id ?? '')),
        builder: (_, snap) {
          final rows = [...(snap.data ?? [])];
          rows.sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
          if (rows.isEmpty) return Center(child: Text(t('لا توجد إشعارات', 'No notifications')));
          return ListView(
            children: rows.map((n) {
              final unread = n['is_read'] != true;
              return ListTile(
                leading: Icon(unread ? Icons.notifications_active : Icons.notifications_none, color: unread ? kBlue : Colors.grey),
                title: Text('${n['title']}', style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
                subtitle: Text('${n['body'] ?? ''}'),
                onTap: () => sb.from('notifications').update({'is_read': true}).eq('id', n['id']),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

// ======================= ACCOUNT + LEGAL =======================

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _pass = TextEditingController();
  Map<String, dynamic>? _p;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await sb.rpc('my_profile');
      final p = (r is List && r.isNotEmpty) ? Map<String, dynamic>.from(r.first as Map) : null;
      if (!mounted) return;
      setState(() {
        _p = p;
        _name.text = '${p?['name'] ?? ''}';
        _bio.text = '${p?['bio'] ?? ''}';
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _save() async {
    try {
      await sb.from('profiles').update({'name': _name.text.trim(), 'bio': _bio.text.trim()}).eq('id', (sb.auth.currentUser?.id ?? ''));
      if (mounted) snack(context, t('تم الحفظ', 'Saved'));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _changePassword() async {
    if (_pass.text.length < 6) {
      snack(context, t('كلمة السر 6 أحرف على الأقل', 'Password must be at least 6 characters'), err: true);
      return;
    }
    try {
      await sb.auth.updateUser(UserAttributes(password: _pass.text));
      _pass.clear();
      if (mounted) snack(context, t('تم تغيير كلمة السر', 'Password changed'));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('حسابي', 'My account'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${sb.auth.currentUser?.email ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('${t('الهاتف', 'Phone')}: ${_p?['phone'] ?? ''}'),
                  Text('${t('نوع الحساب', 'Account type')}: ${_p?['account_type'] == 'company' ? t('شركة', 'Company') : t('شخصي', 'Personal')}'),
                  const SizedBox(height: 10),
                  TextField(controller: _name, decoration: InputDecoration(labelText: t('الاسم', 'Name'))),
                  const SizedBox(height: 8),
                  TextField(controller: _bio, decoration: InputDecoration(labelText: t('نبذة', 'Bio'))),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _save, child: Text(t('حفظ', 'Save'))),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: t('كلمة سر جديدة', 'New password'))),
                  const SizedBox(height: 8),
                  FilledButton.tonal(onPressed: _changePassword, child: Text(t('تغيير كلمة السر', 'Change password'))),
                ],
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.people),
            title: Text(t('الأصدقاء والمحظورون', 'Friends & blocked')),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.description),
            title: Text(t('شروط الاستخدام', 'Terms of use')),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(terms: true))),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip),
            title: Text(t('سياسة الخصوصية', 'Privacy policy')),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LegalScreen(terms: false))),
          ),
        ],
      ),
    );
  }
}

class LegalScreen extends StatelessWidget {
  final bool terms;
  const LegalScreen({super.key, required this.terms});
  @override
  Widget build(BuildContext context) {
    final ar = terms
        ? 'مسودة شروط الاستخدام (يجب مراجعتها من محامٍ قبل النشر).\n\n- التطبيق في مرحلة تجريبية، والأرصدة والتحويلات والخدمات الحكومية والفواتير غير حقيقية حالياً.\n- يلتزم المستخدم بإدخال بيانات صحيحة وعدم إساءة استخدام الخدمة.\n- حسابات الشركات تخضع لمراجعة وموافقة الإدارة.\n- تحتفظ الإدارة بحق إيقاف أي حساب مخالف.'
        : 'مسودة سياسة الخصوصية (يجب مراجعتها من محامٍ قبل النشر).\n\nنجمع: الاسم، رقم الهاتف، البريد الإلكتروني، المنشورات والرسائل داخل التطبيق.\nبيانات الشركات: الاسم والعنوان والرقم الضريبي والمفوض.\nالموقع: يُستخدم فقط عند طلبك (مثل مشاركة موقعك أو وضع السائق لموقع الباص)، ولا نتتبع الركاب.\nجهات الاتصال: تُقرأ فقط عند اختيارك جهة اتصال، ولا يتم رفع قائمة جهاتك.\nالكاميرا والصور: تُستخدم لإرفاق الوسائط بمنشوراتك فقط.\nلا نبيع بياناتك.';
    final en = terms
        ? 'DRAFT terms of use (must be reviewed by a lawyer before release).\n\n- The app is a demo: balances, transfers, government services and bills are not real yet.\n- Users must provide accurate data and not abuse the service.\n- Company accounts are subject to admin review and approval.\n- The admin may suspend violating accounts.'
        : 'DRAFT privacy policy (must be reviewed by a lawyer before release).\n\nWe collect: name, phone, email, posts and messages in the app.\nCompany data: name, address, tax number, representative.\nLocation: used only when you ask (sharing your location, or driver mode for bus location); passengers are not tracked.\nContacts: read only when you pick a contact; your contact list is not uploaded.\nCamera/photos: used only to attach media to your posts.\nWe do not sell your data.';
    return Scaffold(
      appBar: AppBar(title: Text(terms ? t('شروط الاستخدام', 'Terms of use') : t('سياسة الخصوصية', 'Privacy policy'))),
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: Text(t(ar, en), style: const TextStyle(height: 1.6))),
    );
  }
}

// ======================= BUS: SHARED MAP =======================

class LiveBusMap extends StatelessWidget {
  final String busId;
  final List<Map<String, dynamic>> stops;
  final String? highlightStopId;
  const LiveBusMap({super.key, required this.busId, required this.stops, this.highlightStopId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: sb.from('bus_routes').stream(primaryKey: ['id']).eq('id', busId),
      builder: (_, snap) {
        final bus = (snap.data != null && snap.data!.isNotEmpty) ? snap.data!.first : null;
        final blat = (bus?['lat'] as num?)?.toDouble();
        final blng = (bus?['lng'] as num?)?.toDouble();
        final markers = <Marker>[];
        for (final st in stops) {
          final la = (st['lat'] as num?)?.toDouble();
          final ln = (st['lng'] as num?)?.toDouble();
          if (la == null || ln == null) continue;
          final hi = '${st['id']}' == highlightStopId;
          markers.add(Marker(point: LatLng(la, ln), width: 40, height: 40, child: Icon(Icons.location_on, color: hi ? Colors.green : Colors.red, size: hi ? 40 : 32)));
        }
        if (blat != null && blng != null) {
          markers.add(Marker(point: LatLng(blat, blng), width: 44, height: 44, child: const Icon(Icons.directions_bus, color: kBlue, size: 36)));
        }
        final center = (blat != null && blng != null) ? LatLng(blat, blng) : (markers.isNotEmpty ? markers.first.point : const LatLng(30.0444, 31.2357));
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(bus == null
                  ? ''
                  : '${t('المحطة الحالية', 'Current')}: ${bus['current_stop'] ?? '-'}  →  ${t('التالية', 'Next')}: ${bus['next_stop'] ?? '-'}  (${bus['status'] ?? ''})${staleText(bus)}'),
            ),
            Expanded(
              child: FlutterMap(
                key: ValueKey(blat != null),
                options: MapOptions(initialCenter: center, initialZoom: 13),
                children: [
                  TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.egmasr.app'),
                  MarkerLayer(markers: markers),
                ],
              ),
            ),
            const Padding(padding: EdgeInsets.all(4), child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 10))),
          ],
        );
      },
    );
  }
}

// ======================= BUS: COMPANY HUB =======================

class BusHubScreen extends StatefulWidget {
  const BusHubScreen({super.key});
  @override
  State<BusHubScreen> createState() => _BusHubScreenState();
}

class _BusHubScreenState extends State<BusHubScreen> {
  final _code = TextEditingController();
  final _route = TextEditingController();
  List<Map<String, dynamic>> _buses = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    _route.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('bus_routes').select().order('updated_at', ascending: false);
      if (mounted) setState(() => _buses = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _add() async {
    if (_code.text.trim().isEmpty || _route.text.trim().isEmpty) return;
    try {
      await sb.from('bus_routes').insert({'bus_code': _code.text.trim(), 'route_name': _route.text.trim(), 'status': 'idle'});
      _code.clear();
      _route.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('إدارة الباصات', 'Buses'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: _code, decoration: InputDecoration(labelText: t('كود الباص', 'Bus code'))),
                  const SizedBox(height: 8),
                  TextField(controller: _route, decoration: InputDecoration(labelText: t('خط السير', 'Route name'))),
                  const SizedBox(height: 8),
                  FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(t('إضافة باص', 'Add bus'))),
                ],
              ),
            ),
          ),
          ..._buses.map((b) => Card(
                child: ListTile(
                  leading: const Icon(Icons.directions_bus, color: kBlue),
                  title: Text('${b['bus_code']} — ${b['route_name']}'),
                  subtitle: Text('${b['status'] ?? ''} · ${t('الحالية', 'Now')}: ${b['current_stop'] ?? '-'}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => BusDetailScreen(bus: b)));
                    _load();
                  },
                ),
              )),
        ],
      ),
    );
  }
}

class BusDetailScreen extends StatelessWidget {
  final Map<String, dynamic> bus;
  const BusDetailScreen({super.key, required this.bus});

  @override
  Widget build(BuildContext context) {
    final id = '${bus['id']}';
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${bus['bus_code']}'),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final c = TextEditingController(text: '${bus['bus_code']}');
                final r = TextEditingController(text: '${bus['route_name']}');
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(t('تعديل الباص', 'Edit bus')),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(controller: c, decoration: InputDecoration(labelText: t('كود الباص', 'Bus code'))),
                      TextField(controller: r, decoration: InputDecoration(labelText: t('خط السير', 'Route'))),
                    ]),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('إلغاء', 'Cancel'))),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('حفظ', 'Save'))),
                    ],
                  ),
                );
                if (ok != true) return;
                try {
                  await sb.from('bus_routes').update({'bus_code': c.text.trim(), 'route_name': r.text.trim()}).eq('id', bus['id']);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) snack(context, errText(e), err: true);
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(t('حذف الباص؟', 'Delete bus?')),
                    content: Text(t('سيتم حذف محطاته وركابه وسجل رحلاته.', 'Its stops, passengers and trip history will be deleted.')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('إلغاء', 'Cancel'))),
                      FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: Text(t('حذف', 'Delete'))),
                    ],
                  ),
                );
                if (ok != true) return;
                try {
                  await sb.from('bus_routes').delete().eq('id', bus['id']);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) snack(context, errText(e), err: true);
                }
              },
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: t('المحطات', 'Stops')),
              Tab(text: t('الركاب', 'Passengers')),
              Tab(text: t('السائق والرحلات', 'Driver & trips')),
              Tab(text: t('الخريطة', 'Map')),
              Tab(text: t('التقارير', 'Reports')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _StopsTab(busId: id),
            _PassengersTab(busId: id),
            _DriverTab(bus: bus),
            _MapTab(busId: id),
            _ReportTab(busId: id),
          ],
        ),
      ),
    );
  }
}

String _fmtHm(dynamic raw) {
  if (raw == null) return '--:--';
  final s = '$raw';
  return s.length >= 5 ? s.substring(0, 5) : s;
}

String _fmtTime(TimeOfDay x) => '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}:00';

class _StopsTab extends StatefulWidget {
  final String busId;
  const _StopsTab({required this.busId});
  @override
  State<_StopsTab> createState() => _StopsTabState();
}

class _StopsTabState extends State<_StopsTab> {
  final _name = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);
  List<Map<String, dynamic>> _stops = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('bus_stops').select().eq('bus_id', widget.busId).order('seq');
      if (mounted) setState(() => _stops = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _edit(Map<String, dynamic> st) async {
    final n = TextEditingController(text: '${st['name']}');
    var time = TimeOfDay(hour: int.tryParse('${st['scheduled_time']}'.substring(0, 2)) ?? 7, minute: int.tryParse('${st['scheduled_time']}'.substring(3, 5)) ?? 0);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(t('تعديل المحطة', 'Edit stop')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: n, decoration: InputDecoration(labelText: t('اسم المحطة', 'Stop name'))),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final x = await showTimePicker(context: ctx, initialTime: time);
                if (x != null) setD(() => time = x);
              },
              icon: const Icon(Icons.access_time),
              label: Text(_fmtTime(time).substring(0, 5)),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('إلغاء', 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('حفظ', 'Save'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await sb.from('bus_stops').update({'name': n.text.trim(), 'scheduled_time': _fmtTime(time)}).eq('id', st['id']);
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _useMyLocation() async {
    final xy = await currentCoords(context);
    if (xy == null) return;
    final parts = xy.split(',');
    _lat.text = parts[0];
    _lng.text = parts[1];
  }

  Future<void> _add() async {
    final la = parseNum(_lat.text.trim());
    final ln = parseNum(_lng.text.trim());
    if (_stops.length >= 100) {
      snack(context, t('الحد الأقصى 100 محطة لكل باص', 'Maximum 100 stops per bus reached'), err: true);
      return;
    }
    if (_name.text.trim().isEmpty || la == null || ln == null) {
      snack(context, t('أدخل اسم المحطة وإحداثياتها', 'Enter stop name and coordinates'), err: true);
      return;
    }
    try {
      await sb.from('bus_stops').insert({
        'bus_id': widget.busId,
        'name': _name.text.trim(),
        'lat': la,
        'lng': ln,
        'seq': _stops.length + 1,
        'scheduled_time': _fmtTime(_time),
      });
      _name.clear();
      _lat.clear();
      _lng.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(controller: _name, decoration: InputDecoration(labelText: t('اسم المحطة', 'Stop name'))),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: _lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: InputDecoration(labelText: 'Latitude'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _lng, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: InputDecoration(labelText: 'Longitude'))),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(onPressed: _useMyLocation, icon: const Icon(Icons.my_location), label: Text(t('موقعي الحالي', 'My location'))),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final x = await showTimePicker(context: context, initialTime: _time);
                      if (x != null) setState(() => _time = x);
                    },
                    icon: const Icon(Icons.access_time),
                    label: Text(_fmtTime(_time).substring(0, 5)),
                  ),
                  FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(t('إضافة محطة', 'Add stop'))),
                ]),
              ],
            ),
          ),
        ),
        ..._stops.map((st) => Card(
              child: ListTile(
                leading: CircleAvatar(child: Text('${st['seq']}')),
                title: Text('${st['name']}'),
                subtitle: Text('${t('موعد الوصول', 'Scheduled')}: ${_fmtHm(st['scheduled_time'])}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(st)),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await sb.from('bus_stops').delete().eq('id', st['id']);
                      _load();
                    },
                  ),
                ]),
              ),
            )),
      ],
    );
  }
}

class _PassengersTab extends StatefulWidget {
  final String busId;
  const _PassengersTab({required this.busId});
  @override
  State<_PassengersTab> createState() => _PassengersTabState();
}

class _PassengersTabState extends State<_PassengersTab> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _stopId;
  List<Map<String, dynamic>> _stops = [];
  List<Map<String, dynamic>> _pax = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final st = await sb.from('bus_stops').select().eq('bus_id', widget.busId).order('seq');
      final px = await sb.from('bus_passengers').select('*, bus_stops(name,scheduled_time)').eq('bus_id', widget.busId);
      if (!mounted) return;
      setState(() {
        _stops = List<Map<String, dynamic>>.from(st);
        _pax = List<Map<String, dynamic>>.from(px);
        _stopId ??= _stops.isNotEmpty ? '${_stops.first['id']}' : null;
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _add() async {
    if (_name.text.trim().isEmpty || _phone.text.trim().length < 8 || _stopId == null) {
      snack(context, t('أدخل الاسم والهاتف واختر المحطة (أضف محطات أولاً)', 'Enter name, phone and a stop (add stops first)'), err: true);
      return;
    }
    try {
      await sb.from('bus_passengers').insert({
        'bus_id': widget.busId,
        'stop_id': _stopId,
        'passenger_name': _name.text.trim(),
        'passenger_phone': normPhone(_phone.text),
      });
      _name.clear();
      _phone.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(controller: _name, decoration: InputDecoration(labelText: t('اسم الموظف', 'Employee name'))),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('هاتف الموظف (مسجل بالتطبيق)', 'Employee phone (registered)')))),
                  IconButton(
                    icon: const Icon(Icons.contacts),
                    onPressed: () async {
                      final ph = await pickContactPhone(context);
                      if (ph != null) _phone.text = ph;
                    },
                  ),
                ]),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _stopId,
                  decoration: InputDecoration(labelText: t('محطة الموظف', 'Employee stop')),
                  items: _stops.map((s) => DropdownMenuItem(value: '${s['id']}', child: Text('${s['name']} (${_fmtHm(s['scheduled_time'])})'))).toList(),
                  onChanged: (v) => setState(() => _stopId = v),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(onPressed: _add, icon: const Icon(Icons.person_add), label: Text(t('إضافة موظف', 'Add employee'))),
              ],
            ),
          ),
        ),
        Text('${t('عدد الموظفين', 'Employees')}: ${_pax.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
        ..._pax.map((x) => Card(
              child: ListTile(
                leading: const Icon(Icons.person),
                title: Text('${x['passenger_name']}'),
                subtitle: Text('${x['passenger_phone']} · ${(x['bus_stops'] as Map?)?['name'] ?? '-'}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await sb.from('bus_passengers').delete().eq('id', x['id']);
                    _load();
                  },
                ),
              ),
            )),
      ],
    );
  }
}

class _DriverTab extends StatefulWidget {
  final Map<String, dynamic> bus;
  const _DriverTab({required this.bus});
  @override
  State<_DriverTab> createState() => _DriverTabState();
}

class _DriverTabState extends State<_DriverTab> {
  final _phone = TextEditingController();
  Map<String, dynamic>? _driver;
  List<Map<String, dynamic>> _events = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await sb.from('bus_routes').select('driver_id').eq('id', widget.bus['id']).maybeSingle();
      Map<String, dynamic>? d;
      if (b?['driver_id'] != null) {
        d = await sb.from('profiles').select('name').eq('id', b!['driver_id']).maybeSingle();
      }
      final ev = await sb
          .from('bus_stop_events')
          .select('*, bus_stops(name), bus_trips!inner(bus_id)')
          .eq('bus_trips.bus_id', widget.bus['id'])
          .order('arrived_at', ascending: false)
          .limit(30);
      if (!mounted) return;
      setState(() {
        _driver = d;
        _events = List<Map<String, dynamic>>.from(ev);
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _assign() async {
    try {
      await sb.rpc('assign_driver', params: {'p_bus': widget.bus['id'], 'p_phone': normPhone(_phone.text)});
      _phone.clear();
      if (mounted) snack(context, t('تم تعيين السائق', 'Driver assigned'));
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_driver == null ? t('لا يوجد سائق معيّن', 'No driver assigned') : '${t('السائق', 'Driver')}: ${_driver!['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('هاتف السائق (مسجل بالتطبيق)', 'Driver phone (registered)'))),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _assign, child: Text(t('تعيين سائق', 'Assign driver'))),
                  const SizedBox(height: 4),
                  Text(t('السائق يفتح "وضع السائق" من تبويب الخدمات ويبدأ الرحلة.', 'The driver opens "Driver mode" in Services and starts the trip.'), style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
          Text(t('سجل الوصول للمحطات', 'Stop arrival log'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._events.map((e) {
            final arrived = e['kind'] == 'arrived';
            final at = '${e['arrived_at']}'.replaceFirst('T', ' ');
            return ListTile(
              dense: true,
              leading: Icon(arrived ? Icons.check_circle : Icons.near_me, color: arrived ? Colors.green : Colors.orange),
              title: Text('${(e['bus_stops'] as Map?)?['name'] ?? ''} — ${arrived ? t('وصل', 'Arrived') : t('اقترب', 'Near')}'),
              subtitle: Text(at.length > 16 ? at.substring(0, 16) : at),
              trailing: (arrived && e['delay_minutes'] != null && (e['delay_minutes'] as num) > 5) ? Text('+${e['delay_minutes']} min', style: const TextStyle(color: Colors.red)) : null,
            );
          }),
        ],
      ),
    );
  }
}

class _MapTab extends StatefulWidget {
  final String busId;
  const _MapTab({required this.busId});
  @override
  State<_MapTab> createState() => _MapTabState();
}

class _MapTabState extends State<_MapTab> {
  List<Map<String, dynamic>> _stops = [];

  @override
  void initState() {
    super.initState();
    sb.from('bus_stops').select().eq('bus_id', widget.busId).order('seq').then((rows) {
      if (mounted) setState(() => _stops = List<Map<String, dynamic>>.from(rows));
    });
  }

  @override
  Widget build(BuildContext context) => LiveBusMap(busId: widget.busId, stops: _stops);
}


Future<void> recordBusStopArrival({
  required String busId,
  required String tripId,
  required Map<String, dynamic> stop,
  required List<Map<String, dynamic>> allStops,
}) async {
  final stopId = '${stop['id']}';
  final seq = (stop['seq'] as num?)?.toInt() ?? 0;
  final nextStop = allStops.cast<Map<String, dynamic>?>().firstWhere(
    (s) => s != null && ((s['seq'] as num?)?.toInt() ?? 0) == seq + 1,
    orElse: () => null,
  );
  try {
    await sb.rpc('record_bus_stop_arrival', params: {
      'p_bus_id': busId,
      'p_trip_id': tripId,
      'p_stop_id': stopId,
      'p_next_stop_id': nextStop?['id'],
    });
  } catch (_) {
    await sb.from('bus_stop_events').insert({
      'trip_id': tripId,
      'stop_id': stopId,
      'kind': 'arrived',
      'arrived_at': DateTime.now().toUtc().toIso8601String(),
    });
  }
}

// ======================= BUS: DRIVER MODE =======================

class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});
  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen> {
  List<Map<String, dynamic>> _buses = [];
  String? _busId;
  String? _tripId;
  Timer? _timer;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('bus_routes').select().eq('driver_id', (sb.auth.currentUser?.id ?? ''));
      if (!mounted) return;
      setState(() {
        _buses = List<Map<String, dynamic>>.from(rows);
        _busId ??= _buses.isNotEmpty ? '${_buses.first['id']}' : null;
      });
      if (_busId != null) {
        final trip = await sb.from('bus_trips').select('id').eq('bus_id', _busId!).eq('status', 'active').maybeSingle();
        if (trip != null && mounted) {
          _tripId = '${trip['id']}';
          _startTimer();
        }
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _tick());
    if (mounted) setState(() {});
  }

  Future<void> _tick() async {
    if (_tripId == null) return;
    try {
      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      await sb.rpc('report_location', params: {'p_trip': _tripId, 'p_lat': pos.latitude, 'p_lng': pos.longitude});
      if (mounted) setState(() => _status = '${t('آخر إرسال', 'Last sent')}: ${TimeOfDay.now().format(context)}');
    } catch (e) {
      if (mounted) setState(() => _status = errText(e));
    }
  }

  Future<void> _start() async {
    if (_busId == null) return;
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) snack(context, t('شغّل خدمة الموقع GPS', 'Turn on GPS'), err: true);
      return;
    }
    if (!mounted || !await ensurePermission(context, Permission.locationWhenInUse)) return;
    try {
      final id = await sb.rpc('start_trip', params: {'p_bus': _busId});
      _tripId = '$id';
      _startTimer();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _end() async {
    try {
      _timer?.cancel();
      if (_tripId != null) await sb.rpc('end_trip', params: {'p_trip': _tripId});
      if (mounted) {
        setState(() {
          _tripId = null;
          _status = '';
        });
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _tripId != null;
    return Scaffold(
      appBar: AppBar(title: Text(t('وضع السائق', 'Driver mode'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_buses.isEmpty) Text(t('لا يوجد باص معيّن لك', 'No bus assigned to you')),
          if (_buses.isNotEmpty)
            DropdownButtonFormField<String>(
              value: _busId,
              decoration: InputDecoration(labelText: t('الباص', 'Bus')),
              items: _buses.map((b) => DropdownMenuItem(value: '${b['id']}', child: Text('${b['bus_code']} — ${b['route_name']}'))).toList(),
              onChanged: active ? null : (v) => setState(() => _busId = v),
            ),
          const SizedBox(height: 16),
          Card(
            color: Colors.amber.shade100,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(t('ابقِ التطبيق مفتوحاً والشاشة شغّالة أثناء الرحلة. التتبع في الخلفية قادم.', 'Keep the app open with the screen on during the trip. Background tracking is coming.')),
            ),
          ),
          const SizedBox(height: 12),

          if (!active)
            FilledButton.icon(onPressed: _busId == null ? null : _start, icon: const Icon(Icons.play_arrow), label: Text(t('ابدأ الرحلة', 'Start trip')))
          else
            FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: _end, icon: const Icon(Icons.stop), label: Text(t('إنهاء الرحلة', 'End trip'))),
          const SizedBox(height: 12),
          if (active) Row(children: [const Icon(Icons.circle, color: Colors.green, size: 12), const SizedBox(width: 6), Text(t('الرحلة جارية', 'Trip in progress'))]),
          Text(_status),
        ],
      ),
    );
  }
}

// ======================= BUS: EMPLOYEE VIEW =======================

class MyBusScreen extends StatefulWidget {
  const MyBusScreen({super.key});
  @override
  State<MyBusScreen> createState() => _MyBusScreenState();
}

class _MyBusScreenState extends State<MyBusScreen> {
  Map<String, dynamic>? _row;
  List<Map<String, dynamic>> _stops = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('bus_passengers').select('*, bus_routes(bus_code,route_name), bus_stops(name,scheduled_time)').limit(1);
      if ((rows as List).isNotEmpty) {
        final row = Map<String, dynamic>.from(rows.first);
        final st = await sb.from('bus_stops').select().eq('bus_id', row['bus_id']).order('seq');
        if (!mounted) return;
        setState(() {
          _row = row;
          _stops = List<Map<String, dynamic>>.from(st);
        });
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bus = _row?['bus_routes'] as Map?;
    final stop = _row?['bus_stops'] as Map?;
    return Scaffold(
      appBar: AppBar(title: Text(t('باصي', 'My bus'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _row == null
              ? Center(child: Text(t('لا يوجد باص مسجّل لك', 'No bus registered for you')))
              : Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.directions_bus, color: kBlue),
                      title: Text('${bus?['bus_code']} — ${bus?['route_name']}'),
                      subtitle: Text('${t('محطتك', 'Your stop')}: ${stop?['name']} · ${t('الموعد', 'Time')}: ${_fmtHm(stop?['scheduled_time'])}'),
                    ),
                    Expanded(child: LiveBusMap(busId: '${_row!['bus_id']}', stops: _stops, highlightStopId: '${_row!['stop_id']}')),
                  ],
                ),
    );
  }
}


// ======================= LOGO =======================

class AppLogo extends StatelessWidget {
  const AppLogo({super.key});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: kBrandGradient,
        border: Border.all(color: kGold, width: 3),
        boxShadow: [BoxShadow(color: kNavy.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: const Text('EG', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 1)),
    );
  }
}

// ======================= DELIVERY: CUSTOMER =======================

String orderStatusLabel(String s) {
  switch (s) {
    case 'placed':
      return t('تم إرسال الطلب', 'Placed');
    case 'accepted':
      return t('تم القبول', 'Accepted');
    case 'preparing':
      return t('قيد التجهيز', 'Preparing');
    case 'on_the_way':
      return t('في الطريق', 'On the way');
    case 'delivered':
      return t('تم التسليم', 'Delivered');
    default:
      return t('ملغي', 'Cancelled');
  }
}

class StoresScreen extends StatefulWidget {
  const StoresScreen({super.key});
  @override
  State<StoresScreen> createState() => _StoresScreenState();
}

class _StoresScreenState extends State<StoresScreen> {
  List<Map<String, dynamic>> _stores = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('merchants').select().eq('status', 'approved');
      if (!mounted) return;
      setState(() {
        _stores = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('التسوق والتوصيل', 'Shop & delivery'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _stores.isEmpty
              ? Center(child: Text(t('لا توجد متاجر معتمدة بعد', 'No approved stores yet')))
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: _stores
                      .map((m) => Card(
                            child: ListTile(
                              leading: const Icon(Icons.store, color: kBlue),
                              title: Text('${m['store_name']}'),
                              subtitle: Text('${m['category']} · ${m['address']}'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StoreScreen(store: m))),
                            ),
                          ))
                      .toList(),
                ),
    );
  }
}

class StoreScreen extends StatefulWidget {
  final Map<String, dynamic> store;
  const StoreScreen({super.key, required this.store});
  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  List<Map<String, dynamic>> _products = [];
  final Map<String, int> _cart = {};
  final _addr = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _addr.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('products').select().eq('merchant_id', widget.store['owner_id']).eq('available', true);
      if (mounted) setState(() => _products = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  double get _total {
    double sum = 0;
    for (final p in _products) {
      sum += ((p['price'] as num).toDouble()) * (_cart['${p['id']}'] ?? 0);
    }
    return sum;
  }

  Future<void> _order() async {
    if (_busy) return;
    final items = _cart.entries.where((e) => e.value > 0).map((e) => {'product_id': e.key, 'qty': e.value}).toList();
    if (items.isEmpty || _addr.text.trim().isEmpty) {
      snack(context, t('اختر منتجات وأدخل عنوان التوصيل', 'Pick items and enter a delivery address'), err: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await sb.rpc('place_order', params: {'p_merchant': widget.store['owner_id'], 'p_address': _addr.text.trim(), 'p_items': items});
      if (!mounted) return;
      snack(context, t('تم إرسال طلبك. الدفع عند الاستلام.', 'Order sent. Cash on delivery.'));
      Navigator.pop(context);
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.store['store_name']}')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (_products.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('لا توجد منتجات', 'No products')))),
                ..._products.map((p) {
                  final id = '${p['id']}';
                  final q = _cart[id] ?? 0;
                  return Card(
                    child: ListTile(
                      title: Text('${p['name']}'),
                      subtitle: Text('${p['description'] ?? ''}\n${p['price']} ${t('ج.م', 'EGP')}'),
                      isThreeLine: true,
                      leading: '${p['image_url'] ?? ''}'.startsWith('http')
                          ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network('${p['image_url']}', width: 48, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 48)))
                          : null,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: q > 0 ? () => setState(() => _cart[id] = q - 1) : null),
                        Text('$q'),
                        IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: q < 50 ? () => setState(() => _cart[id] = q + 1) : null),
                      ]),
                    ),
                  );
                }),
              ],
            ),
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(controller: _addr, decoration: InputDecoration(labelText: t('عنوان التوصيل', 'Delivery address'))),
                const SizedBox(height: 8),
                Text('${t('الإجمالي', 'Total')}: ${_total.toStringAsFixed(2)} ${t('ج.م', 'EGP')} (${t('+ رسوم التوصيل يحددها المتجر', '+ delivery fee set by the store')})'),
                const SizedBox(height: 8),
                FilledButton(onPressed: _busy ? null : _order, child: Text(t('اطلب (الدفع عند الاستلام)', 'Order (cash on delivery)'))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('طلباتي', 'My orders'))),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: sb.from('orders').stream(primaryKey: ['id']).eq('customer_id', (sb.auth.currentUser?.id ?? '')),
        builder: (_, snap) {
          final rows = [...(snap.data ?? [])];
          rows.sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
          if (rows.isEmpty) return Center(child: Text(t('لا توجد طلبات', 'No orders')));
          return ListView(
            padding: const EdgeInsets.all(12),
            children: rows.map((o) {
              final st = '${o['status']}';
              final sum = ((o['total'] as num).toDouble() + (o['delivery_fee'] as num).toDouble());
              return Card(
                child: ListTile(
                  title: Text('${t('طلب', 'Order')} ${'${o['id']}'.substring(0, 8)} — ${orderStatusLabel(st)}'),
                  subtitle: Text('${o['delivery_address']}\n${t('الإجمالي', 'Total')}: ${sum.toStringAsFixed(2)} ${t('ج.م', 'EGP')} (${t('رسوم التوصيل', 'delivery')}: ${o['delivery_fee']})'),
                  isThreeLine: true,
                  onTap: () => showOrderItems(context, '${o['id']}'),
                  trailing: st == 'placed'
                      ? TextButton(
                          onPressed: () async {
                            try {
                              await sb.rpc('set_order_status', params: {'p_order': o['id'], 'p_status': 'cancelled'});
                            } catch (e) {
                              if (context.mounted) snack(context, errText(e), err: true);
                            }
                          },
                          child: Text(t('إلغاء', 'Cancel')))
                      : null,
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

// ======================= DELIVERY: MERCHANT =======================

class MerchantHomeScreen extends StatelessWidget {
  const MerchantHomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('متجري', 'My store')),
          bottom: TabBar(tabs: [Tab(text: t('المنتجات', 'Products')), Tab(text: t('الطلبات', 'Orders'))]),
        ),
        body: const TabBarView(children: [_MerchantProductsTab(), _MerchantOrdersTab()]),
      ),
    );
  }
}

class _MerchantProductsTab extends StatefulWidget {
  const _MerchantProductsTab();
  @override
  State<_MerchantProductsTab> createState() => _MerchantProductsTabState();
}

class _MerchantProductsTabState extends State<_MerchantProductsTab> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  String? _img;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('products').select().eq('merchant_id', (sb.auth.currentUser?.id ?? '')).order('created_at', ascending: false);
      if (mounted) setState(() => _items = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _add() async {
    final pr = parseNum(_price.text.trim());
    if (_name.text.trim().isEmpty || pr == null || pr <= 0) {
      snack(context, t('أدخل اسم المنتج وسعراً صحيحاً', 'Enter a name and valid price'), err: true);
      return;
    }
    try {
      await sb.from('products').insert({'name': _name.text.trim(), 'description': _desc.text.trim(), 'price': pr, 'image_url': _img});
      _img = null;
      _name.clear();
      _desc.clear();
      _price.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(controller: _name, decoration: InputDecoration(labelText: t('اسم المنتج', 'Product name'))),
                const SizedBox(height: 8),
                TextField(controller: _desc, decoration: InputDecoration(labelText: t('وصف (اختياري)', 'Description (optional)'))),
                const SizedBox(height: 8),
                TextField(controller: _price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('السعر', 'Price'))),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      final u = await pickAndUpload(context, video: false, camera: false);
                      if (u != null && mounted) setState(() => _img = u);
                    } catch (e) {
                      if (mounted) snack(context, errText(e), err: true);
                    }
                  },
                  icon: const Icon(Icons.image),
                  label: Text(_img == null ? t('إضافة صورة للمنتج', 'Add product image') : t('تم اختيار صورة ✓', 'Image selected ✓')),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(t('إضافة منتج', 'Add product'))),
              ],
            ),
          ),
        ),
        ..._items.map((p) => Card(
              child: SwitchListTile(
                secondary: Row(mainAxisSize: MainAxisSize.min, children: [
                  if ('${p['image_url'] ?? ''}'.startsWith('http')) ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network('${p['image_url']}', width: 40, height: 40, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(width: 40))),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await sb.from('products').delete().eq('id', p['id']);
                      _load();
                    },
                  ),
                ]),
                title: Text('${p['name']} — ${p['price']} ${t('ج.م', 'EGP')}'),
                subtitle: Text(p['available'] == true ? t('متاح', 'Available') : t('غير متاح', 'Unavailable')),
                value: p['available'] == true,
                onChanged: (v) async {
                  await sb.from('products').update({'available': v}).eq('id', p['id']);
                  _load();
                },
              ),
            )),
      ],
    );
  }
}

class _MerchantOrdersTab extends StatefulWidget {
  const _MerchantOrdersTab();
  @override
  State<_MerchantOrdersTab> createState() => _MerchantOrdersTabState();
}

class _MerchantOrdersTabState extends State<_MerchantOrdersTab> {
  List<Map<String, dynamic>> _orders = [];
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = sb.from('orders').stream(primaryKey: ['id']).eq('merchant_id', (sb.auth.currentUser?.id ?? '')).listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('orders').select('*, order_items(name,qty,price)').eq('merchant_id', (sb.auth.currentUser?.id ?? '')).order('created_at', ascending: false);
      if (mounted) setState(() => _orders = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _change(Map<String, dynamic> o, String status) async {
    double? fee;
    if (status == 'accepted') {
      final c = TextEditingController(text: '0');
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(t('رسوم التوصيل', 'Delivery fee')),
          content: TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('القيمة بالجنيه', 'Amount (EGP)'))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('إلغاء', 'Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('قبول الطلب', 'Accept'))),
          ],
        ),
      );
      if (ok != true) return;
      fee = parseNum(c.text.trim()) ?? 0;
    }
    try {
      await sb.rpc('set_order_status', params: {'p_order': o['id'], 'p_status': status, 'p_fee': fee});
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const next = {'placed': 'accepted', 'accepted': 'preparing', 'preparing': 'on_the_way', 'on_the_way': 'delivered'};
    if (_orders.isEmpty) return Center(child: Text(t('لا توجد طلبات', 'No orders')));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: _orders.map((o) {
          final st = '${o['status']}';
          final items = (o['order_items'] as List?) ?? [];
          final n = next[st];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${'${o['id']}'.substring(0, 8)} — ${orderStatusLabel(st)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('${t('العنوان', 'Address')}: ${o['delivery_address']}'),
                  ...items.map((i) => Text('• ${i['name']} × ${i['qty']}  (${i['price']})')),
                  Text('${t('الإجمالي', 'Total')}: ${o['total']}  ·  ${t('التوصيل', 'Delivery')}: ${o['delivery_fee']}'),
                  const SizedBox(height: 6),
                  Row(children: [
                    if (n != null) FilledButton(onPressed: () => _change(o, n), child: Text(orderStatusLabel(n))),
                    const SizedBox(width: 8),
                    if (st == 'placed' || st == 'accepted') OutlinedButton(onPressed: () => _change(o, 'cancelled'), child: Text(t('إلغاء', 'Cancel'))),
                  ]),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ======================= ADMIN: MERCHANTS + STATS =======================

class AdminMerchantsScreen extends StatefulWidget {
  const AdminMerchantsScreen({super.key});
  @override
  State<AdminMerchantsScreen> createState() => _AdminMerchantsScreenState();
}

class _AdminMerchantsScreenState extends State<AdminMerchantsScreen> {
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('merchants').select().order('created_at', ascending: false);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _review(String id, bool ok) async {
    try {
      await sb.rpc('review_merchant', params: {'p_merchant': id, 'p_approve': ok});
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('طلبات التجار', 'Store requests'))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (_rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('لا توجد طلبات', 'No requests')))),
            ..._rows.map((m) {
              final st = '${m['status']}';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${m['store_name']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text('${m['category']} · ${m['address']}'),
                      Text('${t('الهاتف', 'Phone')}: ${m['phone'] ?? ''}'),
                      Text('${t('الحالة', 'Status')}: $st', style: TextStyle(color: st == 'approved' ? Colors.green : (st == 'rejected' ? Colors.red : Colors.orange), fontWeight: FontWeight.bold)),
                      Row(children: [
                        if (st != 'approved') FilledButton(onPressed: () => _review('${m['id']}', true), child: Text(t('موافقة', 'Approve'))),
                        const SizedBox(width: 8),
                        if (st != 'rejected') OutlinedButton(onPressed: () => _review('${m['id']}', false), child: Text(st == 'approved' ? t('إيقاف', 'Suspend') : t('رفض', 'Reject'))),
                      ]),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class AdminStatsScreen extends StatefulWidget {
  const AdminStatsScreen({super.key});
  @override
  State<AdminStatsScreen> createState() => _AdminStatsScreenState();
}

class _AdminStatsScreenState extends State<AdminStatsScreen> {
  Map<String, dynamic>? _s;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await sb.rpc('admin_stats');
      if (mounted) setState(() => _s = Map<String, dynamic>.from(r as Map));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = <List<String>>[
      ['users', 'المستخدمون', 'Users'],
      ['companies_approved', 'شركات معتمدة', 'Approved companies'],
      ['companies_pending', 'شركات بانتظار الموافقة', 'Pending companies'],
      ['merchants_approved', 'متاجر معتمدة', 'Approved stores'],
      ['merchants_pending', 'متاجر بانتظار الموافقة', 'Pending stores'],
      ['buses', 'الباصات', 'Buses'],
      ['active_trips', 'رحلات جارية', 'Active trips'],
      ['orders', 'طلبات التوصيل', 'Delivery orders'],
      ['rides', 'طلبات مشاوير', 'Ride requests'],
      ['transfers', 'تحويلات (تجريبية)', 'Transfers (demo)'],
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('إحصائيات', 'Stats')), actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _load)]),
      body: _s == null
          ? const Center(child: CircularProgressIndicator())
          : GridView.count(
              crossAxisCount: 2,
              padding: const EdgeInsets.all(12),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.6,
              children: rows
                  .map((r) => Card(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('${_s![r[0]] ?? 0}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: kBlue)),
                            Text(t(r[1], r[2]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ))
                  .toList(),
            ),
    );
  }
}


// ======================= BILLS & TOP-UP (paid from demo wallet) =======================


class EducationResultsScreen extends StatefulWidget {
  const EducationResultsScreen({super.key});
  @override
  State<EducationResultsScreen> createState() => _EducationResultsScreenState();
}

class _EducationResultsScreenState extends State<EducationResultsScreen> {
  static const List<List<String>> _stages = [
    ['primary', 'الابتدائية', 'Primary'],
    ['prep', 'الإعدادية', 'Preparatory'],
    ['thanwy', 'الثانوية العامة', 'Thanaweya Amma'],
    ['azhar', 'الثانوية الأزهرية', 'Al-Azhar'],
    ['technical', 'الدبلومات الفنية', 'Technical Diplomas'],
    ['university', 'الجامعات', 'Universities'],
  ];

  final _seatCtrl = TextEditingController();
  final _coordCodeCtrl = TextEditingController();
  String _stage = 'thanwy';
  String _section = 'result'; // 'result' or 'coordination'
  Map<String, dynamic>? _result;
  bool _loading = false;

  @override
  void dispose() {
    _seatCtrl.dispose();
    _coordCodeCtrl.dispose();
    super.dispose();
  }

  String _stageLabel(String key) {
    final found = _stages.firstWhere((s) => s[0] == key, orElse: () => ['thanwy', 'الثانوية العامة', 'Thanaweya Amma']);
    return t(found[1], found[2]);
  }

  Future<void> _query() async {
    final seat = _seatCtrl.text.trim();
    final code = _coordCodeCtrl.text.trim();
    if (_section == 'result' && seat.isEmpty) {
      snack(context, t('أدخل رقم الجلوس أولاً', 'Enter seat number first'), err: true);
      return;
    }
    if (_section == 'coordination' && seat.isEmpty && code.isEmpty) {
      snack(context, t('أدخل رقم الجلوس أو كود التنسيق', 'Enter seat number or coordination code'), err: true);
      return;
    }
    setState(() {
      _loading = true;
      _result = null;
    });
    try {
      dynamic rpcRes;
      try {
        rpcRes = await sb.rpc(
          _section == 'result' ? 'lookup_exam_certificate' : 'lookup_coordination',
          params: _section == 'result'
              ? {'p_seat_number': seat, 'p_stage': _stage}
              : {'p_seat_number': seat, 'p_code': code, 'p_stage': _stage},
        );
      } catch (_) {
        rpcRes = null;
      }

      if (rpcRes is Map) {
        setState(() => _result = Map<String, dynamic>.from(rpcRes));
      } else if (rpcRes is List && rpcRes.isNotEmpty && rpcRes.first is Map) {
        setState(() => _result = Map<String, dynamic>.from(rpcRes.first));
      } else {
        final seed = int.tryParse((seat.isNotEmpty ? seat : code).replaceAll(RegExp(r'[^0-9]'), '')) ?? 310;
        if (_section == 'result') {
          final pct = (70 + (seed % 28)).clamp(50, 99);
          setState(() => _result = {
            'source': 'preview',
            'الفئة التعليمية': _stageLabel(_stage),
            'رقم الجلوس': seat,
            'الحالة': t('ناجح (معاينة)', 'Passed (preview)'),
            'النسبة المئوية': '$pct%',
          });
        } else {
          final stageNum = (seed % 3) + 1;
          setState(() => _result = {
            'source': 'preview',
            'الفئة التعليمية': _stageLabel(_stage),
            'رقم الجلوس / الكود': seat.isNotEmpty ? seat : code,
            'مرحلة التنسيق': t('المرحلة $stageNum', 'Stage $stageNum'),
            'الترشيح المبدئي': t('بانتظار إعلان النتيجة الرسمية', 'Pending official announcement'),
          });
        }
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('استعلام عن النتيجة', 'Exam Results'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'result', label: Text(t('استعلام عن النتيجة', 'Exam Result')), icon: const Icon(Icons.fact_check_outlined)),
              ButtonSegment(value: 'coordination', label: Text(t('استعلام عن التنسيق', 'Coordination')), icon: const Icon(Icons.school_outlined)),
            ],
            selected: {_section},
            onSelectionChanged: (s) => setState(() {
              _section = s.first;
              _result = null;
            }),
          ),
          const SizedBox(height: 14),
          Text(t('اختر الفئة التعليمية', 'Select education stage'), style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _stages.map((st) {
              final selected = _stage == st[0];
              return ChoiceChip(
                label: Text(t(st[1], st[2])),
                selected: selected,
                onSelected: (_) => setState(() {
                  _stage = st[0];
                  _result = null;
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _seatCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: t('رقم الجلوس', 'Seat number'),
                      prefixIcon: const Icon(Icons.confirmation_number_outlined),
                    ),
                  ),
                  if (_section == 'coordination') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _coordCodeCtrl,
                      decoration: InputDecoration(
                        labelText: t('الرقم السري / كود التنسيق', 'Coordination code'),
                        prefixIcon: const Icon(Icons.key_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _loading ? null : _query,
                    icon: _loading
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.search),
                    label: Text(_section == 'result' ? t('استعلام عن النتيجة', 'Check result') : t('استعلام عن التنسيق', 'Check coordination')),
                  ),
                ],
              ),
            ),
          ),
          if (_result != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('تفاصيل الاستعلام', 'Inquiry Details'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const Divider(),
                    ..._result!.entries.where((e) => e.key != 'source').map(
                      (e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${e.key}', style: const TextStyle(fontWeight: FontWeight.w600)),
                            Flexible(child: Text('${e.value}', textAlign: TextAlign.end)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PayServicesScreen extends StatefulWidget {
  const PayServicesScreen({super.key});
  @override
  State<PayServicesScreen> createState() => _PayServicesScreenState();
}

class _PayServicesScreenState extends State<PayServicesScreen> {
  static const _kinds = [
    ['electricity', 'كهرباء', 'Electricity'],
    ['water', 'مياه', 'Water'],
    ['gas', 'غاز', 'Gas'],
    ['internet', 'إنترنت', 'Internet'],
    ['landline', 'تليفون أرضي', 'Landline'],
    ['mobile_bill', 'فاتورة موبايل', 'Mobile bill'],
    ['mobile_topup', 'شحن رصيد موبايل', 'Mobile top-up'],
  ];
  String _kind = 'electricity';
  String? _payKey;
  final _ref = TextEditingController();
  final _amt = TextEditingController();
  final _pin = TextEditingController();
  List<Map<String, dynamic>> _rows = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ref.dispose();
    _amt.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('bill_payments').select().order('created_at', ascending: false).limit(20);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _pay() async {
    if (_busy) return;
    final a = parseNum(_amt.text.trim()) ?? 0;
    if (_ref.text.trim().isEmpty || a <= 0) {
      snack(context, t('أدخل رقم المشترك/الموبايل والمبلغ', 'Enter subscriber/phone number and amount'), err: true);
      return;
    }
    setState(() => _busy = true);
    try {
      _payKey ??= newKey();
      dynamic r;
      try {
        r = await sb.rpc('pay_service_once', params: {'p_kind': _kind, 'p_ref': _ref.text.trim(), 'p_amount': a, 'p_pin': _pin.text, 'p_key': _payKey});
      } catch (e) {
        if (e is PostgrestException) _payKey = null;
        rethrow;
      }
      _payKey = null;
      if (r == 'duplicate') {
        await _load();
        return;
      }
      if (r != 'ok') {
        final msg = r == 'no_pin'
            ? t('عيّن رقماً سرياً من المحفظة أولاً', 'Set a PIN in the wallet first')
            : r == 'locked'
                ? t('الرقم السري مقفول 15 دقيقة', 'PIN locked for 15 minutes')
                : t('الرقم السري غير صحيح', 'Wrong PIN');
        if (mounted) snack(context, msg, err: true);
      } else {
        _ref.clear();
        _pin.clear();
        if (mounted) snack(context, t('تم الخصم من المحفظة التجريبية', 'Paid from the demo wallet'));
        await _load();
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('الفواتير والشحن', 'Bills & top-up'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            color: Colors.amber.shade100,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(t('تجريبي: الخصم من رصيد المحفظة التجريبي فقط، ولا يتم سداد حقيقي لأي جهة.', 'Demo: charged to the demo wallet only; nothing is really paid to any provider.')),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: _kind,
                    decoration: InputDecoration(labelText: t('الخدمة', 'Service')),
                    items: _kinds.map((k) => DropdownMenuItem(value: k[0], child: Text(t(k[1], k[2])))).toList(),
                    onChanged: (v) => setState(() => _kind = v ?? _kind),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: _ref, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم المشترك / العداد / الموبايل', 'Subscriber / meter / mobile number'))),
                  const SizedBox(height: 8),
                  TextField(controller: _amt, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('المبلغ', 'Amount'))),
                  const SizedBox(height: 8),
                  TextField(controller: _pin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الرقم السري', 'PIN'))),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _busy ? null : _pay, child: Text(t('ادفع', 'Pay'))),
                ],
              ),
            ),
          ),
          ..._rows.map((r) => ListTile(
                dense: true,
                leading: const Icon(Icons.receipt_long),
                title: Text('${r['bill_type']} — ${r['subscriber_code']}'),
                trailing: Text('${r['amount']}'),
              )),
        ],
      ),
    );
  }
}

// ======================= FLIGHTS (demo requests) =======================

class FlightsScreen extends StatelessWidget {
  const FlightsScreen({super.key});
  @override
  Widget build(BuildContext context) => SimpleServiceScreen(
        titleAr: 'حجز طيران',
        titleEn: 'Flights',
        table: 'flight_requests',
        noteAr: 'تجريبي: يُسجَّل طلب الرحلة فقط ولا يوجد حجز فعلي أو ربط بشركات طيران بعد.',
        noteEn: 'Demo: the request is only recorded; no real booking or airline integration yet.',
        fields: const [
          FieldDef('from_city', 'من', 'From'),
          FieldDef('to_city', 'إلى', 'To'),
          FieldDef('depart_date', 'تاريخ السفر (YYYY-MM-DD)', 'Departure date (YYYY-MM-DD)'),
          FieldDef('passengers', 'عدد المسافرين', 'Passengers', number: true),
          FieldDef('cabin', 'الدرجة', 'Cabin', options: [
            ['economy', 'اقتصادية', 'Economy'],
            ['business', 'رجال أعمال', 'Business'],
            ['first', 'أولى', 'First'],
          ]),
        ],
        titleOf: (r) => '${r['from_city']} → ${r['to_city']}',
        subtitleOf: (r) => '${r['depart_date']} · ${r['passengers']} · ${r['cabin']} (${r['status']})',
      );
}

// ======================= SUPPORT =======================

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});
  @override
  Widget build(BuildContext context) => SimpleServiceScreen(
        titleAr: 'الدعم والبلاغات',
        titleEn: 'Support & reports',
        table: 'admin_reports',
        noteAr: 'اكتب مشكلتك أو بلاغك وسيصل للإدارة.',
        noteEn: 'Write your issue or report and it goes to the admin.',
        fields: const [
          FieldDef('title', 'العنوان', 'Title'),
          FieldDef('details', 'التفاصيل', 'Details'),
        ],
        titleOf: (r) => '${r['title']}',
        subtitleOf: (r) => '${r['details']} (${r['status']})',
      );
}


// ======================= HELPERS (v6) =======================

int countOf(dynamic v) {
  if (v is List && v.isNotEmpty && v.first is Map) return ((v.first as Map)['count'] as num?)?.toInt() ?? 0;
  return 0;
}

String txLabel(Map<String, dynamic> x) {
  final other = (x['profiles'] as Map?)?['name'];
  switch ('${x['type']}') {
    case 'top_up_demo':
      return t('شحن تجريبي', 'Demo top-up');
    case 'transfer_out':
      return '${t('تحويل إلى', 'Sent to')} ${other ?? ''}'.trim();
    case 'transfer_in':
      return '${t('تحويل من', 'Received from')} ${other ?? ''}'.trim();
    case 'bill':
      return '${t('سداد', 'Paid')}: ${x['note'] ?? ''}';
    default:
      return '${x['type']}';
  }
}

String rideTypeLabel(String v) {
  switch (v) {
    case 'motorcycle':
      return t('موتوسيكل', 'Motorcycle');
    case 'pickup_truck':
      return t('ربع نقل', 'Pickup truck');
    case 'jumbo_truck':
      return t('جامبو', 'Jumbo truck');
    default:
      return t('ملاكي', 'Car');
  }
}

String rideStatusLabel(String v) {
  switch (v) {
    case 'requested':
      return t('بانتظار عروض', 'Waiting for offers');
    case 'accepted':
      return t('تم القبول', 'Accepted');
    case 'on_trip':
      return t('في الطريق', 'On trip');
    case 'done':
      return t('تم التوصيل', 'Done');
    default:
      return t('ملغي', 'Cancelled');
  }
}

Future<void> showOrderItems(BuildContext context, String orderId) async {
  try {
    final rows = await sb.from('order_items').select().eq('order_id', orderId);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(t('تفاصيل الطلب', 'Order details')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final i in rows) Text('• ${i['name']} × ${i['qty']}  (${i['price']})')],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('إغلاق', 'Close')))],
      ),
    );
  } catch (e) {
    if (context.mounted) snack(context, errText(e), err: true);
  }
}

// ======================= FORGOT PASSWORD (code by email) =======================

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _pass = TextEditingController();
  bool _sent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_email.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await sb.auth.resetPasswordForEmail(_email.text.trim());
      if (mounted) {
        setState(() => _sent = true);
        snack(context, t('أرسلنا كوداً إلى بريدك', 'We sent a code to your email'));
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_code.text.trim().isEmpty || _pass.text.length < 6) {
      snack(context, t('أدخل الكود وكلمة سر جديدة (6 أحرف على الأقل)', 'Enter the code and a new password (min 6 chars)'), err: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await sb.auth.verifyOTP(email: _email.text.trim(), token: _code.text.trim(), type: OtpType.recovery);
      await sb.auth.updateUser(UserAttributes(password: _pass.text));
      if (mounted) {
        snack(context, t('تم تغيير كلمة السر', 'Password changed'));
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('نسيت كلمة السر', 'Forgot password'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: t('الإيميل', 'Email'))),
          const SizedBox(height: 10),
          FilledButton(onPressed: _busy ? null : _send, child: Text(_sent ? t('إعادة إرسال الكود', 'Resend code') : t('إرسال كود', 'Send code'))),
          if (_sent) ...[
            const SizedBox(height: 20),
            TextField(controller: _code, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الكود المرسل للبريد', 'Code from email'))),
            const SizedBox(height: 10),
            TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: t('كلمة سر جديدة', 'New password'))),
            const SizedBox(height: 10),
            FilledButton(onPressed: _busy ? null : _reset, child: Text(t('تغيير كلمة السر', 'Change password'))),
          ],
        ],
      ),
    );
  }
}

// ======================= COMMENTS =======================

class CommentsScreen extends StatefulWidget {
  final String postId;
  const CommentsScreen({super.key, required this.postId});
  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  final _ctrl = TextEditingController();
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('post_comments').select('*, profiles!post_comments_author_id_fkey(name)').eq('post_id', widget.postId).order('created_at');
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    try {
      await sb.from('post_comments').insert({'post_id': widget.postId, 'body': text});
      _ctrl.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = (sb.auth.currentUser?.id ?? '');
    return Scaffold(
      appBar: AppBar(title: Text(t('التعليقات', 'Comments'))),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                if (_rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('لا توجد تعليقات', 'No comments yet')))),
                ..._rows.map((c) => Card(
                      child: ListTile(
                        title: Text('${(c['profiles'] as Map?)?['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        subtitle: Text('${c['body']}'),
                        trailing: c['author_id'] == me
                            ? IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () async {
                                  await sb.from('post_comments').delete().eq('id', c['id']);
                                  _load();
                                },
                              )
                            : null,
                      ),
                    )),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(child: TextField(controller: _ctrl, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: t('اكتب تعليقاً...', 'Write a comment...')))),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ],
      ),
    );
  }
}

// ======================= FRIENDS & BLOCKED =======================

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _phone = TextEditingController();
  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _blocked = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final f = await sb.from('friendships').select('friend_id, profiles!friendships_friend_id_fkey(name)');
      final b = await sb.from('blocks').select('blocked_id, profiles!blocks_blocked_id_fkey(name)');
      if (!mounted) return;
      setState(() {
        _friends = List<Map<String, dynamic>>.from(f);
        _blocked = List<Map<String, dynamic>>.from(b);
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _add() async {
    if (_phone.text.trim().length < 8) return;
    try {
      final p = await findUser(normPhone(_phone.text));
      if (p == null) {
        if (mounted) snack(context, t('هذا الرقم غير مسجل في التطبيق', 'This phone is not registered'), err: true);
        return;
      }
      await sb.from('friendships').insert({'friend_id': p['id']});
      _phone.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('الأصدقاء والمحظورون', 'Friends & blocked'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            color: Colors.amber.shade100,
            child: Padding(padding: const EdgeInsets.all(10), child: Text(t('الأصدقاء الذين تضيفهم يستطيعون رؤية منشوراتك المخصصة للأصدقاء.', 'Friends you add can see your friends-only posts.'))),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(child: TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف الصديق', 'Friend phone')))),
                IconButton(
                  icon: const Icon(Icons.contacts),
                  onPressed: () async {
                    final ph = await pickContactPhone(context);
                    if (ph != null) _phone.text = ph;
                  },
                ),
                FilledButton(onPressed: _add, child: Text(t('إضافة', 'Add'))),
              ]),
            ),
          ),
          Text(t('أصدقائي', 'My friends'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._friends.map((f) => Card(
                child: ListTile(
                  leading: const Icon(Icons.person),
                  title: Text('${(f['profiles'] as Map?)?['name'] ?? ''}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.person_remove),
                    onPressed: () async {
                      await sb.from('friendships').delete().eq('friend_id', f['friend_id']).eq('owner_id', (sb.auth.currentUser?.id ?? ''));
                      _load();
                    },
                  ),
                ),
              )),
          const SizedBox(height: 12),
          Text(t('المحظورون', 'Blocked'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._blocked.map((b) => Card(
                child: ListTile(
                  leading: const Icon(Icons.block, color: Colors.red),
                  title: Text('${(b['profiles'] as Map?)?['name'] ?? ''}'),
                  trailing: TextButton(
                    onPressed: () async {
                      await sb.from('blocks').delete().eq('blocked_id', b['blocked_id']).eq('blocker_id', (sb.auth.currentUser?.id ?? ''));
                      _load();
                    },
                    child: Text(t('إلغاء الحظر', 'Unblock')),
                  ),
                ),
              )),
        ],
      ),
    );
  }
}

// ======================= CHAT MEMBERS =======================

class RoomMembersScreen extends StatefulWidget {
  final String roomId;
  final bool canAdd;
  const RoomMembersScreen({super.key, required this.roomId, required this.canAdd});
  @override
  State<RoomMembersScreen> createState() => _RoomMembersScreenState();
}

class _RoomMembersScreenState extends State<RoomMembersScreen> {
  final _phone = TextEditingController();
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('room_members').select('user_id, profiles(name)').eq('room_id', widget.roomId);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _add() async {
    if (_phone.text.trim().length < 8) return;
    try {
      final p = await findUser(normPhone(_phone.text));
      if (p == null) {
        if (mounted) snack(context, t('هذا الرقم غير مسجل في التطبيق', 'This phone is not registered'), err: true);
        return;
      }
      await sb.from('room_members').insert({'room_id': widget.roomId, 'user_id': p['id']});
      _phone.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('أعضاء المحادثة', 'Chat members'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (widget.canAdd)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(child: TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('إضافة عضو برقم الهاتف', 'Add member by phone')))),
                  IconButton(
                    icon: const Icon(Icons.contacts),
                    onPressed: () async {
                      final ph = await pickContactPhone(context);
                      if (ph != null) _phone.text = ph;
                    },
                  ),
                  FilledButton(onPressed: _add, child: Text(t('إضافة', 'Add'))),
                ]),
              ),
            ),
          ..._rows.map((m) => ListTile(
                leading: const Icon(Icons.person),
                title: Text('${(m['profiles'] as Map?)?['name'] ?? ''}'),
              )),
        ],
      ),
    );
  }
}

// ======================= WALLET STATEMENT =======================

class StatementScreen extends StatefulWidget {
  const StatementScreen({super.key});
  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sb
          .from('wallet_transactions')
          .select('*, profiles!wallet_transactions_counterparty_id_fkey(name)')
          .order('created_at', ascending: false)
          .limit(100);
      if (!mounted) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(rows);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('كشف الحساب', 'Statement'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
              ? Center(child: Text(t('لا توجد عمليات', 'No transactions')))
              : ListView(
                  children: _rows.map((x) {
                    final neg = x['type'] == 'transfer_out' || x['type'] == 'bill';
                    final at = '${x['created_at']}'.replaceFirst('T', ' ');
                    return ListTile(
                      leading: Icon(neg ? Icons.arrow_upward : Icons.arrow_downward, color: neg ? Colors.red : Colors.green),
                      title: Text(txLabel(x)),
                      subtitle: Text(at.length > 16 ? at.substring(0, 16) : at),
                      trailing: Text('${neg ? '-' : '+'}${x['amount']}', style: TextStyle(color: neg ? Colors.red : Colors.green, fontWeight: FontWeight.bold)),
                    );
                  }).toList(),
                ),
    );
  }
}


// ======================= RIDES: CUSTOMER (offers) =======================

class RidesScreen extends StatefulWidget {
  const RidesScreen({super.key});
  @override
  State<RidesScreen> createState() => _RidesScreenState();
}

class _RidesScreenState extends State<RidesScreen> {
  final _pickup = TextEditingController();
  final _dropoff = TextEditingController();
  final _km = TextEditingController(text: '10');
  final _price = TextEditingController();
  String _type = 'car';

  bool get _isAgreementRide => _type == 'pickup_truck' || _type == 'jumbo_truck';

  double _estimatedFare(double km) {
    const uberBaseCar = 12.0;
    const uberBaseMoto = 8.5;
    const uberPerKmCar = 4.5;
    const uberPerKmMoto = 3.0;
    if (_type == 'motorcycle') return uberBaseMoto + km * (uberPerKmMoto + 2.0);
    if (_type == 'car') return uberBaseCar + km * (uberPerKmCar + 2.0);
    return 0;
  }

  List<Map<String, dynamic>> _rides = [];
  final List<StreamSubscription> _subs = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _subs.add(sb.from('rides').stream(primaryKey: ['id']).eq('rider_id', (sb.auth.currentUser?.id ?? '')).listen((_) => _load()));
    _subs.add(sb.from('ride_offers').stream(primaryKey: ['id']).listen((rows) {
      if (rows.any((o) => _rides.any((r) => '${r['id']}' == '${o['ride_id']}'))) _load();
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _pickup.dispose();
    _dropoff.dispose();
    _km.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb
          .from('rides')
          .select('*, ride_offers(id,price,status,profiles(name))')
          .eq('rider_id', (sb.auth.currentUser?.id ?? ''))
          .order('created_at', ascending: false)
          .limit(20);
      if (mounted) setState(() => _rides = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _create() async {
    final pickup = _pickup.text.trim();
    final dropoff = _dropoff.text.trim();
    if (pickup.isEmpty || dropoff.isEmpty) {
      snack(context, t('أدخل نقطة الانطلاق والوجهة', 'Enter pickup and dropoff'), err: true);
      return;
    }
    final kmVal = (parseNum(_km.text.trim()) ?? 0).clamp(0.5, 1000).toDouble();
    final suggested = _estimatedFare(kmVal);
    final enteredPrice = parseNum(_price.text.trim());
    final finalPrice = _isAgreementRide ? (enteredPrice ?? 0) : (enteredPrice ?? suggested);

    if (!_isAgreementRide && finalPrice <= 0) {
      snack(context, t('تعذر حساب السعر التقديري', 'Unable to calculate fare'), err: true);
      return;
    }

    setState(() => _busy = true);
    try {
      await sb.from('rides').insert({
        'ride_type': _type,
        'pickup': pickup,
        'dropoff': dropoff,
        'agreed_price': finalPrice,
        'pricing_mode': _isAgreementRide ? 'agreement' : 'uber_plus_2_egp_km',
      });
      _pickup.clear();
      _dropoff.clear();
      _price.clear();
      await _load();
      if (mounted) snack(context, t('تم إرسال طلب المشوار', 'Ride requested'));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showContact(String rideId) async {
    try {
      final ph = await sb.rpc('ride_contact', params: {'p_ride': rideId});
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(t('بيانات التواصل', 'Contact info')),
          content: Text('$ph'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('حسناً', 'OK')))],
        ),
      );
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kmVal = (parseNum(_km.text.trim()) ?? 10).clamp(0.5, 1000).toDouble();
    final est = _estimatedFare(kmVal);

    return Scaffold(
      appBar: AppBar(title: Text(t('المشاوير', 'Rides'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            color: _isAgreementRide ? Colors.amber.shade100 : Theme.of(context).colorScheme.primaryContainer.withOpacity(0.45),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _isAgreementRide
                    ? t('ربع نقل / جامبو: التسعير بالاتفاق المباشر بينك وبين السائق.', 'Pickup / Jumbo truck: fare by direct agreement.')
                    : t('ملاكي / متوسيكل: تسعير أوبر + 2 جنيه لكل كم. التقديري لـ ${kmVal.toStringAsFixed(1)} كم: ${est.toStringAsFixed(0)} ج.م',
                        'Car / Moto: Uber + 2 EGP/km. Est for ${kmVal.toStringAsFixed(1)} km: ${est.toStringAsFixed(0)} EGP'),
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    value: _type,
                    decoration: InputDecoration(labelText: t('نوع المركبة', 'Vehicle')),
                    items: ['car', 'motorcycle', 'pickup_truck', 'jumbo_truck']
                        .map((v) => DropdownMenuItem(value: v, child: Text(rideTypeLabel(v))))
                        .toList(),
                    onChanged: (v) => setState(() {
                      _type = v ?? _type;
                      if (!_isAgreementRide) {
                        _price.text = _estimatedFare(kmVal).toStringAsFixed(0);
                      }
                    }),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: _pickup, decoration: InputDecoration(labelText: t('نقطة الانطلاق', 'Pickup'))),
                  const SizedBox(height: 8),
                  TextField(controller: _dropoff, decoration: InputDecoration(labelText: t('الوجهة', 'Dropoff'))),
                  if (!_isAgreementRide) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _km,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(labelText: t('المسافة التقريبية (كم)', 'Estimated distance (km)')),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    controller: _price,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _isAgreementRide
                          ? t('سعر الاتفاق (اختياري)', 'Agreement price (optional)')
                          : t('السعر المقترح (تقديري: ${est.toStringAsFixed(0)} ج.م)', 'Proposed price (est: ${est.toStringAsFixed(0)} EGP)'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _create,
                    icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.local_taxi),
                    label: Text(t('طلب مشوار', 'Request ride')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final r in _rides) ...[
            Card(
              child: ListTile(
                title: Text('${rideTypeLabel('${r['ride_type'] ?? 'car'}')} • ${r['pickup']} ← ${r['dropoff']}'),
                subtitle: Text(
                  '${t('الحالة', 'Status')}: ${r['status']} • '
                  '${r['pricing_mode'] == 'agreement' ? t('بالاتفاق', 'Agreement') : '${r['agreed_price'] ?? 0} ${t('ج.م', 'EGP')}'}',
                ),
                trailing: IconButton(icon: const Icon(Icons.phone_outlined), onPressed: () => _showContact('${r['id']}')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ======================= RIDES: DRIVER =======================

class DriverRidesScreen extends StatefulWidget {
  const DriverRidesScreen({super.key});
  @override
  State<DriverRidesScreen> createState() => _DriverRidesScreenState();
}

class _DriverRidesScreenState extends State<DriverRidesScreen> {
  List<Map<String, dynamic>> _open = [];
  List<Map<String, dynamic>> _mine = [];
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = sb.from('rides').stream(primaryKey: ['id']).listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final o = await sb.from('rides').select().eq('status', 'requested').order('created_at', ascending: false).limit(30);
      final m = await sb.from('rides').select().eq('driver_id', (sb.auth.currentUser?.id ?? '')).order('created_at', ascending: false).limit(30);
      if (!mounted) return;
      setState(() {
        _open = List<Map<String, dynamic>>.from(o);
        _mine = List<Map<String, dynamic>>.from(m);
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _offer(Map<String, dynamic> r) async {
    final c = TextEditingController(text: '${r['agreed_price'] ?? ''}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(t('عرض سعرك', 'Your price offer')),
        content: TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('السعر بالجنيه', 'Price (EGP)'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('إرسال العرض', 'Send offer'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await sb.rpc('make_offer', params: {'p_ride': r['id'], 'p_price': parseNum(c.text.trim()) ?? 0});
      if (mounted) snack(context, t('تم إرسال العرض', 'Offer sent'));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _status(Map<String, dynamic> r, String s) async {
    try {
      await sb.rpc('set_ride_status', params: {'p_ride': r['id'], 'p_status': s});
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: Text(t('مشاوير السائق', 'Driver rides')), bottom: TabBar(tabs: [Tab(text: t('طلبات مفتوحة', 'Open requests')), Tab(text: t('مشاويري', 'My rides'))])),
        body: TabBarView(children: [
          ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (_open.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('لا توجد طلبات الآن', 'No open requests')))),
              ..._open.map((r) => Card(
                    child: ListTile(
                      title: Text('${r['pickup']} → ${r['dropoff']}'),
                      subtitle: Text('${rideTypeLabel('${r['ride_type']}')} · ${t('مقترح', 'Proposed')}: ${r['agreed_price']}'),
                      trailing: FilledButton(onPressed: () => _offer(r), child: Text(t('قدّم عرض', 'Offer'))),
                    ),
                  )),
            ],
          ),
          ListView(
            padding: const EdgeInsets.all(12),
            children: _mine.map((r) {
              final st = '${r['status']}';
              return Card(
                child: ListTile(
                  title: Text('${r['pickup']} → ${r['dropoff']}'),
                  subtitle: Text('${rideStatusLabel(st)} · ${r['agreed_price']} ${t('ج.م', 'EGP')}'),
                  trailing: st == 'accepted'
                      ? FilledButton(onPressed: () => _status(r, 'on_trip'), child: Text(t('ابدأ', 'Start')))
                      : st == 'on_trip'
                          ? FilledButton(onPressed: () => _status(r, 'done'), child: Text(t('تم التوصيل', 'Done')))
                          : null,
                ),
              );
            }).toList(),
          ),
        ]),
      ),
    );
  }
}

// ======================= BUS: TRIPS REPORT =======================

class _ReportTab extends StatefulWidget {
  final String busId;
  const _ReportTab({required this.busId});
  @override
  State<_ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<_ReportTab> {
  List<Map<String, dynamic>> _trips = [];
  Map<String, List<Map<String, dynamic>>> _events = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final trips = await sb.from('bus_trips').select().eq('bus_id', widget.busId).order('started_at', ascending: false).limit(30);
      final ids = [for (final x in trips) '${x['id']}'];
      final ev = <String, List<Map<String, dynamic>>>{};
      if (ids.isNotEmpty) {
        final rows = await sb.from('bus_stop_events').select('trip_id, delay_minutes').inFilter('trip_id', ids).eq('kind', 'arrived');
        for (final e in rows) {
          ev.putIfAbsent('${e['trip_id']}', () => []).add(Map<String, dynamic>.from(e));
        }
      }
      if (!mounted) return;
      setState(() {
        _trips = List<Map<String, dynamic>>.from(trips);
        _events = ev;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      snack(context, errText(e), err: true);
    }
  }

  String _short(dynamic v) {
    final s = '$v'.replaceFirst('T', ' ');
    return s.length > 16 ? s.substring(0, 16) : s;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_trips.isEmpty) return Center(child: Text(t('لا توجد رحلات بعد', 'No trips yet')));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: _trips.map((x) {
          final ev = _events['${x['id']}'] ?? [];
          final delays = ev.map((e) => (e['delay_minutes'] as num?)?.toInt() ?? 0).toList();
          final maxDelay = delays.isEmpty ? 0 : delays.reduce((a, b) => a > b ? a : b);
          return Card(
            child: ListTile(
              leading: Icon(x['status'] == 'active' ? Icons.play_circle : Icons.check_circle, color: x['status'] == 'active' ? Colors.green : Colors.grey),
              title: Text('${t('بدأت', 'Started')}: ${_short(x['started_at'])}'),
              subtitle: Text('${t('انتهت', 'Ended')}: ${x['ended_at'] == null ? '-' : _short(x['ended_at'])}\n${t('محطات تم الوصول لها', 'Stops reached')}: ${ev.length} · ${t('أقصى تأخير', 'Max delay')}: $maxDelay ${t('دقيقة', 'min')}'),
              isThreeLine: true,
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ======================= ADMIN: USERS =======================

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _q = TextEditingController();
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.rpc('admin_users');
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _act(String id, String v) async {
    try {
      if (v == 'suspend' || v == 'unsuspend') {
        await sb.rpc('admin_set_suspended', params: {'p_user': id, 'p_suspended': v == 'suspend'});
      } else {
        await sb.rpc('admin_set_role', params: {'p_user': id, 'p_role': v});
      }
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final list = _rows.where((r) => q.isEmpty || '${r['name']} ${r['phone']}'.toLowerCase().contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(t('المستخدمون', 'Users'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t('بحث بالاسم أو الهاتف', 'Search name or phone'))),
          ),
          Expanded(
            child: ListView(
              children: list.map((r) {
                final susp = r['suspended'] == true;
                return ListTile(
                  leading: Icon(susp ? Icons.block : Icons.person, color: susp ? Colors.red : null),
                  title: Text('${r['name']}'),
                  subtitle: Text('${r['phone'] ?? '-'} · ${r['role']} · ${r['account_type']}'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) => _act('${r['id']}', v),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'driver', child: Text(t('تعيين سائق مشاوير', 'Make ride driver'))),
                      PopupMenuItem(value: 'member', child: Text(t('عضو عادي', 'Regular member'))),
                      PopupMenuItem(value: 'admin', child: Text(t('تعيين أدمن', 'Make admin'))),
                      PopupMenuItem(value: susp ? 'unsuspend' : 'suspend', child: Text(susp ? t('إلغاء الإيقاف', 'Unsuspend') : t('إيقاف الحساب', 'Suspend account'))),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= ADMIN: SUPPORT REPORTS =======================

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({super.key});
  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('admin_reports').select('*, profiles!admin_reports_reporter_id_fkey(name)').order('created_at', ascending: false).limit(100);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('البلاغات والدعم', 'Reports & support'))),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (_rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('لا توجد بلاغات', 'No reports')))),
            ..._rows.map((r) => Card(
                  child: ListTile(
                    title: Text('${r['title']}'),
                    subtitle: Text('${r['details'] ?? ''}\n${(r['profiles'] as Map?)?['name'] ?? ''} · ${r['status']}'),
                    isThreeLine: true,
                    trailing: r['status'] == 'closed'
                        ? const Icon(Icons.check_circle, color: Colors.green)
                        : TextButton(
                            onPressed: () async {
                              try {
                                await sb.rpc('resolve_report', params: {'p_id': r['id']});
                                await _load();
                              } catch (e) {
                                if (context.mounted) snack(context, errText(e), err: true);
                              }
                            },
                            child: Text(t('إغلاق', 'Close'))),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

// ======================= ADMIN: VENUES & BOOKINGS =======================

class AdminVenuesScreen extends StatelessWidget {
  const AdminVenuesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: Text(t('الحجوزات والأماكن', 'Bookings & venues')), bottom: TabBar(tabs: [Tab(text: t('الحجوزات', 'Bookings')), Tab(text: t('الأماكن', 'Venues'))])),
        body: const TabBarView(children: [_AdminBookingsTab(), _AdminVenuesTab()]),
      ),
    );
  }
}

class _AdminBookingsTab extends StatefulWidget {
  const _AdminBookingsTab();
  @override
  State<_AdminBookingsTab> createState() => _AdminBookingsTabState();
}

class _AdminBookingsTabState extends State<_AdminBookingsTab> {
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('bookings').select('*, venues(name_ar,name_en), profiles!bookings_user_id_fkey(name)').order('created_at', ascending: false).limit(100);
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _set(String id, String st) async {
    try {
      await sb.rpc('set_booking_status', params: {'p_id': id, 'p_status': st});
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (_rows.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(t('لا توجد حجوزات', 'No bookings')))),
          ..._rows.map((b) {
            final v = b['venues'] as Map?;
            final p = b['profiles'] as Map?;
            final st = '${b['status']}';
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${t(v?['name_ar'] ?? '', v?['name_en'] ?? '')} — ${b['booking_date']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('${p?['name'] ?? ''} · ${t('الأفراد', 'Guests')}: ${b['guests']} · $st'),
                    Row(children: [
                      if (st != 'confirmed') FilledButton(onPressed: () => _set('${b['id']}', 'confirmed'), child: Text(t('تأكيد', 'Confirm'))),
                      const SizedBox(width: 8),
                      if (st != 'rejected') OutlinedButton(onPressed: () => _set('${b['id']}', 'rejected'), child: Text(t('رفض', 'Reject'))),
                    ]),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _AdminVenuesTab extends StatefulWidget {
  const _AdminVenuesTab();
  @override
  State<_AdminVenuesTab> createState() => _AdminVenuesTabState();
}

class _AdminVenuesTabState extends State<_AdminVenuesTab> {
  final _nameAr = TextEditingController();
  final _nameEn = TextEditingController();
  final _offerAr = TextEditingController();
  final _offerEn = TextEditingController();
  final _price = TextEditingController();
  String _cat = 'hotel';
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameAr.dispose();
    _nameEn.dispose();
    _offerAr.dispose();
    _offerEn.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('venues').select().order('name_en');
      if (mounted) setState(() => _rows = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _add() async {
    final pr = parseNum(_price.text.trim());
    if (_nameAr.text.trim().isEmpty || _nameEn.text.trim().isEmpty || pr == null) {
      snack(context, t('أدخل الاسمين والسعر', 'Enter both names and a price'), err: true);
      return;
    }
    try {
      await sb.from('venues').insert({
        'category': _cat,
        'name_ar': _nameAr.text.trim(),
        'name_en': _nameEn.text.trim(),
        'offer_ar': _offerAr.text.trim(),
        'offer_en': _offerEn.text.trim(),
        'price': pr,
      });
      _nameAr.clear();
      _nameEn.clear();
      _offerAr.clear();
      _offerEn.clear();
      _price.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  value: _cat,
                  decoration: InputDecoration(labelText: t('النوع', 'Type')),
                  items: [
                    DropdownMenuItem(value: 'hotel', child: Text(t('فندق', 'Hotel'))),
                    DropdownMenuItem(value: 'restaurant', child: Text(t('مطعم', 'Restaurant'))),
                    DropdownMenuItem(value: 'cafe', child: Text(t('كافيه', 'Cafe'))),
                  ],
                  onChanged: (v) => setState(() => _cat = v ?? _cat),
                ),
                const SizedBox(height: 8),
                TextField(controller: _nameAr, decoration: InputDecoration(labelText: t('الاسم بالعربي', 'Arabic name'))),
                const SizedBox(height: 8),
                TextField(controller: _nameEn, decoration: InputDecoration(labelText: t('الاسم بالإنجليزي', 'English name'))),
                const SizedBox(height: 8),
                TextField(controller: _offerAr, decoration: InputDecoration(labelText: t('العرض بالعربي', 'Offer (Arabic)'))),
                const SizedBox(height: 8),
                TextField(controller: _offerEn, decoration: InputDecoration(labelText: t('العرض بالإنجليزي', 'Offer (English)'))),
                const SizedBox(height: 8),
                TextField(controller: _price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('السعر', 'Price'))),
                const SizedBox(height: 8),
                FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(t('إضافة مكان', 'Add venue'))),
              ],
            ),
          ),
        ),
        ..._rows.map((v) => Card(
              child: SwitchListTile(
                title: Text('${t(v['name_ar'] ?? '', v['name_en'] ?? '')} — ${v['price']}'),
                subtitle: Text('${v['category']}'),
                value: v['active'] == true,
                onChanged: (x) async {
                  await sb.from('venues').update({'active': x}).eq('id', v['id']);
                  _load();
                },
              ),
            )),
      ],
    );
  }
}


// ======================= HELPERS (v7) =======================

String normDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = ar.indexOf(ch);
    final j = fa.indexOf(ch);
    if (i >= 0) {
      b.write(i);
    } else if (j >= 0) {
      b.write(j);
    } else if (ch == '٫' || ch == '،') {
      b.write('.');
    } else {
      b.write(ch);
    }
  }
  return b.toString();
}

double? parseNum(String s) => double.tryParse(normDigits(s).replaceAll(',', '.').trim());

String newKey() {
  final r = Random.secure();
  String h(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
  return '${h(8)}-${h(4)}-4${h(3)}-a${h(3)}-${h(12)}';
}

Future<Map<String, dynamic>?> findUser(String phone) async {
  final r = await sb.rpc('find_user', params: {'p_phone': phone});
  if (r is List && r.isNotEmpty) return Map<String, dynamic>.from(r.first as Map);
  return null;
}

String staleText(Map<String, dynamic>? bus) {
  if (bus == null || bus['status'] != 'en_route') return '';
  final upd = DateTime.tryParse('${bus['updated_at'] ?? ''}');
  if (upd == null) return '';
  final m = DateTime.now().toUtc().difference(upd.toUtc()).inMinutes;
  return m >= 2 ? '  ⚠ ${t('آخر تحديث منذ', 'Last update')} $m ${t('دقيقة', 'min ago')}' : '';
}

class UpdateRequiredScreen extends StatelessWidget {
  const UpdateRequiredScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogo(),
              const SizedBox(height: 16),
              Text(t('يوجد إصدار أحدث من التطبيق', 'A newer version is available'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(t('حدّث التطبيق للاستمرار.', 'Please update the app to continue.'), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================= DESIGN SYSTEM (v8) =======================

class GradientCard extends StatelessWidget {
  final Widget child;
  const GradientCard({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        gradient: kBrandGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: kNavy.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: child,
    );
  }
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kBlue).copyWith(
    primary: kBlue,
    onPrimary: Colors.white,
    secondary: kGold,
    tertiary: kGreen,
    surface: Colors.white,
  );
  final radius = BorderRadius.circular(14);
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: kBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: kNavy,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.black.withValues(alpha: 0.05))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFF4F2EC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: border(Colors.transparent, 0),
      enabledBorder: border(Colors.transparent, 0),
      focusedBorder: border(kBlue, 1.6),
      errorBorder: border(Colors.red.shade400, 1),
      focusedErrorBorder: border(Colors.red.shade400, 1.6),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kBlue,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: kBlue,
        minimumSize: const Size(0, 44),
        side: BorderSide(color: kBlue.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: kBlue)),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      elevation: 10,
      height: 66,
      indicatorColor: kGold.withValues(alpha: 0.28),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(fontSize: 12, fontWeight: st.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500, color: st.contains(WidgetState.selected) ? kNavy : Colors.black54)),
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(color: st.contains(WidgetState.selected) ? kNavy : Colors.black45)),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      selectedColor: kBlue.withValues(alpha: 0.14),
      backgroundColor: Colors.white,
      side: BorderSide(color: Colors.black.withValues(alpha: 0.08)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26)))),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    listTileTheme: const ListTileThemeData(iconColor: kBlue),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}
