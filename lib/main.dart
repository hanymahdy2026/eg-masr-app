import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String kSupabaseUrl = 'https://bdbdimphbrsezftindck.supabase.co';
const String kSupabaseAnonKey = 'sb_publishable_Zik6vfMWUdxgdws1wrshjg_GeiJiqcq';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: kSupabaseUrl,
    anonKey: kSupabaseAnonKey,
  );
  runApp(const EgMasrCompleteApp());
}

class EgMasrCompleteApp extends StatelessWidget {
  const EgMasrCompleteApp({super.key});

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
  static const Color green = Color(0xFF006A4E);
  int _tab = 0;

  final String _userName = 'هاني مهدي';
  final String _userPhone = '01012055498';
  late String _barcode;
  double _balance = 1250.00;
  String? _pinHash;

  final ImagePicker _picker = ImagePicker();
  XFile? _pickedMedia;
  String _postMediaType = 'text';
  final List> _posts = [];

  final List> _venues = [
    {
      'category': 'hotel',
      'category_ar': 'فندق',
      'name': 'فندق النيل الذهبي',
      'offer': 'عرض خاص: خصم 20% وإفطار مجاني',
      'details': 'غرفة مزدوجة بإطلالة مباشرة، واي فاي مجاني، تسجيل دخول مرن.',
      'price_hint': '1450 ج.م / الليلة',
    },
    {
      'category': 'restaurant',
      'category_ar': 'مطعم',
      'name': 'مطعم الشرق الأصيل',
      'offer': 'عرض عائلي: صينية مشويات + مشروبات',
      'details': 'جلسات عائلية وحجز طاولة مسبق بدون انتظار.',
      'price_hint': '680 ج.م / للفردين',
    },
    {
      'category': 'cafe',
      'category_ar': 'كافيه',
      'name': 'كافيه العاشر الكلاسيك',
      'offer': 'عرض صباحي: 2 قهوة مختصة + مخبوزات',
      'details': 'مكان هادئ للعمل والاجتماعات مع إمكانية حجز ركن خاص.',
      'price_hint': '220 ج.م / للعرض',
    },
  ];
  final List> _bookings = [];

  final List> _paymentMethods = [];
  String _rideType = 'motorcycle';
  final List> _rides = [];

  String _serviceKind = 'bill';
  String _serviceName = 'إنترنت';
  final List> _serviceRequests = [];

  bool _captainOnline = false;
  String _captainVehicle = 'car';

  final List> _busRoutes = [];
  String? _selectedRouteId;
  final List> _busStations = [];
  final List> _busSubscribers = [];
  final List<String> _busAlerts = [];

  @override
  void initState() {
    super.initState();
    _barcode = _genBarcode(_userPhone);
    _loadAll();
  }

  String _genBarcode(String phone) {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    final rnd = Random.secure().nextInt(900000) + 100000;
    return 'EGM-$clean-$rnd';
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: green),
    );
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadWallet(),
      _loadPosts(),
      _loadBookings(),
      _loadPaymentMethods(),
      _loadRides(),
      _loadServiceRequests(),
      _loadBusRoutes(),
    ]);
  }

  Future<void> _loadWallet() async {
    try {
      final db = Supabase.instance.client;
      var w = await db.from('wallets').select().eq('user_phone', _userPhone).maybeSingle();
      if (w == null) {
        w = await db
            .from('wallets')
            .insert({'user_phone': _userPhone, 'balance': _balance, 'account_barcode': _barcode})
            .select()
            .single();
      }
      if (!mounted) return;
      setState(() {
        _balance = double.tryParse(w!['balance'].toString()) ?? _balance;
        _barcode = w['account_barcode']?.toString() ?? _barcode;
        _pinHash = w['pin_hash']?.toString();
      });
    } catch (_) {}
  }

  Future<void> _pickMedia() async {
    try {
      if (_postMediaType == 'image') {
        final f = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
        if (f != null && mounted) setState(() => _pickedMedia = f);
      } else if (_postMediaType == 'video') {
        final f = await _picker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(minutes: 3),
        );
        if (f != null && mounted) setState(() => _pickedMedia = f);
      }
    } catch (e) {
      _snack('تعذر اختيار الملف: $e');
    }
  }

  Future<void> _publishPost(String text) async {
    final clean = text.trim();
    if (clean.isEmpty && _pickedMedia == null) {
      _snack('اكتب نصاً أو اختر صورة أو فيديو');
      return;
    }

    String? mediaUrl;
    if (_pickedMedia != null) {
      try {
        final bytes = await _pickedMedia!.readAsBytes();
        final ext = _pickedMedia!.name.split('.').last.toLowerCase();
        final path = 'feed/${DateTime.now().millisecondsSinceEpoch}.$ext';
        final mime = _postMediaType == 'video' ? 'video/$ext' : 'image/$ext';
        await Supabase.instance.client.storage.from('media').uploadBinary(
              path,
              bytes,
              fileOptions: FileOptions(contentType: mime, upsert: true),
            );
        mediaUrl = Supabase.instance.client.storage.from('media').getPublicUrl(path);
      } catch (e) {
        _snack('فشل رفع الملف على Storage: $e');
        return;
      }
    }

    try {
      final row = await Supabase.instance.client
          .from('posts')
          .insert({
            'author_phone': _userPhone,
            'author_name': _userName,
            'media_type': _postMediaType,
            'content': clean.isEmpty ? 'منشور وسائط' : clean,
            'media_url': mediaUrl,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _posts.insert(0, row);
        _pickedMedia = null;
      });
      _snack('تم نشر المنشور بنجاح');
    } catch (e) {
      _snack('تعذر نشر المنشور: $e');
    }
  }

  Future<void> _loadPosts() async {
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
    } catch (_) {}
  }

  Future<void> _loadBookings() async {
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
    } catch (_) {}
  }

  void _openVenuePreview(Map<String, dynamic> venue) {
    final dateCtrl = TextEditingController(text: '2026-12-22');
    final guestsCtrl = TextEditingController(text: '2');
    final notesCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('معاينة ${venue['category_ar']}: ${venue['name']}'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(venue['offer'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold, color: green)),
                const SizedBox(height: 6),
                Text(venue['details'].toString()),
                const SizedBox(height: 4),
                Text('التسعير التقريبي: ${venue['price_hint']}'),
                const SizedBox(height: 10),
                TextField(
                  controller: dateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'تاريخ الحجز',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: guestsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'عدد الأفراد / الغرف',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظات إضافية',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
              onPressed: () async {
                final guests = int.tryParse(guestsCtrl.text.trim()) ?? 1;
                try {
                  final row = await Supabase.instance.client
                      .from('bookings')
                      .insert({
                        'user_phone': _userPhone,
                        'category': venue['category'],
                        'venue_name': venue['name'],
                        'booking_date': dateCtrl.text.trim(),
                        'guests_count': guests,
                        'notes': notesCtrl.text.trim(),
                        'status': 'confirmed',
                      })
                      .select()
                      .single();
                  if (mounted) {
                    setState(() => _bookings.insert(0, row));
                    _snack('تم تأكيد حجز ${venue['name']} وحفظه');
                  }
                } catch (e) {
                  _snack('تعذر إتمام الحجز: $e');
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('تأكيد الحجز'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _loadPaymentMethods() async {
    try {
      final rows = await Supabase.instance.client
          .from('payment_methods')
          .select()
          .eq('user_phone', _userPhone)
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _paymentMethods
          ..clear()
          ..addAll(List>.from(rows));
      });
    } catch (_) {}
  }

  Future<void> _addPaymentMethod({
    required String kind,
    required String provider,
    required String label,
    String? last4,
  }) async {
    try {
      final row = await Supabase.instance.client
          .from('payment_methods')
          .insert({
            'user_phone': _userPhone,
            'method_kind': kind,
            'provider_name': provider,
            'account_label': label,
            'last4': last4,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() => _paymentMethods.insert(0, row));
      _snack('تم ربط $provider');
    } catch (e) {
      _snack('تعذر ربط وسيلة الدفع: $e');
    }
  }

  Future<void> _deletePaymentMethod(String id) async {
    try {
      await Supabase.instance.client.from('payment_methods').delete().eq('id', id);
      if (!mounted) return;
      setState(() => _paymentMethods.removeWhere((m) => m['id']?.toString() == id));
      _snack('تم حذف وسيلة الدفع');
    } catch (_) {}
  }

  Future<void> _loadRides() async {
    try {
      final rows = await Supabase.instance.client
          .from('rides')
          .select()
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _rides
          ..clear()
          ..addAll(List>.from(rows));
      });
    } catch (_) {}
  }

  Future<void> _requestRide(String pickup, String dropoff) async {
    if (pickup.trim().isEmpty || dropoff.trim().isEmpty) {
      _snack('أدخل نقطة الانطلاق والوجهة');
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('rides')
          .insert({
            'rider_phone': _userPhone,
            'ride_type': _rideType,
            'pickup_location': pickup.trim(),
            'dropoff_location': dropoff.trim(),
            'status': 'searching',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() => _rides.insert(0, row));
      _snack('تم طلب مشوار (${_rideLabel(_rideType)})');
    } catch (e) {
      _snack('تعذر طلب المشوار: $e');
    }
  }

  Future<void> _updateRideStatus(String rideId, String status) async {
    try {
      await Supabase.instance.client
          .from('rides')
          .update({'captain_phone': _userPhone, 'status': status})
          .eq('id', rideId);
      await _loadRides();
      _snack('تم تحديث حالة المشوار: $status');
    } catch (e) {
      _snack('تعذر تحديث الحالة: $e');
    }
  }

  String _rideLabel(String type) {
    switch (type) {
      case 'motorcycle':
        return 'موتسيكل';
      case 'car':
        return 'ملاكي';
      case 'quarter_truck':
        return 'ربع نقل';
      case 'jumbo':
        return 'جامبو';
      default:
        return type;
    }
  }

  Future<void> _loadServiceRequests() async {
    try {
      final rows = await Supabase.instance.client
          .from('service_requests')
          .select()
          .eq('user_phone', _userPhone)
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _serviceRequests
          ..clear()
          ..addAll(List>.from(rows));
      });
    } catch (_) {}
  }

  Future<void> _submitServiceRequest({
    required String refNumber,
    String? officeOrProvider,
    String? appointmentDate,
    double amount = 0,
  }) async {
    if (refNumber.trim().isEmpty) {
      _snack('أدخل رقم الاشتراك / العداد أو الرقم القومي');
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('service_requests')
          .insert({
            'user_phone': _userPhone,
            'group_kind': _serviceKind,
            'service_name': _serviceName,
            'subscriber_or_national_id': refNumber.trim(),
            'office_or_provider': officeOrProvider?.trim(),
            'appointment_date': appointmentDate?.trim(),
            'amount': amount,
            'status': 'submitted',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() => _serviceRequests.insert(0, row));
      _snack('تم تسجيل طلب $_serviceName');
    } catch (e) {
      _snack('تعذر تسجيل الطلب: $e');
    }
  }

  Future<void> _loadBusRoutes() async {
    try {
      final routes = await Supabase.instance.client
          .from('bus_routes')
          .select()
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _busRoutes
          ..clear()
          ..addAll(List>.from(routes));
        if (_selectedRouteId == null && _busRoutes.isNotEmpty) {
          _selectedRouteId = _busRoutes.first['id']?.toString();
        }
      });
      if (_selectedRouteId != null) {
        await _loadBusDetails(_selectedRouteId!);
      }
    } catch (_) {}
  }

  Future<void> _addBusRoute({
    required String busNumber,
    required String orgName,
    required String origin,
    required String destination,
  }) async {
    if (busNumber.trim().isEmpty || orgName.trim().isEmpty) {
      _snack('أدخل رقم الباص واسم الجهة');
      return;
    }
    try {
      final created = await Supabase.instance.client
          .from('bus_routes')
          .insert({
            'bus_number': busNumber.trim(),
            'org_name': orgName.trim(),
            'origin': origin.trim().isEmpty ? 'نقطة الانطلاق' : origin.trim(),
            'destination': destination.trim().isEmpty ? 'نقطة الوصول' : destination.trim(),
          })
          .select()
          .single();
      final newId = created['id']?.toString();
      if (newId != null) {
        await Supabase.instance.client.from('bus_route_stations').insert([
          {'route_id': newId, 'station_name': 'المحطة 1', 'scheduled_time_label': '07:30 ص', 'stop_order': 1},
          {'route_id': newId, 'station_name': 'المحطة 2', 'scheduled_time_label': '07:50 ص', 'stop_order': 2},
        ]);
      }
      if (!mounted) return;
      setState(() => _selectedRouteId = newId);
      await _loadBusRoutes();
      _snack('تم إضافة الباص رقم ${busNumber.trim()}');
    } catch (e) {
      _snack('تعذر إضافة الباص: $e');
    }
  }

  Future<void> _loadBusDetails(String routeId) async {
    try {
      final stations = await Supabase.instance.client
          .from('bus_route_stations')
          .select()
          .eq('route_id', routeId)
          .order('stop_order', ascending: true);
      final subs = await Supabase.instance.client
          .from('bus_subscribers')
          .select()
          .eq('route_id', routeId)
          .order('stop_order', ascending: true);
      final notifs = await Supabase.instance.client
          .from('bus_tracking_notifications')
          .select()
          .eq('route_id', routeId)
          .order('event_timestamp', ascending: false);

      if (!mounted) return;
      setState(() {
        _busStations
          ..clear()
          ..addAll(List>.from(stations));
        _busSubscribers
          ..clear()
          ..addAll(List>.from(subs));
        _busAlerts
          ..clear()
          ..addAll(notifs.map((n) => n['notification_text']?.toString() ?? ''));
      });
    } catch (_) {}
  }

  Future<void> _addSubscriber(String name, String phone, String stationName) async {
    if (_selectedRouteId == null || name.trim().isEmpty || stationName.trim().isEmpty) {
      _snack('اختر الباص وأدخل اسم المشترك ومحطته');
      return;
    }
    final route = _busRoutes.firstWhere(
      (r) => r['id']?.toString() == _selectedRouteId,
      orElse: () => {'bus_number': ''},
    );
    try {
      await Supabase.instance.client.from('bus_subscribers').insert({
        'route_id': _selectedRouteId,
        'bus_number': route['bus_number']?.toString() ?? '',
        'subscriber_name': name.trim(),
        'subscriber_phone': phone.trim(),
        'station_name': stationName.trim(),
        'stop_order': _busSubscribers.length + 1,
      });
      await _loadBusDetails(_selectedRouteId!);
      _snack('تم تسجيل المشترك ومحطته');
    } catch (e) {
      _snack('تعذر تسجيل المشترك: $e');
    }
  }

  Future<void> _markStationArrived(Map<String, dynamic> station) async {
    if (_selectedRouteId == null) return;
    final stId = station['id'];
    final stName = station['station_name']?.toString() ?? 'محطة';
    try {
      await Supabase.instance.client
          .from('bus_route_stations')
          .update({'arrived_at': DateTime.now().toIso8601String()})
          .eq('id', stId);
      await Supabase.instance.client.from('bus_tracking_notifications').insert({
        'route_id': _selectedRouteId,
        'notification_text':
            'وصول الباص إلى $stName في ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}',
      });
      await _loadBusDetails(_selectedRouteId!);
      _snack('تم تسجيل وصول الباص إلى $stName');
    } catch (e) {
      _snack('تعذر تسجيل الوصول: $e');
    }
  }

  Widget _buildFeedAndBookingsTab() {
    final ctrl = TextEditingController();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الموجز: نشر نص أو صورة أو فيديو (حتى 3 دقائق)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _postMediaType,
                  items: const [
                    DropdownMenuItem(value: 'text', child: Text('منشور نصي')),
                    DropdownMenuItem(value: 'image', child: Text('صورة من الجهاز')),
                    DropdownMenuItem(value: 'video', child: Text('فيديو من الجهاز (حتى 3 دقائق)')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _postMediaType = v;
                        _pickedMedia = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 8),
                if (_postMediaType != 'text')
                  OutlinedButton.icon(
                    onPressed: _pickMedia,
                    icon: const Icon(Icons.upload_file),
                    label: Text(
                      _pickedMedia == null ? 'اختيار ملف من الجهاز' : 'تم اختيار: ${_pickedMedia!.name}',
                    ),
                  ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  decoration: const InputDecoration(
                    hintText: 'اكتب منشورك...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
                  onPressed: () {
                    _publishPost(ctrl.text);
                    ctrl.clear();
                  },
                  child: const Text('نشر'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'معاينة وحجز الفنادق والمطاعم والكافيهات:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        ..._venues.map(
          (v) => Card(
            child: ListTile(
              leading: const Icon(Icons.storefront, color: green),
              title: Text('${v['name']} (${v['category_ar']})'),
              subtitle: Text('${v['offer']} • ${v['price_hint']}'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
                onPressed: () => _openVenuePreview(v),
                child: const Text('معاينة وحجز'),
              ),
            ),
          ),
        ),
        if (_bookings.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('حجوزاتي:', style: TextStyle(fontWeight: FontWeight.bold)),
          ..._bookings.map(
            (b) => Card(
              child: ListTile(
                title: Text('${b['venue_name']} • ${b['booking_date']}'),
                subtitle: Text('العدد: ${b['guests_count']} • الحالة: ${b['status']}'),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        ..._posts.map((p) {
          final url = p['media_url']?.toString();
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
                  if (url != null && url.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    if (p['media_type'] == 'image')
                      Image.network(
                        url,
                        height: 180,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Text(url),
                      )
                    else
                      SelectableText('رابط الملف: $url', style: const TextStyle(fontSize: 12, color: green)),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildWalletRidesAndServicesTab() {
    String walletProvider = 'فودافون كاش';
    final walletPhoneCtrl = TextEditingController();
    String cardBrand = 'visa';
    final cardNumCtrl = TextEditingController();
    final pickupCtrl = TextEditingController();
    final dropoffCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final officeCtrl = TextEditingController();
    final dateCtrl = TextEditingController(text: '2026-12-25');
    final amountCtrl = TextEditingController(text: '150');

    const billList = ['إنترنت', 'كهرباء', 'مياه', 'غاز'];
    const govList = [
      'منصة مصر الرقمية',
      'حجز الشهر العقاري',
      'المرور',
      'السجل المدني',
      'التموين',
      'التأمينات والضرائب',
    ];
    final currentServices = _serviceKind == 'bill' ? billList : govList;
    if (!currentServices.contains(_serviceName)) {
      _serviceName = currentServices.first;
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: green,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('الرصيد والباركود', style: TextStyle(color: Colors.white70)),
                Text(
                  '${_balance.toStringAsFixed(2)} ج.م',
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                SelectableText('الباركود: $_barcode', style: const TextStyle(color: Colors.white, fontSize: 12)),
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
                const Text('ربط محفظة إلكترونية أو بطاقة بنكية', style: TextStyle(fontWeight: FontWeight.bold)),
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
                        if (walletPhoneCtrl.text.trim().length >= 11) {
                          _addPaymentMethod(
                            kind: 'mobile_wallet',
                            provider: walletProvider,
                            label: walletPhoneCtrl.text.trim(),
                          );
                          walletPhoneCtrl.clear();
                        }
                      },
                      child: const Text('ربط المحفظة'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: cardBrand,
                  items: const [
                    DropdownMenuItem(value: 'visa', child: Text('Visa')),
                    DropdownMenuItem(value: 'mastercard', child: Text('Mastercard')),
                    DropdownMenuItem(value: 'meeza', child: Text('ميزة')),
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
                          hintText: 'رقم البطاقة البنكية',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final digits = cardNumCtrl.text.replaceAll(RegExp(r'\D'), '');
                        if (digits.length >= 4) {
                          final last4 = digits.substring(digits.length - 4);
                          _addPaymentMethod(
                            kind: 'bank_card',
                            provider: cardBrand.toUpperCase(),
                            label: '•••• $last4',
                            last4: last4,
                          );
                          cardNumCtrl.clear();
                        }
                      },
                      child: const Text('ربط البطاقة'),
                    ),
                  ],
                ),
                const Divider(),
                ..._paymentMethods.map(
                  (m) => ListTile(
                    dense: true,
                    title: Text('${m['provider_name']} - ${m['account_label']}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => _deletePaymentMethod(m['id'].toString()),
                    ),
                  ),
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
                const Text('طلب مشوار (كل نوع منفصل بدون تكرار)', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _rideType,
                  items: const [
                    DropdownMenuItem(value: 'motorcycle', child: Text('موتسيكل')),
                    DropdownMenuItem(value: 'car', child: Text('ملاكي')),
                    DropdownMenuItem(value: 'quarter_truck', child: Text('ربع نقل')),
                    DropdownMenuItem(value: 'jumbo', child: Text('جامبو')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _rideType = v);
                  },
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: pickupCtrl,
                  decoration: const InputDecoration(
                    labelText: 'من أين؟',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: dropoffCtrl,
                  decoration: const InputDecoration(
                    labelText: 'إلى أين؟',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
                  onPressed: () {
                    _requestRide(pickupCtrl.text, dropoffCtrl.text);
                    pickupCtrl.clear();
                    dropoffCtrl.clear();
                  },
                  child: Text('طلب ${_rideLabel(_rideType)}'),
                ),
                const Divider(),
                ..._rides.map(
                  (r) => ListTile(
                    dense: true,
                    title: Text(
                      '${_rideLabel(r['ride_type']?.toString() ?? '')}: ${r['pickup_location']} ← ${r['dropoff_location']}',
                    ),
                    subtitle: Text('الحالة: ${r['status']}'),
                  ),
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
                const Text(
                  'الفواتير والخدمات الحكومية (مصر الرقمية والشهر العقاري)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _serviceKind,
                  items: const [
                    DropdownMenuItem(value: 'bill', child: Text('فواتير: إنترنت / كهرباء / مياه / غاز')),
                    DropdownMenuItem(value: 'gov_service', child: Text('خدمات حكومية وحجز مواعيد')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _serviceKind = v;
                        _serviceName = v == 'bill' ? billList.first : govList.first;
                      });
                    }
                  },
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _serviceName,
                  items: currentServices
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _serviceName = v);
                  },
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: 'رقم الاشتراك / العداد أو الرقم القومي',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: officeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'فرع الشهر العقاري أو المزود (اختياري)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                if (_serviceKind == 'bill')
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'قيمة الفاتورة (ج.م)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  )
                else
                  TextField(
                    controller: dateCtrl,
                    decoration: const InputDecoration(
                      labelText: 'تاريخ الموعد',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
                  onPressed: () {
                    final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                    _submitServiceRequest(
                      refNumber: refCtrl.text,
                      officeOrProvider: officeCtrl.text,
                      appointmentDate: _serviceKind == 'gov_service' ? dateCtrl.text : null,
                      amount: _serviceKind == 'bill' ? amt : 0,
                    );
                    refCtrl.clear();
                    officeCtrl.clear();
                  },
                  child: const Text('تسجيل الفاتورة / الخدمة الحكومية'),
                ),
                const Divider(),
                ..._serviceRequests.map(
                  (sr) => ListTile(
                    dense: true,
                    title: Text('${sr['service_name']} • ${sr['subscriber_or_national_id']}'),
                    subtitle: Text(
                      'الحالة: ${sr['status']}${sr['appointment_date'] != null ? " • موعد: ${sr['appointment_date']}" : ""}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCaptainAndBusTab() {
    final busNumCtrl = TextEditingController();
    final busOrgCtrl = TextEditingController();
    final subNameCtrl = TextEditingController();
    final subPhoneCtrl = TextEditingController();
    final subStationCtrl = TextEditingController();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('بوابة الكابتن', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                SwitchListTile(
                  title: Text(_captainOnline ? 'متصل لاستقبال الطلبات' : 'غير متصل'),
                  value: _captainOnline,
                  onChanged: (v) => setState(() => _captainOnline = v),
                ),
                DropdownButtonFormField<String>(
                  value: _captainVehicle,
                  items: const [
                    DropdownMenuItem(value: 'motorcycle', child: Text('مركبة الكابتن: موتسيكل')),
                    DropdownMenuItem(value: 'car', child: Text('مركبة الكابتن: ملاكي')),
                    DropdownMenuItem(value: 'quarter_truck', child: Text('مركبة الكابتن: ربع نقل')),
                    DropdownMenuItem(value: 'jumbo', child: Text('مركبة الكابتن: جامبو')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _captainVehicle = v);
                  },
                ),
                const SizedBox(height: 8),
                ..._rides.where((r) => r['status'] != 'completed').map(
                      (r) => Card(
                        color: const Color(0xFFF4FBF8),
                        child: ListTile(
                          title: Text(
                            '${_rideLabel(r['ride_type']?.toString() ?? '')} • ${r['pickup_location']} ← ${r['dropoff_location']}',
                          ),
                          subtitle: Text('الحالة: ${r['status']}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (r['status'] == 'searching')
                                ElevatedButton(
                                  onPressed: () => _updateRideStatus(r['id'].toString(), 'accepted'),
                                  child: const Text('قبول'),
                                ),
                              if (r['status'] == 'accepted')
                                ElevatedButton(
                                  onPressed: () => _updateRideStatus(r['id'].toString(), 'in_progress'),
                                  child: const Text('بدء'),
                                ),
                              if (r['status'] == 'in_progress')
                                ElevatedButton(
                                  onPressed: () => _updateRideStatus(r['id'].toString(), 'completed'),
                                  child: const Text('إنهاء'),
                                ),
                            ],
                          ),
                        ),
                      ),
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
                const Text(
                  'تتبع الباص برقم الباص + المشتركين ومحطاتهم',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: busNumCtrl,
                  decoration: const InputDecoration(
                    labelText: 'رقم الباص (مثال: BUS-101)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: busOrgCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم الشركة أو المدرسة',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white),
                  onPressed: () {
                    _addBusRoute(
                      busNumber: busNumCtrl.text,
                      orgName: busOrgCtrl.text,
                      origin: 'محطة البداية',
                      destination: 'الوجهة النهائية',
                    );
                    busNumCtrl.clear();
                    busOrgCtrl.clear();
                  },
                  child: const Text('إضافة الباص'),
                ),
                const SizedBox(height: 10),
                if (_busRoutes.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: _selectedRouteId,
                    decoration: const InputDecoration(
                      labelText: 'اختر رقم الباص لمتابعته وحده',
                      border: OutlineInputBorder(),
                    ),
                    items: _busRoutes
                        .map(
                          (b) => DropdownMenuItem(
                            value: b['id']?.toString(),
                            child: Text('باص رقم ${b['bus_number'] ?? '-'} • ${b['org_name'] ?? ''}'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedRouteId = v);
                        _loadBusDetails(v);
                      }
                    },
                  ),
                const SizedBox(height: 10),
                const Text('المحطات:', style: TextStyle(fontWeight: FontWeight.bold)),
                ..._busStations.map(
                  (st) => ListTile(
                    dense: true,
                    title: Text('${st['station_name']} (${st['scheduled_time_label'] ?? ''})'),
                    subtitle: Text(st['arrived_at'] == null ? 'لم يصل بعد' : 'وصل: ${st['arrived_at']}'),
                    trailing: st['arrived_at'] == null
                        ? ElevatedButton(
                            onPressed: () => _markStationArrived(st),
                            child: const Text('تأكيد الوصول'),
                          )
                        : const Icon(Icons.check_circle, color: green),
                  ),
                ),
                const Divider(),
                const Text(
                  'إضافة مشترك في هذا الباص وتحديد محطته الخاصة:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: subNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم المشترك',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: subPhoneCtrl,
                  decoration: const InputDecoration(
                    labelText: 'هاتف المشترك',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: subStationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم المحطة الخاصة بالمشترك',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                ElevatedButton(
                  onPressed: () {
                    _addSubscriber(subNameCtrl.text, subPhoneCtrl.text, subStationCtrl.text);
                    subNameCtrl.clear();
                    subPhoneCtrl.clear();
                    subStationCtrl.clear();
                  },
                  child: const Text('إضافة المشترك'),
                ),
                const SizedBox(height: 8),
                const Text('المشتركون المسجلون في الباص:', style: TextStyle(fontWeight: FontWeight.bold)),
                ..._busSubscribers.map(
                  (s) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.person_pin_circle, color: green),
                    title: Text('${s['subscriber_name']}'),
                    subtitle: Text(
                      'محطته الخاصة: ${s['station_name']} • هاتف: ${s['subscriber_phone'] ?? '-'}',
                    ),
                  ),
                ),
                if (_busAlerts.isNotEmpty) ...[
                  const Divider(),
                  const Text('إشعارات المحطات:', style: TextStyle(fontWeight: FontWeight.bold)),
                  ..._busAlerts.map((a) => Text('• $a', style: const TextStyle(fontSize: 12))),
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
    final pages = [_buildFeedAndBookingsTab(), _buildWalletRidesAndServicesTab(), _buildCaptainAndBusTab()];
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: green,
          foregroundColor: Colors.white,
        ),
        body: pages[_tab],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _tab,
          selectedItemColor: green,
          onTap: (i) => setState(() => _tab = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.dynamic_feed), label: 'الموجز والحجز'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة والخدمات'),
            BottomNavigationBarItem(icon: Icon(Icons.directions_bus), label: 'الكابتن والباص'),
          ],
        ),
      ),
    );
  }
}
