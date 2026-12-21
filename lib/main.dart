import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_map/flutter_map.dart'
    show FlutterMap, MapController, MapOptions, Marker, MarkerLayer, TileLayer;
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String kSupabaseUrl = 'https://bdbdimphbrsezftindck.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_Zik6vfMWUdxgdws1wrshjg_GeiJiqcq';
const String kMediaBucket = 'eg_masr_media';
const Color kBlue = Color(0xFF1877F2);
const Color kGreen = Color(0xFF006A4E);

SupabaseClient get sb => Supabase.instance.client;
String? get currentUid => sb.auth.currentUser?.id;

final ValueNotifier<bool> isAr = ValueNotifier<bool>(true);
String t(String ar, String en) => isAr.value ? ar : en;

String normPhone(String raw) {
  var p = raw.replaceAll(RegExp(r'[\s\-()]'), '');
  if (p.startsWith('00')) p = '+${p.substring(2)}';
  if (p.startsWith('0')) p = '+20${p.substring(1)}';
  if (p.isNotEmpty && !p.startsWith('+')) p = '+$p';
  return p;
}

void snack(BuildContext c, String m, {bool err = false}) {
  if (!c.mounted) return;
  ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(
      content: Text(m),
      backgroundColor: err ? Colors.red.shade700 : kBlue,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

String errText(Object e) {
  if (e is PostgrestException) return e.message;
  if (e is AuthException) return e.message;
  return '$e';
}

Future<bool> ensurePermission(BuildContext c, Permission p) async {
  var s = await p.status;
  if (s.isGranted || s.isLimited) return true;
  s = await p.request();
  if (s.isGranted || s.isLimited) return true;
  if (c.mounted) {
    if (s.isPermanentlyDenied) {
      snack(c, t('فعّل الصلاحية من إعدادات الهاتف', 'Enable permission in settings'), err: true);
      await openAppSettings();
    } else {
      snack(c, t('الصلاحية مطلوبة لتشغيل هذه الميزة', 'Permission required'), err: true);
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
    if (c.mounted) snack(c, t('شغّل خدمة الموقع GPS', 'Turn on GPS'), err: true);
    return null;
  }
  if (!c.mounted || !await ensurePermission(c, Permission.locationWhenInUse)) return null;
  final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
  return '${pos.latitude.toStringAsFixed(5)},${pos.longitude.toStringAsFixed(5)}';
}

Future<String?> pickAndUpload(BuildContext c, {required bool video, required bool camera}) async {
  final uid = currentUid;
  if (uid == null) return null;
  if (camera && !await ensurePermission(c, Permission.camera)) return null;
  final picker = ImagePicker();
  final src = camera ? ImageSource.camera : ImageSource.gallery;
  final XFile? f = video
      ? await picker.pickVideo(source: src)
      : await picker.pickImage(source: src, imageQuality: 80);
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : (video ? 'mp4' : 'jpg');
  final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
  await sb.storage.from(kMediaBucket).uploadBinary(path, bytes);
  return sb.storage.from(kMediaBucket).getPublicUrl(path);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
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
          cardTheme: CardThemeData(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: Colors.grey.shade200),
            ),
          ),
        ),
        home: const AuthGate(),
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
  bool _company = false;
  bool _signUp = false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_email, _pass, _name, _phone, _cName, _cAddr, _cTax, _cRep]) {
      c.dispose();
    }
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
    if (_signUp &&
        _company &&
        (_cName.text.trim().isEmpty ||
            _cAddr.text.trim().isEmpty ||
            _cTax.text.trim().isEmpty ||
            _cRep.text.trim().isEmpty)) {
      snack(context, t('أكمل بيانات الشركة كلها', 'Complete all company details'), err: true);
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
            'account_type': _company ? 'company' : 'personal',
            if (_company) ...{
              'company_name': _cName.text.trim(),
              'company_address': _cAddr.text.trim(),
              'tax_number': _cTax.text.trim(),
              'representative_name': _cRep.text.trim(),
              'representative_phone': normPhone(_phone.text),
            },
          },
        );
        if (res.session == null && mounted) {
          snack(context, t('تم إنشاء الحساب. أكّد الإيميل ثم سجّل الدخول', 'Account created. Confirm email first'));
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
                  const Icon(Icons.public, size: 64, color: kBlue),
                  const SizedBox(height: 8),
                  const Text('EG MASR', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: kBlue)),
                  const SizedBox(height: 24),
                  if (_signUp) ...[
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(value: false, label: Text(t('حساب شخصي', 'Personal')), icon: const Icon(Icons.person)),
                        ButtonSegment(value: true, label: Text(t('حساب شركة', 'Company')), icon: const Icon(Icons.business)),
                      ],
                      selected: {_company},
                      onSelectionChanged: (v) => setState(() => _company = v.first),
                    ),
                    const SizedBox(height: 10),
                    TextField(controller: _name, decoration: InputDecoration(labelText: t('الاسم الكامل', 'Full name'), border: const OutlineInputBorder())),
                    const SizedBox(height: 10),
                    TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: _company ? t('رقم هاتف المفوض', 'Rep phone') : t('رقم الهاتف', 'Phone'), border: const OutlineInputBorder())),
                    const SizedBox(height: 10),
                    if (_company) ...[
                      TextField(controller: _cName, decoration: InputDecoration(labelText: t('اسم الشركة', 'Company name'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _cAddr, decoration: InputDecoration(labelText: t('عنوان الشركة', 'Company address'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _cTax, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('رقم التسجيل الضريبي', 'Tax number'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                      TextField(controller: _cRep, decoration: InputDecoration(labelText: t('اسم المفوض', 'Representative'), border: const OutlineInputBorder())),
                      const SizedBox(height: 10),
                    ],
                  ],
                  TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: t('الإيميل', 'Email'), border: const OutlineInputBorder())),
                  const SizedBox(height: 10),
                  TextField(controller: _pass, obscureText: true, decoration: InputDecoration(labelText: t('كلمة السر', 'Password'), border: const OutlineInputBorder())),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_signUp ? t('إنشاء حساب', 'Create account') : t('تسجيل الدخول', 'Sign in')),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _signUp = !_signUp),
                    child: Text(_signUp ? t('عندي حساب بالفعل', 'Have an account') : t('إنشاء حساب جديد', 'Create new account')),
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

// ======================= FEED (OPTIMISTIC LIKES + MEDIA) =======================

class FeedTab extends StatefulWidget {
  const FeedTab({super.key});
  @override
  State<FeedTab> createState() => _FeedTabState();
}

class _FeedTabState extends State<FeedTab> {
  final _ctrl = TextEditingController();
  List> _posts = [];
  Set<String> _liked = {};
  Map<String, int> _likeCounts = {};
  String _visibility = 'all';
  bool _loading = true;
  String? _mediaUrl;
  String _postType = 'text';
  bool _uploading = false;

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

  Future<void> _load() async {
    final uid = currentUid;
    if (uid == null) return;
    try {
      final rows = await sb
          .from('posts')
          .select('*, profiles!posts_author_id_fkey(name), post_likes(count)')
          .order('created_at', ascending: false)
          .limit(30);
      final likes = await sb.from('post_likes').select('post_id').eq('user_id', uid);
      final list = List>.from(rows);
      final counts = <String, int>{};
      for (final p in list) {
        final id = '${p['id']}';
        final rawLikes = p['post_likes'];
        final c = (rawLikes is List && rawLikes.isNotEmpty) ? ((rawLikes.first['count'] as num?)?.toInt() ?? 0) : 0;
        counts[id] = c;
      }
      if (!mounted) return;
      setState(() {
        _posts = list;
        _liked = {for (final l in likes) '${l['post_id']}'};
        _likeCounts = counts;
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

  Future<void> _toggleLike(String id) async {
    final uid = currentUid;
    if (uid == null) return;
    final wasLiked = _liked.contains(id);
    final prevCount = _likeCounts[id] ?? 0;

    setState(() {
      if (wasLiked) {
        _liked.remove(id);
        _likeCounts[id] = (prevCount - 1).clamp(0, 999999);
      } else {
        _liked.add(id);
        _likeCounts[id] = prevCount + 1;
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
          if (wasLiked) {
            _liked.add(id);
          } else {
            _liked.remove(id);
          }
          _likeCounts[id] = prevCount;
        });
        snack(context, errText(e), err: true);
      }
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
            final likes = _likeCounts[id] ?? 0;
            final media = '${p['media_url'] ?? ''}';
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(radius: 16, backgroundColor: kBlue.withValues(alpha: 0.12), child: const Icon(Icons.person, size: 18, color: kBlue)),
                        const SizedBox(width: 8),
                        Expanded(child: Text('$name', style: const TextStyle(fontWeight: FontWeight.bold))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('${p['content'] ?? ''}'),
                    if (media.startsWith('http')) ...[
                      const SizedBox(height: 8),
                      if (p['post_type'] == 'video')
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                          child: Row(children: [const Icon(Icons.play_circle_fill, color: kGreen), const SizedBox(width: 8), Expanded(child: SelectableText(media))]),
                        )
                      else
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(media, height: 200, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
                        ),
                    ],
                    const Divider(),
                    TextButton.icon(
                      onPressed: () => _toggleLike(id),
                      icon: Icon(liked ? Icons.thumb_up : Icons.thumb_up_outlined, color: liked ? kBlue : null),
                      label: Text('${t('إعجاب', 'Like')} ($likes)'),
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
  final _title = TextEditingController();
  final _member = TextEditingController();
  final _msg = TextEditingController();
  final _scroll = ScrollController();
  List> _rooms = [];
  String? _active;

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
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    try {
      final rows = await sb.from('chat_rooms').select().order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _rooms = List>.from(rows);
        _active ??= _rooms.isNotEmpty ? '${_rooms.first['id']}' : null;
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  Future<void> _createRoom() async {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    try {
      final room = await sb.from('chat_rooms').insert({'title': title}).select().single();
      final ph = _member.text.trim();
      if (ph.isNotEmpty) {
        final p = await sb.from('profiles').select('id').eq('phone', normPhone(ph)).maybeSingle();
        if (p == null) {
          if (mounted) snack(context, t('رقم الهاتف غير مسجل', 'Phone not registered'), err: true);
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent + 120, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = currentUid;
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
                  Expanded(child: TextField(controller: _member, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف العضو (اختياري)', 'Member phone'), border: const OutlineInputBorder()))),
                  IconButton(
                    icon: const Icon(Icons.contacts),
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
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: _rooms.map((r) {
              final id = '${r['id']}';
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(label: Text('${r['title']}'), selected: id == _active, onSelected: (_) => setState(() => _active = id)),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: _active == null
              ? Center(child: Text(t('أنشئ محادثة للبدء', 'Create a chat to start')))
              : StreamBuilder<List>>(
                  key: ValueKey(_active),
                  stream: sb.from('chat_messages').stream(primaryKey: ['id']).eq('room_id', _active!).order('created_at'),
                  builder: (_, snap) {
                    final msgs = snap.data ?? [];
                    return ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(12),
                      itemCount: msgs.length,
                      itemBuilder: (_, i) {
                        final m = msgs[i];
                        final mine = me != null && m['sender_id'] == me;
                        return Align(
                          alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 3),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: mine ? kBlue.withValues(alpha: 0.15) : Colors.white, borderRadius: BorderRadius.circular(12)),
                            child: Text('${m['body'] ?? ''}'),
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
  bool _isPassenger = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final uid = currentUid;
    if (uid == null) return;
    try {
      final w = await sb.from('wallets').select('balance').maybeSingle();
      if (mounted) setState(() => _balance = (w?['balance'] as num?)?.toDouble());
    } catch (_) {}
    try {
      final p = await sb.from('profiles').select('role').eq('id', uid).maybeSingle();
      final c = await sb.from('companies').select('company_name,status').eq('owner_id', uid).maybeSingle();
      if (mounted) {
        setState(() {
          _isAdmin = p?['role'] == 'admin';
          _companyStatus = c?['status'] as String?;
          _companyName = c?['company_name'] as String?;
        });
      }
    } catch (_) {}
    try {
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
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final tiles = <_Tile>[
      _Tile(Icons.account_balance_wallet, t('المحفظة', 'Wallet'), () => _open(const WalletScreen())),
      _Tile(Icons.local_taxi, t('مشاوير', 'Rides'), () => _open(const RidesScreen())),
      _Tile(Icons.receipt_long, t('الفواتير', 'Bills'), () => _open(const BillsScreen())),
      _Tile(Icons.account_balance, t('خدمات حكومية', 'Government'), () => _open(const GovScreen())),
      _Tile(Icons.hotel, t('حجوزات', 'Bookings'), () => _open(const BookingsScreen())),
    ];
    if (_companyStatus == 'approved') {
      tiles.add(_Tile(Icons.directions_bus, t('إدارة الباصات', 'Buses'), () => _open(const BusHubScreen())));
    }
    if (_isAdmin) {
      tiles.add(_Tile(Icons.admin_panel_settings, t('طلبات الشركات', 'Company requests'), () => _open(const AdminCompaniesScreen())));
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
        if (_companyStatus == 'pending' || _companyStatus == 'rejected')
          Card(
            color: _companyStatus == 'pending' ? Colors.amber.shade100 : Colors.red.shade100,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(_companyStatus == 'pending'
                  ? t('طلب تسجيل شركة ${_companyName ?? ''} قيد المراجعة.', 'Company request under review.')
                  : t('تم رفض طلب تسجيل الشركة.', 'Company request rejected.')),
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
  Map<String, dynamic>? _w;
  List> _tx = [];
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
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final w = await sb.from('wallets').select().maybeSingle();
      final tx = await sb.from('wallet_transactions').select().order('created_at', ascending: false).limit(20);
      if (!mounted) return;
      setState(() {
        _w = w;
        _tx = List>.from(tx);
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

  Future<bool> _confirmTransfer(String phone, double amount) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(t('تأكيد التحويل', 'Confirm transfer')),
        content: Text(t('تحويل $amount ج.م إلى $phone؟', 'Send $amount EGP to $phone?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('تأكيد', 'Confirm'))),
        ],
      ),
    );
    return res == true;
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
                  SelectableText('QR: ${_w?['qr_code'] ?? ''}', style: const TextStyle(color: Colors.white)),
                ],
              ),
            ),
          ),
          Card(
            color: Colors.amber.shade100,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Text(t('نسخة تجريبية: الأموال وهمية ولا يوجد ربط بنكي.', 'Demo: funds are simulated.')),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(child: TextField(controller: _topup, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('شحن تجريبي (حتى 1000)', 'Demo top-up'), border: const OutlineInputBorder()))),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _busy ? null : () => _run(() async {
                      final a = double.tryParse(_topup.text.trim()) ?? 0;
                      await sb.rpc('demo_topup', params: {'p_amount': a});
                    }, t('تم الشحن التجريبي', 'Top-up done')),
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
                  Text(t('تحويل لمستخدم آخر', 'Send to user'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: TextField(controller: _to, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: t('رقم هاتف المستلم', 'Recipient phone'), border: const OutlineInputBorder()))),
                    IconButton(
                      icon: const Icon(Icons.contacts),
                      onPressed: () async {
                        final ph = await pickContactPhone(context);
                        if (ph != null) _to.text = ph;
                      },
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: _amt, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('المبلغ', 'Amount'), border: const OutlineInputBorder()))),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _busy ? null : () async {
                          final phone = normPhone(_to.text);
                          final a = double.tryParse(_amt.text.trim()) ?? 0;
                          if (phone.isEmpty || a <= 0) return;
                          if (!await _confirmTransfer(phone, a)) return;
                          await _run(() async {
                            await sb.rpc('transfer_money', params: {'p_to_phone': phone, 'p_amount': a});
                            _to.clear();
                          }, t('تم التحويل', 'Transfer sent'));
                        },
                        child: Text(t('تحويل', 'Send')),
                      ),
                    ],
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
              title: Text('${x['type']}'),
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
  final List<List<String>>? options;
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
  List> _rows = [];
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
      if (mounted) setState(() => _rows = List>.from(rows));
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
        final n = double.tryParse(v);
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

class RidesScreen extends StatelessWidget {
  const RidesScreen({super.key});
  @override
  Widget build(BuildContext context) => SimpleServiceScreen(
        titleAr: 'المشاوير',
        titleEn: 'Rides',
        table: 'rides',
        noteAr: 'تجريبي: الطلب يُسجَّل فقط والسعر بالاتفاق.',
        noteEn: 'Demo: ride requests are recorded only.',
        fields: const [
          FieldDef('ride_type', 'نوع المركبة', 'Vehicle', options: [
            ['car', 'ملاكي', 'Car'],
            ['motorcycle', 'موتوسيكل', 'Motorcycle'],
            ['pickup_truck', 'ربع نقل', 'Pickup truck'],
            ['jumbo_truck', 'جامبو', 'Jumbo truck'],
          ]),
          FieldDef('pickup', 'نقطة الانطلاق', 'Pickup'),
          FieldDef('dropoff', 'الوجهة', 'Dropoff'),
          FieldDef('agreed_price', 'السعر المتفق عليه', 'Agreed price', number: true),
        ],
        titleOf: (r) => '${r['pickup']} → ${r['dropoff']}',
        subtitleOf: (r) => '${r['agreed_price']} ${t('ج.م', 'EGP')} (${r['status']})',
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
        noteEn: 'Demo: bills are recorded only.',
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
        noteAr: 'تجريبي: الطلب مسودة داخل التطبيق فقط.',
        noteEn: 'Demo: requests are drafts only.',
        fields: const [
          FieldDef('service_type', 'نوع الخدمة', 'Service', options: [
            ['civil_record', 'أحوال مدنية', 'Civil records'],
            ['traffic', 'مرور', 'Traffic'],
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
  List> _venues = [];
  List> _bookings = [];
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
        _venues = List>.from(v);
        _bookings = List>.from(b);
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
      if (mounted) snack(context, t('تم إرسال طلب الحجز', 'Booking sent'));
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
  List> _rows = [];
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
        _rows = List>.from(rows);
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
                            if (st == 'pending')
                              Row(
                                children: [
                                  FilledButton(onPressed: () => _review('${c['id']}', true), child: Text(t('موافقة', 'Approve'))),
                                  const SizedBox(width: 8),
                                  OutlinedButton(onPressed: () => _review('${c['id']}', false), child: Text(t('رفض', 'Reject'))),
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
    final uid = currentUid;
    if (uid == null) return const SizedBox.shrink();
    return StreamBuilder<List>>(
      stream: sb.from('notifications').stream(primaryKey: ['id']).eq('user_id', uid),
      builder: (_, snap) {
        final n = (snap.data ?? []).where((
