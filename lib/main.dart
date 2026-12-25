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
const Color kBlue = Color(0xFF1877F2);
const Color kGreen = Color(0xFF006A4E);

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
Future<String?> pickAndUpload(BuildContext c, {required bool video, required bool camera}) async {
  if (camera && !await ensurePermission(c, Permission.camera)) return null;
  final picker = ImagePicker();
  final src = camera ? ImageSource.camera : ImageSource.gallery;
  final XFile? f = video
      ? await picker.pickVideo(source: src, maxDuration: const Duration(minutes: 2))
      : await picker.pickImage(source: src, imageQuality: 75, maxWidth: 1600, maxHeight: 1600);
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : (video ? 'mp4' : 'jpg');
  final path = '${sb.auth.currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}.$ext';
  await sb.storage.from(kMediaBucket).uploadBinary(path, bytes);
  return sb.storage.from(kMediaBucket).getPublicUrl(path);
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
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: kBlue),
          scaffoldBackgroundColor: const Color(0xFFF0F2F5),
          useMaterial3: true,
        ),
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
                    TextField(controller: _name, decoration: InputDecoration(labelText: t('الاسم الكامل', 'Full name'), border: const OutlineInputBorder())),
                    const SizedBox(height: 10),
                    TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: _company ? t('رقم هاتف المفوض', 'Representative phone') : t('رقم الهاتف', 'Phone number'), border: const OutlineInputBorder())),
                    const SizedBox(height: 10),
                    if (_company) ...[
                      TextField(controller: _cName, decoration: InputDecoration(labelText: t('اسم الشركة', 'Company name'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _cAddr, decoration: InputDecoration(labelText: t('عنوان الشركة', 'Company address'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _cTax, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم التسجيل الضريبي', 'Tax registration number'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _cRep, decoration: InputDecoration(labelText: t('اسم المفوض من الشركة', 'Authorized representative'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                    ],
                    if (_store) ...[
                      TextField(controller: _sName, decoration: InputDecoration(labelText: t('اسم المتجر', 'Store name'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _sCat, decoration: InputDecoration(labelText: t('النشاط (مطعم، سوبرماركت، صيدلية...)', 'Category (restaurant, grocery...)'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _sAddr, decoration: InputDecoration(labelText: t('عنوان المتجر', 'Store address'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                    ],
                  ],
                  TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: t('الإيميل', 'Email'), border: const OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: t('كلمة السر', 'Password'), border: const OutlineInputBorder())),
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
          backgroundColor: kBlue,
          foregroundColor: Colors.white,
          title: const Text('EG MASR', style: TextStyle(fontWeight: FontWeight.bold)),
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

  Future<void> _toggleSave(String id) async {
    final next = Set<String>.from(_saved);
    final added = !next.contains(id);
    if (added) {
      next.add(id);
    } else {
      next.remove(id);
    }
    setState(() => _saved = next);
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = sb.auth.currentUser?.id ?? 'guest';
      await prefs.setStringList('saved_posts_$uid', next.toList());
      if (mounted) {
        snack(context, added ? t('تم حفظ المنشور', 'Post saved') : t('تمت إزالة الحفظ', 'Removed from saved'));
      }
    } catch (_) {}
  }

  Future<void> _attach({required bool video, required bool camera}) async {
    if (sb.auth.currentUser == null) return;
    setState(() => _uploading = true);
    try {
      final url = await pickAndUpload(context, video: video, camera: camera);
      if (url != null && mounted) {
        setState(() {
          _mediaUrl = url;
          _postType = video ? 'video' : 'image';
        });
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _addLocation() async {
    final xy = await currentCoords(context);
    if (xy != null) _ctrl.text = '${_ctrl.text} 📍 $xy'.trim();
  }

  Future<void> _load({bool loadMore = false}) async {
    final uid = sb.auth.currentUser?.id;
    if (uid == null) return;
    if (loadMore) {
      if (_loadingMore || !_hasMore || _posts.isEmpty) return;
      setState(() => _loadingMore = true);
    }
    try {
      final query = sb
          .from('posts')
          .select('*, profiles!posts_author_id_fkey(name), post_likes(count), post_comments(count)');
      final rows = loadMore
          ? await query
              .lt('created_at', '${_posts.last['created_at']}')
              .order('created_at', ascending: false)
              .limit(_pageSize)
          : await query.order('created_at', ascending: false).limit(_pageSize);

      final batch = List<Map<String, dynamic>>.from(rows);
      final ids = batch.map((e) => '${e['id']}').where((e) => e.isNotEmpty).toList();
      Set<String> likedIds = loadMore ? Set<String>.from(_liked) : <String>{};
      if (ids.isNotEmpty) {
        final likes = await sb.from('post_likes').select('post_id').eq('user_id', uid).inFilter('post_id', ids);
        for (final l in likes) {
          likedIds.add('${l['post_id']}');
        }
      }
      if (!mounted) return;
      setState(() {
        if (loadMore) {
          final seen = _posts.map((e) => '${e['id']}').toSet();
          for (final item in batch) {
            if (!seen.contains('${item['id']}')) _posts.add(item);
          }
        } else {
          _posts = batch;
        }
        _liked = likedIds;
        _hasMore = batch.length >= _pageSize;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
      });
      snack(context, errText(e), err: true);
    }
  }

  Future<void> _post() async {
    if (_posting) return;
    final text = _ctrl.text.trim();
    if (text.isEmpty && _mediaUrl == null) return;
    setState(() => _posting = true);
    try {
      await sb.from('posts').insert({
        'content': text,
        'visibility': _visibility,
        'media_url': _mediaUrl,
        'post_type': _postType,
      });
      _ctrl.clear();
      setState(() {
        _mediaUrl = null;
        _postType = 'text';
      });
      await _load(loadMore: false);
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  int _likesCount(Map<String, dynamic> p) {
    final raw = p['post_likes'];
    if (raw is List && raw.isNotEmpty && raw.first is Map) {
      return ((raw.first as Map)['count'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  Future<void> _toggleLike(String id, {bool forceLike = false}) async {
    final uid = sb.auth.currentUser?.id;
    if (uid == null) return;
    final wasLiked = _liked.contains(id);
    if (forceLike && wasLiked) return;

    final prevLiked = Set<String>.from(_liked);
    final prevPosts = _posts.map((e) => Map<String, dynamic>.from(e)).toList();
    final delta = wasLiked ? -1 : 1;

    setState(() {
      if (wasLiked) {
        _liked.remove(id);
      } else {
        _liked.add(id);
      }
      for (final p in _posts) {
        if ('${p['id']}' == id) {
          final nextCount = (_likesCount(p) + delta).clamp(0, 1 << 30);
          p['post_likes'] = [
            {'count': nextCount}
          ];
        }
      }
    });

    try {
      if (wasLiked) {
        await sb.from('post_likes').delete().eq('post_id', id).eq('user_id', uid);
      } else {
        await sb.from('post_likes').insert({'post_id': id});
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _liked = prevLiked;
          _posts = prevPosts;
        });
        snack(context, errText(e), err: true);
      }
    }
  }

  Future<void> _forwardToRoom(Map<String, dynamic> post) async {
    final now = DateTime.now();
    if (_lastForwardAt != null && now.difference(_lastForwardAt!).inSeconds < 2) return;
    try {
      final rooms = List<Map<String, dynamic>>.from(
        await sb.from('chat_rooms').select('id, title').order('created_at', ascending: false).limit(30),
      );
      if (!mounted) return;
      if (rooms.isEmpty) {
        snack(context, t('لا توجد محادثات للتوجيه إليها', 'No chat rooms available'), err: true);
        return;
      }
      final selectedRoom = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(t('توجيه المنشور إلى محادثة', 'Forward post to chat'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              ...rooms.map((r) => ListTile(
                    leading: const CircleAvatar(backgroundColor: kGreen, child: Icon(Icons.chat, color: Colors.white, size: 18)),
                    title: Text('${r['title'] ?? ''}'),
                    onTap: () => Navigator.pop(context, r),
                  )),
            ],
          ),
        ),
      );
      if (selectedRoom == null) return;
      _lastForwardAt = DateTime.now();
      final author = (post['profiles'] as Map?)?['name'] ?? t('مستخدم', 'User');
      final clientMsgId = 'fwd_${DateTime.now().microsecondsSinceEpoch}_${post['id']}';
      final body = [
        '🔁 ${t('منشور من', 'Post by')} $author',
        if ('${post['content'] ?? ''}'.trim().isNotEmpty) '${post['content']}'.trim(),
        if ('${post['media_url'] ?? ''}'.startsWith('http')) '${post['media_url']}',
      ].join('\n');
      await sb.from('chat_messages').insert({
        'room_id': selectedRoom['id'],
        'body': body,
        'client_msg_id': clientMsgId,
      });
      if (mounted) {
        snack(context, t('تم توجيه المنشور إلى ${selectedRoom['title']}', 'Forwarded to ${selectedRoom['title']}'));
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _sharePost(Map<String, dynamic> post) async {
    final author = (post['profiles'] as Map?)?['name'] ?? 'EG MASR';
    final text = [
      '$author — EG MASR',
      if ('${post['content'] ?? ''}'.trim().isNotEmpty) '${post['content']}'.trim(),
      if ('${post['media_url'] ?? ''}'.startsWith('http')) '${post['media_url']}',
    ].join('\n');
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('مشاركة المنشور', 'Share post'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFF0F2F5), borderRadius: BorderRadius.circular(10)),
                child: SelectableText(text),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _forwardToRoom(post);
                },
                icon: const Icon(Icons.send),
                label: Text(t('إرسال داخل الدردشة', 'Send in chat')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _postAction(String v, Map<String, dynamic> p) async {
    try {
      if (v == 'delete') {
        await sb.from('posts').delete().eq('id', p['id']);
      } else if (v == 'report') {
        await sb.from('admin_reports').insert({'title': t('بلاغ عن منشور', 'Post report'), 'details': 'post:${p['id']}'});
        if (mounted) snack(context, t('تم إرسال البلاغ للإدارة', 'Report sent to admin'));
      } else if (v == 'block') {
        await sb.from('blocks').insert({'blocked_id': p['author_id']});
        if (mounted) snack(context, t('تم حظر المستخدم', 'User blocked'));
      }
      await _load(loadMore: false);
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = sb.auth.currentUser?.id;
    return RefreshIndicator(
      onRefresh: () => _load(loadMore: false),
      child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _ctrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: t('بماذا تفكر؟', "What's on your mind?"),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      OutlinedButton.icon(onPressed: _uploading ? null : () => _attach(video: false, camera: false), icon: const Icon(Icons.photo), label: Text(t('صورة', 'Photo'))),
                      OutlinedButton.icon(onPressed: _uploading ? null : () => _attach(video: false, camera: true), icon: const Icon(Icons.photo_camera), label: Text(t('كاميرا', 'Camera'))),
                      OutlinedButton.icon(onPressed: _uploading ? null : () => _attach(video: true, camera: false), icon: const Icon(Icons.videocam), label: Text(t('فيديو', 'Video'))),
                      OutlinedButton.icon(onPressed: _addLocation, icon: const Icon(Icons.my_location), label: Text(t('موقعي', 'Location'))),
                    ],
                  ),
                  if (_uploading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                  if (_mediaUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(children: [
                        Icon(_postType == 'video' ? Icons.videocam : Icons.image, color: kGreen),
                        const SizedBox(width: 6),
                        Expanded(child: Text(t('تم إرفاق ملف', 'Media attached'))),
                        IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                                  _mediaUrl = null;
                                  _postType = 'text';
                                })),
                      ]),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      DropdownButton<String>(
                        value: _visibility,
                        items: [
                          DropdownMenuItem(value: 'all', child: Text(t('الكل', 'Public'))),
                          DropdownMenuItem(value: 'friends', child: Text(t('الأصدقاء', 'Friends'))),
                        ],
                        onChanged: (v) => setState(() => _visibility = v ?? 'all'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: _posting ? null : _post,
                        icon: const Icon(Icons.send),
                        label: Text(t('نشر', 'Post')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (!_loading && _posts.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(t('لا توجد منشورات بعد', 'No posts yet')))),
          ..._posts.map((p) {
            final id = '${p['id']}';
            final liked = _liked.contains(id);
            final saved = _saved.contains(id);
            final name = '${(p['profiles'] as Map?)?['name'] ?? 'EG MASR'}';
            final initial = name.trim().isEmpty ? 'E' : name.trim().substring(0, 1).toUpperCase();
            final likes = _likesCount(p);
            final comments = countOf(p['post_comments']);
            final hasMedia = '${p['media_url'] ?? ''}'.startsWith('http');

            return Card(
              key: ValueKey('post_$id'),
              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    leading: CircleAvatar(backgroundColor: kBlue, child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(p['visibility'] == 'friends' ? t('الأصدقاء', 'Friends') : t('عام', 'Public')),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => _postAction(v, p),
                      itemBuilder: (_) => [
                        if (myId != null && p['author_id'] == myId) PopupMenuItem(value: 'delete', child: Text(t('حذف المنشور', 'Delete post'))),
                        if (myId != null && p['author_id'] != myId) PopupMenuItem(value: 'report', child: Text(t('إبلاغ', 'Report'))),
                        if (myId != null && p['author_id'] != myId) PopupMenuItem(value: 'block', child: Text(t('حظر صاحب المنشور', 'Block author'))),
                      ],
                    ),
                  ),
                  if ('${p['content'] ?? ''}'.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                      child: Text('${p['content']}'.trim(), style: const TextStyle(height: 1.45)),
                    ),
                  if (hasMedia)
                    GestureDetector(
                      onDoubleTap: () => _toggleLike(id, forceLike: true),
                      child: p['post_type'] == 'video'
                          ? Container(
                              margin: const EdgeInsets.symmetric(horizontal: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: const Color(0xFFF0F2F5), borderRadius: BorderRadius.circular(12)),
                              child: Row(children: [
                                const Icon(Icons.play_circle_fill, color: kBlue, size: 32),
                                const SizedBox(width: 8),
                                Expanded(child: SelectableText('${p['media_url']}')),
                              ]),
                            )
                          : Image.network(
                              '${p['media_url']}',
                              height: 300,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              cacheHeight: 900,
                              errorBuilder: (_, __, ___) => const SizedBox(height: 120, child: Center(child: Icon(Icons.broken_image))),
                            ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? Colors.red : null),
                          onPressed: () => _toggleLike(id),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chat_bubble_outline),
                          onPressed: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => CommentsScreen(postId: id)));
                            _load(loadMore: false);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.send_outlined),
                          tooltip: t('توجيه لصديق', 'Forward'),
                          onPressed: () => _forwardToRoom(p),
                        ),
                        IconButton(
                          icon: const Icon(Icons.share_outlined),
                          tooltip: t('مشاركة', 'Share'),
                          onPressed: () => _sharePost(p),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? kBlue : null),
                          tooltip: t('حفظ', 'Save'),
                          onPressed: () => _toggleSave(id),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: Row(
                      children: [
                        Text('$likes ${t('إعجاب', 'likes')}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        if (comments > 0) ...[
                          const SizedBox(width: 14),
                          InkWell(
                            onTap: () async {
                              await Navigator.push(context, MaterialPageRoute(builder: (_) => CommentsScreen(postId: id)));
                              _load(loadMore: false);
                            },
                            child: Text('$comments ${t('تعليق', 'comments')}', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          if (_loadingMore) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        ],
      ),
    );
  }
}

class _FeedTabState extends State<FeedTab> {
  final _ctrl = TextEditingController();
  List<Map<String, dynamic>> _posts = [];
  Set<String> _liked = {};
  String _visibility = 'all';
  bool _loading = true;
  String? _mediaUrl;
  String _postType = 'text';
  bool _uploading = false;

  Future<void> _attach({required bool video, required bool camera}) async {
    setState(() => _uploading = true);
    try {
      final url = await pickAndUpload(context, video: video, camera: camera);
      if (url != null && mounted) {
        setState(() {
          _mediaUrl = url;
          _postType = video ? 'video' : 'image';
        });
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _addLocation() async {
    final xy = await currentCoords(context);
    if (xy != null) _ctrl.text = '${_ctrl.text} 📍 $xy'.trim();
  }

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
      final rows = await sb
          .from('posts')
          .select('*, profiles!posts_author_id_fkey(name), post_likes(count), post_comments(count)')
          .order('created_at', ascending: false)
          .limit(30);
      final likes = await sb.from('post_likes').select('post_id').eq('user_id', sb.auth.currentUser!.id);
      if (!mounted) return;
      setState(() {
        _posts = List<Map<String, dynamic>>.from(rows);
        _liked = {for (final l in likes) '${l['post_id']}'};
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      snack(context, errText(e), err: true);
    }
  }

  Future<void> _post() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty && _mediaUrl == null) return;
    try {
      await sb.from('posts').insert({
        'content': text,
        'visibility': _visibility,
        'media_url': _mediaUrl,
        'post_type': _postType,
      });
      _ctrl.clear();
      setState(() {
        _mediaUrl = null;
        _postType = 'text';
      });
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _postAction(String v, Map<String, dynamic> p) async {
    try {
      if (v == 'delete') {
        await sb.from('posts').delete().eq('id', p['id']);
      } else if (v == 'report') {
        await sb.from('admin_reports').insert({'title': t('بلاغ عن منشور', 'Post report'), 'details': 'post:${p['id']}'});
        if (mounted) snack(context, t('تم إرسال البلاغ للإدارة', 'Report sent to admin'));
      } else if (v == 'block') {
        await sb.from('blocks').insert({'blocked_id': p['author_id']});
        if (mounted) snack(context, t('تم حظر المستخدم', 'User blocked'));
      }
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _toggleLike(String id) async {
    try {
      if (_liked.contains(id)) {
        await sb.from('post_likes').delete().eq('post_id', id).eq('user_id', sb.auth.currentUser!.id);
      } else {
        await sb.from('post_likes').insert({'post_id': id});
      }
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
                  TextField(
                    controller: _ctrl,
                    maxLines: 3,
                    decoration: InputDecoration(hintText: t('بماذا تفكر؟', "What's on your mind?"), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      OutlinedButton.icon(onPressed: _uploading ? null : () => _attach(video: false, camera: false), icon: const Icon(Icons.photo), label: Text(t('صورة', 'Photo'))),
                      OutlinedButton.icon(onPressed: _uploading ? null : () => _attach(video: false, camera: true), icon: const Icon(Icons.photo_camera), label: Text(t('كاميرا', 'Camera'))),
                      OutlinedButton.icon(onPressed: _uploading ? null : () => _attach(video: true, camera: false), icon: const Icon(Icons.videocam), label: Text(t('فيديو', 'Video'))),
                      OutlinedButton.icon(onPressed: _addLocation, icon: const Icon(Icons.my_location), label: Text(t('موقعي', 'Location'))),
                    ],
                  ),
                  if (_uploading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                  if (_mediaUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(children: [
                        Icon(_postType == 'video' ? Icons.videocam : Icons.image, color: kGreen),
                        const SizedBox(width: 6),
                        Expanded(child: Text(t('تم إرفاق ملف', 'Media attached'))),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() { _mediaUrl = null; _postType = 'text'; })),
                      ]),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      DropdownButton<String>(
                        value: _visibility,
                        items: [
                          DropdownMenuItem(value: 'all', child: Text(t('الكل', 'Public'))),
                          DropdownMenuItem(value: 'friends', child: Text(t('الأصدقاء', 'Friends'))),
                        ],
                        onChanged: (v) => setState(() => _visibility = v ?? 'all'),
                      ),
                      const Spacer(),
                      FilledButton.icon(onPressed: _post, icon: const Icon(Icons.send), label: Text(t('نشر', 'Post'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (!_loading && _posts.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(t('لا توجد منشورات بعد', 'No posts yet')))),
          ..._posts.map((p) {
            final id = '${p['id']}';
            final liked = _liked.contains(id);
            final name = (p['profiles'] as Map?)?['name'] ?? '';
            final likes = (p['post_likes'] is List && (p['post_likes'] as List).isNotEmpty) ? (p['post_likes'] as List).first['count'] : 0;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$name', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text('${p['content'] ?? ''}'),
                    if ('${p['media_url'] ?? ''}'.startsWith('http')) ...[
                      const SizedBox(height: 8),
                      if (p['post_type'] == 'video')
                        Row(children: [const Icon(Icons.videocam), const SizedBox(width: 6), Expanded(child: SelectableText('${p['media_url']}'))])
                      else
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network('${p['media_url']}', height: 190, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
                        ),
                    ],
                    const Divider(),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => _toggleLike(id),
                          icon: Icon(liked ? Icons.thumb_up : Icons.thumb_up_outlined),
                          label: Text('${t('إعجاب', 'Like')} ($likes)'),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            await Navigator.push(context, MaterialPageRoute(builder: (_) => CommentsScreen(postId: id)));
                            _load();
                          },
                          icon: const Icon(Icons.comment_outlined),
                          label: Text('${t('تعليق', 'Comment')} (${countOf(p['post_comments'])})'),
                        ),
                        const Spacer(),
                        PopupMenuButton<String>(
                          onSelected: (v) => _postAction(v, p),
                          itemBuilder: (_) => [
                            if (p['author_id'] == sb.auth.currentUser!.id) PopupMenuItem(value: 'delete', child: Text(t('حذف المنشور', 'Delete post'))),
                            if (p['author_id'] != sb.auth.currentUser!.id) PopupMenuItem(value: 'report', child: Text(t('إبلاغ', 'Report'))),
                            if (p['author_id'] != sb.auth.currentUser!.id) PopupMenuItem(value: 'block', child: Text(t('حظر صاحب المنشور', 'Block author'))),
                          ],
                        ),
                      ],
                    ),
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

// ======================= CHAT =======================

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});
  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final _msg = TextEditingController();
  List<Map<String, dynamic>> _rooms = [];
  String? _active;
  Map<String, String> _names = {};
  bool _sending = false;
  DateTime? _lastSendAt;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    try {
      final rows = await sb.from('chat_rooms').select('id, title, created_by').order('created_at', ascending: false).limit(50);
      if (!mounted) return;
      setState(() {
        _rooms = List<Map<String, dynamic>>.from(rows);
        _active ??= _rooms.isNotEmpty ? '${_rooms.first['id']}' : null;
      });
      _loadNames();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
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

  Future<void> _openCreateRoomSheet() async {
    final title = TextEditingController();
    final member = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t('محادثة جديدة', 'New chat'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            const SizedBox(height: 10),
            TextField(controller: title, decoration: InputDecoration(labelText: t('اسم المحادثة', 'Chat title'), border: const OutlineInputBorder())),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: member, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف العضو (اختياري)', 'Member phone (optional)'), border: const OutlineInputBorder()))),
              IconButton(
                icon: const Icon(Icons.contacts),
                onPressed: () async {
                  final ph = await pickContactPhone(ctx);
                  if (ph != null) member.text = ph;
                },
              ),
            ]),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('إنشاء', 'Create'))),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final roomTitle = title.text.trim();
    if (roomTitle.isEmpty) return;
    try {
      final room = await sb.from('chat_rooms').insert({'title': roomTitle}).select().single();
      final ph = member.text.trim();
      if (ph.isNotEmpty) {
        final p = await findUser(normPhone(ph));
        if (p == null) {
          if (mounted) snack(context, t('رقم الهاتف غير مسجل في التطبيق', 'That phone is not registered'), err: true);
        } else {
          await sb.from('room_members').insert({'room_id': room['id'], 'user_id': p['id']});
        }
      }
      _active = '${room['id']}';
      await _loadRooms();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _send() async {
    if (_sending) return;
    final now = DateTime.now();
    if (_lastSendAt != null && now.difference(_lastSendAt!).inMilliseconds < 500) return;
    final text = _msg.text.trim();
    if (text.isEmpty || _active == null) return;
    setState(() => _sending = true);
    _lastSendAt = now;
    try {
      final clientMsgId = 'msg_${DateTime.now().microsecondsSinceEpoch}';
      await sb.from('chat_messages').insert({
        'room_id': _active,
        'body': text,
        'client_msg_id': clientMsgId,
      });
      _msg.clear();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _shortTime(dynamic raw) {
    final s = '$raw';
    if (s.length < 16) return '';
    return s.substring(11, 16);
  }

  @override
  Widget build(BuildContext context) {
    final me = sb.auth.currentUser?.id;
    final activeRoom = _rooms.where((r) => '${r['id']}' == _active).toList();
    final canAdd = activeRoom.isNotEmpty && me != null && activeRoom.first['created_by'] == me;

    return Container(
      color: const Color(0xFFEFEAE2),
      child: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: _rooms.map((r) {
                        final id = '${r['id']}';
                        final sel = id == _active;
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text('${r['title']}'),
                            selected: sel,
                            selectedColor: kGreen.withValues(alpha: 0.16),
                            onSelected: (_) {
                              setState(() => _active = id);
                              _loadNames();
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                if (_active != null)
                  IconButton(
                    icon: const Icon(Icons.group_outlined),
                    tooltip: t('الأعضاء', 'Members'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomMembersScreen(roomId: _active!, canAdd: canAdd))),
                  ),
                IconButton.filledTonal(
                  icon: const Icon(Icons.add_comment),
                  tooltip: t('محادثة جديدة', 'New chat'),
                  onPressed: _openCreateRoomSheet,
                ),
              ],
            ),
          ),
          Expanded(
            child: _active == null
                ? Center(child: Text(t('أنشئ محادثة للبدء', 'Create a chat to start')))
                : StreamBuilder<List<Map<String, dynamic>>>(
                    key: ValueKey(_active),
                    stream: sb.from('chat_messages').stream(primaryKey: ['id']).eq('room_id', _active!).order('created_at', ascending: false).limit(60),
                    builder: (_, snap) {
                      final rawMsgs = snap.data ?? const <Map<String, dynamic>>[];
                      final msgs = rawMsgs.reversed.toList();
                      return ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: msgs.length,
                        itemBuilder: (_, i) {
                          final m = msgs[i];
                          final mine = me != null && m['sender_id'] == me;
                          final senderName = _names['${m['sender_id']}'] ?? '';
                          return Align(
                            alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                            child: Container(
                              key: ValueKey('msg_${m['id']}'),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: mine ? const Color(0xFFD9FDD3) : Colors.white,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(14),
                                  topRight: const Radius.circular(14),
                                  bottomLeft: Radius.circular(mine ? 14 : 4),
                                  bottomRight: Radius.circular(mine ? 4 : 14),
                                ),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 2, offset: const Offset(0, 1))],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!mine && senderName.isNotEmpty)
                                    Text(senderName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: kGreen)),
                                  Text('${m['body'] ?? ''}', style: const TextStyle(fontSize: 14.5)),
                                  const SizedBox(height: 2),
                                  Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: Text(_shortTime(m['created_at']), style: const TextStyle(fontSize: 10.5, color: Colors.black54)),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msg,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: t('اكتب رسالة...', 'Type a message...'),
                        filled: true,
                        fillColor: const Color(0xFFF0F2F5),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: kGreen,
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white, size: 19),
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

class _ChatTabState extends State<ChatTab> {
  final _title = TextEditingController();
  final _member = TextEditingController();
  final _msg = TextEditingController();
  List<Map<String, dynamic>> _rooms = [];
  String? _active;
  Map<String, String> _names = {};

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  @override
  void dispose() {
    _title.dispose();
    _member.dispose();
    _msg.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    try {
      final rows = await sb.from('chat_rooms').select().order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _rooms = List<Map<String, dynamic>>.from(rows);
        _active ??= _rooms.isNotEmpty ? '${_rooms.first['id']}' : null;
      });
      _loadNames();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _loadNames() async {
    if (_active == null) return;
    try {
      final rows = await sb.from('room_members').select('user_id, profiles(name)').eq('room_id', _active!);
      if (mounted) {
        setState(() => _names = {for (final r in rows) '${r['user_id']}': '${(r['profiles'] as Map?)?['name'] ?? ''}'});
      }
    } catch (_) {}
  }

  Future<void> _createRoom() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    try {
      final room = await sb.from('chat_rooms').insert({'title': title}).select().single();
      final ph = _member.text.trim();
      if (ph.isNotEmpty) {
        final p = await findUser(normPhone(ph));
        if (p == null) {
          if (mounted) snack(context, t('رقم الهاتف غير مسجل في التطبيق', 'That phone is not registered'), err: true);
        } else {
          await sb.from('room_members').insert({'room_id': room['id'], 'user_id': p['id']});
        }
      }
      _title.clear();
      _member.clear();
      _active = '${room['id']}';
      await _loadRooms();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _send() async {
    final text = _msg.text.trim();
    if (text.isEmpty || _active == null) return;
    try {
      await sb.from('chat_messages').insert({'room_id': _active, 'body': text});
      _msg.clear();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = sb.auth.currentUser!.id;
    return Column(
      children: [
        Card(
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(controller: _title, decoration: InputDecoration(labelText: t('اسم محادثة جديدة', 'New chat title'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: _member, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف العضو (اختياري)', 'Member phone (optional)'), border: const OutlineInputBorder()))),
                  IconButton(
                    icon: const Icon(Icons.contacts),
                    tooltip: t('من جهات الاتصال', 'From contacts'),
                    onPressed: () async {
                      final ph = await pickContactPhone(context);
                      if (ph != null) _member.text = ph;
                    },
                  ),
                ]),
                const SizedBox(height: 8),
                Align(alignment: AlignmentDirectional.centerEnd, child: FilledButton(onPressed: _createRoom, child: Text(t('إنشاء', 'Create')))),
              ],
            ),
          ),
        ),
        if (_active != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              icon: const Icon(Icons.group),
              label: Text(t('الأعضاء', 'Members')),
              onPressed: () {
                final room = _rooms.where((r) => '${r['id']}' == _active).toList();
                final canAdd = room.isNotEmpty && room.first['created_by'] == me;
                Navigator.push(context, MaterialPageRoute(builder: (_) => RoomMembersScreen(roomId: _active!, canAdd: canAdd)));
              },
            ),
          ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: _rooms.map((r) {
              final id = '${r['id']}';
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(label: Text('${r['title']}'), selected: id == _active, onSelected: (_) {
                  setState(() => _active = id);
                  _loadNames();
                }),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: _active == null
              ? Center(child: Text(t('أنشئ محادثة للبدء', 'Create a chat to start')))
              : StreamBuilder<List<Map<String, dynamic>>>(
                  key: ValueKey(_active),
                  stream: sb.from('chat_messages').stream(primaryKey: ['id']).eq('room_id', _active!).order('created_at', ascending: false).limit(100),
                  builder: (_, snap) {
                    final msgs = (snap.data ?? []).reversed.toList();
                    return ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: msgs.length,
                      itemBuilder: (_, i) {
                        final m = msgs[i];
                        final mine = m['sender_id'] == me;
                        return Align(
                          alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 3),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: mine ? kBlue.withValues(alpha: 0.15) : Colors.white, borderRadius: BorderRadius.circular(12)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!mine && (_names['${m['sender_id']}'] ?? '').isNotEmpty)
                                  Text(_names['${m['sender_id']}']!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: kBlue)),
                                Text('${m['body'] ?? ''}'),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(child: TextField(controller: _msg, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: t('اكتب رسالة...', 'Type a message...'), border: const OutlineInputBorder()))),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _send, icon: const Icon(Icons.send)),
            ],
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
      final uid = sb.auth.currentUser!.id;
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
      final m = await sb.from('merchants').select('store_name,status').eq('owner_id', sb.auth.currentUser!.id).maybeSingle();
      if (mounted) {
        setState(() {
          _merchantStatus = m?['status'] as String?;
          _storeName = m?['store_name'] as String?;
        });
      }
    } catch (_) {}
    try {
      final uid = sb.auth.currentUser!.id;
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
        Card(
          color: kGreen,
          child: Padding(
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
                          Icon(x.icon, size: 34, color: kBlue),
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
          Card(
            color: kGreen,
            child: Padding(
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
                  Expanded(child: TextField(controller: _topup, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('شحن تجريبي (حتى 1000)', 'Demo top-up (max 1000)'), border: const OutlineInputBorder()))),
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
                    Expanded(child: TextField(controller: _to, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف المستلم (مسجل في التطبيق)', 'Recipient phone (registered)'), border: const OutlineInputBorder()))),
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
                  TextField(controller: _pin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الرقم السري للتحويل', 'Transfer PIN'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _amt, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('المبلغ', 'Amount'), border: const OutlineInputBorder()))),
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
                    TextField(controller: _oldPin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الرقم السري الحالي', 'Current PIN'), border: const OutlineInputBorder())),
                    const SizedBox(height: 8),
                  ],
                  TextField(controller: _newPin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم سري جديد', 'New PIN'), border: const OutlineInputBorder())),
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
                    Expanded(child: TextField(controller: _dLim, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('اليومي', 'Daily'), border: const OutlineInputBorder()))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: _mLim, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الشهري', 'Monthly'), border: const OutlineInputBorder()))),
                  ]),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: _busy ? null : () => _run(() async {
                      await sb.from('wallets').update({'daily_limit': parseNum(_dLim.text.trim()) ?? 0, 'monthly_limit': parseNum(_mLim.text.trim()) ?? 0}).eq('user_id', sb.auth.currentUser!.id);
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
                        decoration: InputDecoration(labelText: t(f.ar, f.en), border: const OutlineInputBorder()),
                        items: f.options!.map((o) => DropdownMenuItem(value: o[0], child: Text(t(o[1], o[2])))).toList(),
                        onChanged: (v) => setState(() => _sel[f.key] = v ?? _sel[f.key]!),
                      )
                    else
                      TextField(
                        controller: _c[f.key],
                        keyboardType: f.number ? TextInputType.number : TextInputType.text,
                        decoration: InputDecoration(labelText: t(f.ar, f.en), border: const OutlineInputBorder()),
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
            ['birth_cert', 'شهادة ميلاد', 'Birth certificate'],
            ['national_id', 'بطاقة الرقم القومي', 'National ID'],
            ['criminal_record', 'فيش وتشبيه', 'Criminal record certificate'],
            ['passport', 'جواز سفر', 'Passport'],
            ['driving_license', 'رخصة قيادة', 'Driving license'],
            ['vehicle_license', 'رخصة مركبة', 'Vehicle license'],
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
                  SizedBox(width: 90, child: TextField(controller: _guests, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الأفراد', 'Guests'), border: const OutlineInputBorder()))),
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
      stream: sb.from('notifications').stream(primaryKey: ['id']).eq('user_id', sb.auth.currentUser!.id),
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
                await sb.from('notifications').update({'is_read': true}).eq('user_id', sb.auth.currentUser!.id);
              } catch (e) {
                if (context.mounted) snack(context, errText(e), err: true);
              }
            },
            child: Text(t('قراءة الكل', 'Mark all read')),
          ),
        ],
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: sb.from('notifications').stream(primaryKey: ['id']).eq('user_id', sb.auth.currentUser!.id),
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
      await sb.from('profiles').update({'name': _name.text.trim(), 'bio': _bio.text.trim()}).eq('id', sb.auth.currentUser!.id);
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
                  TextField(controller: _name, decoration: InputDecoration(labelText: t('الاسم', 'Name'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: _bio, decoration: InputDecoration(labelText: t('نبذة', 'Bio'), border: const OutlineInputBorder())),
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
                  TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: t('كلمة سر جديدة', 'New password'), border: const OutlineInputBorder())),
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
                  TextField(controller: _code, decoration: InputDecoration(labelText: t('كود الباص', 'Bus code'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: _route, decoration: InputDecoration(labelText: t('خط السير', 'Route name'), border: const OutlineInputBorder())),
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
                TextField(controller: _name, decoration: InputDecoration(labelText: t('اسم المحطة', 'Stop name'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: _lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: InputDecoration(labelText: 'Latitude', border: const OutlineInputBorder()))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: _lng, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: InputDecoration(labelText: 'Longitude', border: const OutlineInputBorder()))),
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
                subtitle: Text('${t('موعد الوصول', 'Scheduled')}: ${'${st['scheduled_time']}'.substring(0, 5)}'),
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
                TextField(controller: _name, decoration: InputDecoration(labelText: t('اسم الموظف', 'Employee name'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('هاتف الموظف (مسجل بالتطبيق)', 'Employee phone (registered)'), border: const OutlineInputBorder()))),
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
                  decoration: InputDecoration(labelText: t('محطة الموظف', 'Employee stop'), border: const OutlineInputBorder()),
                  items: _stops.map((s) => DropdownMenuItem(value: '${s['id']}', child: Text('${s['name']} (${'${s['scheduled_time']}'.substring(0, 5)})'))).toList(),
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
                  TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('هاتف السائق (مسجل بالتطبيق)', 'Driver phone (registered)'), border: const OutlineInputBorder())),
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
      final rows = await sb.from('bus_routes').select().eq('driver_id', sb.auth.currentUser!.id);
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
              decoration: InputDecoration(labelText: t('الباص', 'Bus'), border: const OutlineInputBorder()),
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
          const SizedBox(height: 16),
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
                      subtitle: Text('${t('محطتك', 'Your stop')}: ${stop?['name']} · ${t('الموعد', 'Time')}: ${'${stop?['scheduled_time']}'.substring(0, 5)}'),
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
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [kBlue, kGreen], begin: Alignment.topLeft, end: Alignment.bottomRight),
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
                TextField(controller: _addr, decoration: InputDecoration(labelText: t('عنوان التوصيل', 'Delivery address'), border: const OutlineInputBorder())),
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
        stream: sb.from('orders').stream(primaryKey: ['id']).eq('customer_id', sb.auth.currentUser!.id),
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
      final rows = await sb.from('products').select().eq('merchant_id', sb.auth.currentUser!.id).order('created_at', ascending: false);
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
                TextField(controller: _name, decoration: InputDecoration(labelText: t('اسم المنتج', 'Product name'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: _desc, decoration: InputDecoration(labelText: t('وصف (اختياري)', 'Description (optional)'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: _price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('السعر', 'Price'), border: const OutlineInputBorder())),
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
    _sub = sb.from('orders').stream(primaryKey: ['id']).eq('merchant_id', sb.auth.currentUser!.id).listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb.from('orders').select('*, order_items(name,qty,price)').eq('merchant_id', sb.auth.currentUser!.id).order('created_at', ascending: false);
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
                    decoration: InputDecoration(labelText: t('الخدمة', 'Service'), border: const OutlineInputBorder()),
                    items: _kinds.map((k) => DropdownMenuItem(value: k[0], child: Text(t(k[1], k[2])))).toList(),
                    onChanged: (v) => setState(() => _kind = v ?? _kind),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: _ref, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم المشترك / العداد / الموبايل', 'Subscriber / meter / mobile number'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: _amt, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('المبلغ', 'Amount'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: _pin, obscureText: true, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الرقم السري', 'PIN'), border: const OutlineInputBorder())),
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
          TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: t('الإيميل', 'Email'), border: const OutlineInputBorder())),
          const SizedBox(height: 10),
          FilledButton(onPressed: _busy ? null : _send, child: Text(_sent ? t('إعادة إرسال الكود', 'Resend code') : t('إرسال كود', 'Send code'))),
          if (_sent) ...[
            const SizedBox(height: 20),
            TextField(controller: _code, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('الكود المرسل للبريد', 'Code from email'), border: const OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: t('كلمة سر جديدة', 'New password'), border: const OutlineInputBorder())),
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
    final me = sb.auth.currentUser!.id;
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
              Expanded(child: TextField(controller: _ctrl, onSubmitted: (_) => _send(), decoration: InputDecoration(hintText: t('اكتب تعليقاً...', 'Write a comment...'), border: const OutlineInputBorder()))),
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
                Expanded(child: TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف الصديق', 'Friend phone'), border: const OutlineInputBorder()))),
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
                      await sb.from('friendships').delete().eq('friend_id', f['friend_id']).eq('owner_id', sb.auth.currentUser!.id);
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
                      await sb.from('blocks').delete().eq('blocked_id', b['blocked_id']).eq('blocker_id', sb.auth.currentUser!.id);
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
                  Expanded(child: TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('إضافة عضو برقم الهاتف', 'Add member by phone'), border: const OutlineInputBorder()))),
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
  final _price = TextEditingController();
  String _type = 'car';
  List<Map<String, dynamic>> _rides = [];
  final List<StreamSubscription> _subs = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _subs.add(sb.from('rides').stream(primaryKey: ['id']).eq('rider_id', sb.auth.currentUser!.id).listen((_) => _load()));
    _subs.add(sb.from('ride_offers').stream(primaryKey: ['id']).listen((_) => _load()));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _pickup.dispose();
    _dropoff.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await sb
          .from('rides')
          .select('*, ride_offers(id,price,status,profiles(name))')
          .eq('rider_id', sb.auth.currentUser!.id)
          .order('created_at', ascending: false)
          .limit(20);
      if (mounted) setState(() => _rides = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _create() async {
    final pr = parseNum(_price.text.trim());
    if (_pickup.text.trim().isEmpty || _dropoff.text.trim().isEmpty || pr == null || pr <= 0) {
      snack(context, t('أدخل نقطة الانطلاق والوجهة والسعر المقترح', 'Enter pickup, dropoff and a proposed price'), err: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await sb.from('rides').insert({'ride_type': _type, 'pickup': _pickup.text.trim(), 'dropoff': _dropoff.text.trim(), 'agreed_price': pr});
      _pickup.clear();
      _dropoff.clear();
      _price.clear();
      await _load();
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
          title: Text(t('رقم التواصل', 'Contact number')),
          content: SelectableText('${ph ?? '-'}', style: const TextStyle(fontSize: 20)),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(t('إغلاق', 'Close')))],
        ),
      );
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _call(String fn, Map<String, dynamic> params) async {
    try {
      await sb.rpc(fn, params: params);
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('المشاوير', 'Rides'))),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            color: Colors.amber.shade100,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(t('تجريبي: السعر بالاتفاق. اقترح سعراً وسيصلك عروض من السائقين، واختر العرض المناسب.', 'Demo: price by agreement. Propose a price, drivers send offers, pick one.')),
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
                    decoration: InputDecoration(labelText: t('نوع المركبة', 'Vehicle'), border: const OutlineInputBorder()),
                    items: ['car', 'motorcycle', 'pickup_truck', 'jumbo_truck'].map((v) => DropdownMenuItem(value: v, child: Text(rideTypeLabel(v)))).toList(),
                    onChanged: (v) => setState(() => _type = v ?? _type),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: _pickup, decoration: InputDecoration(labelText: t('نقطة الانطلاق', 'Pickup'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: _dropoff, decoration: InputDecoration(labelText: t('الوجهة', 'Dropoff'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: _price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('السعر المقترح', 'Proposed price'), border: const OutlineInputBorder())),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _busy ? null : _create, child: Text(t('اطلب مشوار', 'Request ride'))),
                ],
              ),
            ),
          ),
          ..._rides.map((r) {
            final st = '${r['status']}';
            final offers = ((r['ride_offers'] as List?) ?? []).where((o) => o['status'] != 'rejected').toList();
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r['pickup']} → ${r['dropoff']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('${rideTypeLabel('${r['ride_type']}')} · ${rideStatusLabel(st)} · ${r['agreed_price']} ${t('ج.م', 'EGP')}'),
                    if (st == 'requested') ...[
                      const SizedBox(height: 6),
                      if (offers.isEmpty) Text(t('لا توجد عروض بعد...', 'No offers yet...')),
                      ...offers.map((o) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.local_offer),
                            title: Text('${(o['profiles'] as Map?)?['name'] ?? ''} — ${o['price']} ${t('ج.م', 'EGP')}'),
                            trailing: FilledButton(onPressed: () => _call('accept_offer', {'p_offer': o['id']}), child: Text(t('قبول', 'Accept'))),
                          )),
                    ],
                    if (st == 'requested' || st == 'accepted')
                      TextButton(onPressed: () => _call('set_ride_status', {'p_ride': r['id'], 'p_status': 'cancelled'}), child: Text(t('إلغاء المشوار', 'Cancel ride'))),
                    if (st == 'accepted' || st == 'on_trip' || st == 'done')
                      ...offers.where((o) => o['status'] == 'accepted').map((o) => Row(children: [
                            Expanded(child: Text('${t('السائق', 'Driver')}: ${(o['profiles'] as Map?)?['name'] ?? ''}')),
                            TextButton(onPressed: () => _showContact('${r['id']}'), child: Text(t('رقم السائق', 'Driver phone'))),
                          ])),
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
    _sub = sb.from('rides').stream(primaryKey: ['id']).eq('status', 'requested').listen((_) => _load());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final o = await sb.from('rides').select().eq('status', 'requested').order('created_at', ascending: false).limit(30);
      final m = await sb.from('rides').select().eq('driver_id', sb.auth.currentUser!.id).order('created_at', ascending: false).limit(30);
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
            child: TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t('بحث بالاسم أو الهاتف', 'Search name or phone'), border: const OutlineInputBorder())),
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
                  decoration: InputDecoration(labelText: t('النوع', 'Type'), border: const OutlineInputBorder()),
                  items: [
                    DropdownMenuItem(value: 'hotel', child: Text(t('فندق', 'Hotel'))),
                    DropdownMenuItem(value: 'restaurant', child: Text(t('مطعم', 'Restaurant'))),
                    DropdownMenuItem(value: 'cafe', child: Text(t('كافيه', 'Cafe'))),
                  ],
                  onChanged: (v) => setState(() => _cat = v ?? _cat),
                ),
                const SizedBox(height: 8),
                TextField(controller: _nameAr, decoration: InputDecoration(labelText: t('الاسم بالعربي', 'Arabic name'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: _nameEn, decoration: InputDecoration(labelText: t('الاسم بالإنجليزي', 'English name'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: _offerAr, decoration: InputDecoration(labelText: t('العرض بالعربي', 'Offer (Arabic)'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: _offerEn, decoration: InputDecoration(labelText: t('العرض بالإنجليزي', 'Offer (English)'), border: const OutlineInputBorder())),
                const SizedBox(height: 8),
                TextField(controller: _price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('السعر', 'Price'), border: const OutlineInputBorder())),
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
