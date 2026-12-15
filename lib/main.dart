import 'dart:convert';
import 'dart:math';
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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF006A4E)),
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
  static const Color _green = Color(0xFF006A4E);

  String _lang = 'ar';
  bool get _isAr => _lang == 'ar';
  String _t(String ar, String en) => _isAr ? ar : en;

  int _tab = 0;
  DateTime? _lastSync;

  final String _userName = 'Hany Mahdy';
  final String _userPhone = '01012055498';
  late String _barcode;
  String? _walletId;
  double _balance = 1250.00;
  String? _pinHash;

  final TextEditingController _postTextCtrl = TextEditingController();
  final TextEditingController _postMediaUrlCtrl = TextEditingController();
  String _postMediaType = 'text';
  String _postFilter = 'all';
  final List> _posts = [];
  final Set<String> _likedPostIds = {};

  final List> _venues = [
    {
      'category': 'hotel',
      'name_ar': 'فندق النيل الذهبي',
      'name_en': 'Golden Nile Hotel',
      'offer_ar': 'خصم 20% وإفطار مجاني',
      'offer_en': '20% off + free breakfast',
      'details_ar': 'غرفة مزدوجة بإطلالة مباشرة وواي فاي مجاني.',
      'details_en': 'Double room with direct view and free Wi-Fi.',
      'price_ar': '1450 ج.م / الليلة',
      'price_en': '1450 EGP / night',
      'rate_amount': 1450.0,
    },
    {
      'category': 'restaurant',
      'name_ar': 'مطعم الشرق الأصيل',
      'name_en': 'Al Sharq Restaurant',
      'offer_ar': 'عرض عائلي: صينية مشويات + مشروبات',
      'offer_en': 'Family deal: mixed grill + drinks',
      'details_ar': 'جلسات عائلية وحجز طاولة مسبق.',
      'details_en': 'Family seating and advance table booking.',
      'price_ar': '680 ج.م / للفردين',
      'price_en': '680 EGP / 2 guests',
      'rate_amount': 680.0,
    },
    {
      'category': 'cafe',
      'name_ar': 'كافيه العاشر الكلاسيك',
      'name_en': '10th Classic Cafe',
      'offer_ar': 'عرض صباحي: 2 قهوة مختصة + مخبوزات',
      'offer_en': 'Morning deal: 2 specialty coffees + pastry',
      'details_ar': 'مكان هادئ للعمل وحجز ركن خاص.',
      'details_en': 'Quiet workspace with private corner booking.',
      'price_ar': '220 ج.م / للعرض',
      'price_en': '220 EGP / deal',
      'rate_amount': 220.0,
    },
  ];
  final List> _bookings = [];

  String _walletProvider = 'Vodafone Cash';
  final TextEditingController _walletPhoneCtrl = TextEditingController();
  String _cardBrand = 'visa';
  final TextEditingController _cardNumCtrl = TextEditingController();
  final TextEditingController _topupAmountCtrl = TextEditingController(text: '250');
  String _selectedPaySource = 'wallet_balance';
  final List> _paymentMethods = [];
  final List> _transactions = [];

  String _rideType = 'motorcycle';
  final TextEditingController _pickupCtrl = TextEditingController();
  final TextEditingController _dropoffCtrl = TextEditingController();
  final TextEditingController _distanceKmCtrl = TextEditingController(text: '10');
  final List> _rides = [];

  String _serviceKind = 'bill';
  String _serviceName = 'Internet';
  final TextEditingController _refCtrl = TextEditingController();
  final TextEditingController _officeCtrl = TextEditingController();
  final TextEditingController _dateCtrl = TextEditingController(text: '2026-12-25');
  final TextEditingController _amountCtrl = TextEditingController(text: '150');
  final List> _serviceRequests = [];

  bool _captainOnline = false;
  String _captainVehicle = 'car';
  double _captainEarnings = 0.0;

  final TextEditingController _busNumCtrl = TextEditingController();
  final TextEditingController _busOrgCtrl = TextEditingController();
  final TextEditingController _subNameCtrl = TextEditingController();
  final TextEditingController _subPhoneCtrl = TextEditingController();
  final TextEditingController _subStationCtrl = TextEditingController();

  final List> _busRoutes = [];
  String? _selectedRouteId;
  final List> _busStations = [];
  final List> _busSubscribers = [];
  final List<String> _busAlerts = [];

  @override
  void initState() {
    super.initState();
    _barcode = _genBarcode(_userPhone);
    _pinHash = _encodePin('1234');
    _syncAll();
  }

  @override
  void dispose() {
    _postTextCtrl.dispose();
    _postMediaUrlCtrl.dispose();
    _walletPhoneCtrl.dispose();
    _cardNumCtrl.dispose();
    _topupAmountCtrl.dispose();
    _pickupCtrl.dispose();
    _dropoffCtrl.dispose();
    _distanceKmCtrl.dispose();
    _refCtrl.dispose();
    _officeCtrl.dispose();
    _dateCtrl.dispose();
    _amountCtrl.dispose();
    _busNumCtrl.dispose();
    _busOrgCtrl.dispose();
    _subNameCtrl.dispose();
    _subPhoneCtrl.dispose();
    _subStationCtrl.dispose();
    super.dispose();
  }

  List> _toMapList(dynamic raw) {
    if (raw is! List) return [];
    return raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  String _genBarcode(String phone) {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    final rnd = Random.secure().nextInt(900000) + 100000;
    return 'EGM-$clean-$rnd';
  }

  String _encodePin(String pin) => base64Encode(utf8.encode(pin.trim()));

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: _green),
    );
  }

  double _estimateFare(String type, double km) {
    final safeKm = km <= 0 ? 5.0 : km;
    switch (type) {
      case 'motorcycle':
        return 15.0 + (safeKm * 3.5);
      case 'car':
        return 25.0 + (safeKm * 6.0);
      case 'quarter_truck':
        return 80.0 + (safeKm * 12.0);
      case 'jumbo':
        return 180.0 + (safeKm * 22.0);
      default:
        return 20.0 + (safeKm * 5.0);
    }
  }

  String _rideLabel(String type) {
    switch (type) {
      case 'motorcycle':
        return _t('موتسيكل', 'Motorcycle');
      case 'car':
        return _t('ملاكي', 'Car');
      case 'quarter_truck':
        return _t('ربع نقل', 'Quarter Truck');
      case 'jumbo':
        return _t('جامبو', 'Jumbo Truck');
      default:
        return type;
    }
  }

  String _serviceLabel(String key) {
    switch (key) {
      case 'Internet':
        return _t('إنترنت', 'Internet');
      case 'Electricity':
        return _t('كهرباء', 'Electricity');
      case 'Water':
        return _t('مياه', 'Water');
      case 'Gas':
        return _t('غاز', 'Gas');
      case 'Digital Egypt':
        return _t('منصة مصر الرقمية', 'Digital Egypt Platform');
      case 'Real Estate Publicity':
        return _t('حجز الشهر العقاري', 'Real Estate Publicity');
      case 'Traffic':
        return _t('المرور', 'Traffic Services');
      case 'Civil Registry':
        return _t('السجل المدني', 'Civil Registry');
      case 'Supply Card':
        return _t('التموين', 'Supply Card');
      case 'Taxes & Insurance':
        return _t('التأمينات والضرائب', 'Taxes & Social Insurance');
      default:
        return key;
    }
  }

  Future<void> _syncAll() async {
    await Future.wait([
      _loadWalletAndTx(),
      _loadPosts(),
      _loadBookings(),
      _loadPaymentMethods(),
      _loadRides(),
      _loadServiceRequests(),
      _loadBusRoutes(),
    ]);
    if (!mounted) return;
    setState(() => _lastSync = DateTime.now());
  }

  Future<void> _loadWalletAndTx() async {
    try {
      final db = Supabase.instance.client;
      var w = await db.from('wallets').select().eq('user_phone', _userPhone).maybeSingle();
      if (w == null) {
        w = await db
            .from('wallets')
            .insert({
              'user_phone': _userPhone,
              'balance': _balance,
              'account_barcode': _barcode,
              'pin_hash': _pinHash,
            })
            .select()
            .single();
      }
      final wId = w['id']?.toString();
      List> txRows = [];
      if (wId != null) {
        final rawTx = await db
            .from('wallet_transactions')
            .select()
            .eq('wallet_id', wId)
            .order('created_at', ascending: false);
        txRows = _toMapList(rawTx);
      }
      if (!mounted) return;
      setState(() {
        _walletId = wId;
        _balance = double.tryParse(w!['balance'].toString()) ?? _balance;
        _barcode = w['account_barcode']?.toString() ?? _barcode;
        _pinHash = w['pin_hash']?.toString() ?? _pinHash;
        _transactions
          ..clear()
          ..addAll(txRows);
      });
    } catch (_) {}
  }

  Future<void> _recordWalletTx({
    required String txType,
    required double amount,
    required String note,
    bool deductFromBalance = false,
  }) async {
    if (amount <= 0) return;
    final newBal = deductFromBalance ? (_balance - amount) : (_balance + amount);
    if (deductFromBalance && newBal < 0) {
      throw Exception(_t('رصيد المحفظة غير كافٍ', 'Insufficient wallet balance'));
    }
    final db = Supabase.instance.client;
    if (_walletId != null) {
      await db.from('wallets').update({'balance': newBal}).eq('id', _walletId!);
      final tx = await db
          .from('wallet_transactions')
          .insert({
            'wallet_id': _walletId,
            'type': txType,
            'amount': amount,
            'note': note,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _balance = newBal;
        _transactions.insert(0, Map<String, dynamic>.from(tx));
      });
    } else if (mounted) {
      setState(() {
        _balance = newBal;
        _transactions.insert(0, {
          'type': txType,
          'amount': amount,
          'note': note,
          'created_at': DateTime.now().toIso8601String(),
        });
      });
    }
  }

  Future<void> _topupWallet() async {
    final amt = double.tryParse(_topupAmountCtrl.text.trim()) ?? 0;
    if (amt <= 0) {
      _snack(_t('أدخل مبلغ شحن صحيح', 'Enter a valid top-up amount'));
      return;
    }
    try {
      await _recordWalletTx(
        txType: 'deposit',
        amount: amt,
        note: '${_t("شحن محفظة", "Wallet top-up")} ($amt)',
      );
      _snack(_t('تم شحن المحفظة بنجاح', 'Wallet topped up'));
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _publishPost() async {
    final txt = _postTextCtrl.text.trim();
    final url = _postMediaUrlCtrl.text.trim();
    if (txt.isEmpty && url.isEmpty) {
      _snack(_t('اكتب نصاً أو أدخل رابط وسائط', 'Write text or enter a media URL'));
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('posts')
          .insert({
            'author_phone': _userPhone,
            'author_name': _userName,
            'media_type': _postMediaType,
            'content': txt.isEmpty ? _t('منشور وسائط', 'Media Post') : txt,
            'media_url': url.isEmpty ? null : url,
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _posts.insert(0, Map<String, dynamic>.from(row));
        _postTextCtrl.clear();
        _postMediaUrlCtrl.clear();
      });
      _snack(_t('تم نشر المنشور', 'Post published'));
    } catch (e) {
      _snack('${_t("خطأ في النشر", "Publish error")}: $e');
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
          ..addAll(_toMapList(rows));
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
          ..addAll(_toMapList(rows));
      });
    } catch (_) {}
  }

  void _openVenueDialog(Map<String, dynamic> venue) {
    final dateCtrl = TextEditingController(text: '2026-12-22');
    final guestsCtrl = TextEditingController(text: '2');
    final ratingCtrl = TextEditingController(text: '5');
    final notesCtrl = TextEditingController();
    final venueName = _t(venue['name_ar'].toString(), venue['name_en'].toString());
    final rateAmt = (venue['rate_amount'] as double?) ?? 250.0;

    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text('${_t("معاينة وحجز", "Preview & Book")}: $venueName'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _t(venue['offer_ar'].toString(), venue['offer_en'].toString()),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _green),
                ),
                const SizedBox(height: 6),
                Text(_t(venue['details_ar'].toString(), venue['details_en'].toString())),
                const SizedBox(height: 4),
                Text('${_t("السعر التقريبي", "Approx. price")}: ${_t(venue["price_ar"].toString(), venue["price_en"].toString())}'),
                const SizedBox(height: 10),
                TextField(
                  controller: dateCtrl,
                  decoration: InputDecoration(
                    labelText: _t('تاريخ الحجز', 'Booking Date'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: guestsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _t('عدد الأفراد / الغرف', 'Guests / Rooms'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ratingCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _t('تقييم متوقع (1 - 5)', 'Rating (1 - 5)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: InputDecoration(
                    labelText: _t('ملاحظات أو مراجعة', 'Notes or Review'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_t('إغلاق', 'Close'))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
              onPressed: () async {
                final guests = int.tryParse(guestsCtrl.text.trim()) ?? 1;
                final stars = (int.tryParse(ratingCtrl.text.trim()) ?? 5).clamp(1, 5);
                final noteText = '${notesCtrl.text.trim()} | ★$stars';
                try {
                  if (_selectedPaySource == 'wallet_balance') {
                    await _recordWalletTx(
                      txType: 'delivery_payment',
                      amount: rateAmt,
                      note: '${_t("حجز", "Booking")}: $venueName',
                      deductFromBalance: true,
                    );
                  }
                  final row = await Supabase.instance.client
                      .from('bookings')
                      .insert({
                        'user_phone': _userPhone,
                        'category': venue['category'],
                        'venue_name': venueName,
                        'booking_date': dateCtrl.text.trim(),
                        'guests_count': guests,
                        'notes': noteText,
                        'status': 'confirmed',
                      })
                      .select()
                      .single();
                  if (mounted) {
                    setState(() => _bookings.insert(0, Map<String, dynamic>.from(row)));
                    _snack('${_t("تم تأكيد حجز", "Booking confirmed")}: $venueName');
                  }
                } catch (e) {
                  _snack('$e');
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(_t('تأكيد الحجز', 'Confirm Booking')),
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
          ..addAll(_toMapList(rows));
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
      setState(() => _paymentMethods.insert(0, Map<String, dynamic>.from(row)));
      _snack('${_t("تم ربط", "Linked")} $provider');
    } catch (e) {
      _snack('${_t("تعذر الربط", "Link error")}: $e');
    }
  }

  Future<void> _deletePaymentMethod(String id) async {
    try {
      await Supabase.instance.client.from('payment_methods').delete().eq('id', id);
      if (!mounted) return;
      setState(() {
        _paymentMethods.removeWhere((m) => m['id']?.toString() == id);
        if (_selectedPaySource == id) _selectedPaySource = 'wallet_balance';
      });
      _snack(_t('تم الحذف', 'Deleted'));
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
          ..addAll(_toMapList(rows));
      });
    } catch (_) {}
  }

  Future<void> _requestRide() async {
    final pickup = _pickupCtrl.text.trim();
    final dropoff = _dropoffCtrl.text.trim();
    final km = double.tryParse(_distanceKmCtrl.text.trim()) ?? 10.0;
    final fare = _estimateFare(_rideType, km);
    if (pickup.isEmpty || dropoff.isEmpty) {
      _snack(_t('أدخل نقطة الانطلاق والوجهة', 'Enter pickup and dropoff locations'));
      return;
    }
    try {
      final row = await Supabase.instance.client
          .from('rides')
          .insert({
            'rider_phone': _userPhone,
            'ride_type': _rideType,
            'pickup_location': pickup,
            'dropoff_location': dropoff,
            'status': 'searching',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _rides.insert(0, {...Map<String, dynamic>.from(row), 'estimated_fare': fare});
        _pickupCtrl.clear();
        _dropoffCtrl.clear();
      });
      _snack('${_t("تم طلب مشوار", "Ride requested")}: ${_rideLabel(_rideType)} (${fare.toStringAsFixed(0)} ${_t("ج.م", "EGP")})');
    } catch (e) {
      _snack('${_t("تعذر طلب المشوار", "Ride error")}: $e');
    }
  }

  Future<void> _updateRideStatus(Map<String, dynamic> ride, String status) async {
    final rideId = ride['id']?.toString();
    if (rideId == null) return;
    final km = double.tryParse(_distanceKmCtrl.text.trim()) ?? 10.0;
    final fare = (ride['estimated_fare'] as double?) ?? _estimateFare(ride['ride_type']?.toString() ?? 'car', km);
    try {
      await Supabase.instance.client
          .from('rides')
          .update({'captain_phone': _userPhone, 'status': status})
          .eq('id', rideId);
      if (status == 'completed' && mounted) {
        setState(() => _captainEarnings += fare);
      }
      await _loadRides();
      _snack('${_t("الحالة", "Status")}: $status');
    } catch (e) {
      _snack('${_t("تعذر التحديث", "Update error")}: $e');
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
          ..addAll(_toMapList(rows));
      });
    } catch (_) {}
  }

  Future<void> _submitServiceRequest() async {
    final ref = _refCtrl.text.trim();
    if (ref.isEmpty) {
      _snack(_t('أدخل رقم الاشتراك أو الرقم القومي', 'Enter subscriber/meter number or national ID'));
      return;
    }
    final amt = _serviceKind == 'bill' ? (double.tryParse(_amountCtrl.text.trim()) ?? 0) : 0.0;
    try {
      if (_selectedPaySource == 'wallet_balance' && amt > 0) {
        await _recordWalletTx(
          txType: 'delivery_payment',
          amount: amt,
          note: '${_t("سداد", "Pay")}: ${_serviceLabel(_serviceName)} ($ref)',
          deductFromBalance: true,
        );
      }
      final row = await Supabase.instance.client
          .from('service_requests')
          .insert({
            'user_phone': _userPhone,
            'group_kind': _serviceKind,
            'service_name': _serviceName,
            'subscriber_or_national_id': ref,
            'office_or_provider': _officeCtrl.text.trim().isEmpty ? null : _officeCtrl.text.trim(),
            'appointment_date': _serviceKind == 'gov_service' ? _dateCtrl.text.trim() : null,
            'amount': amt,
            'status': 'submitted',
          })
          .select()
          .single();
      if (!mounted) return;
      setState(() {
        _serviceRequests.insert(0, Map<String, dynamic>.from(row));
        _refCtrl.clear();
        _officeCtrl.clear();
      });
      _snack('${_t("تم تسجيل الطلب", "Submitted")}: ${_serviceLabel(_serviceName)}');
    } catch (e) {
      _snack('$e');
    }
  }

  Future<void> _loadBusRoutes() async {
    try {
      final routes = await Supabase.instance.client
          .from('bus_routes')
          .select()
          .order('created_at', ascending: false);
      if (!mounted) return;
      final list = _toMapList(routes);
      final validIds = list.map((r) => r['id']?.toString()).whereType<String>().toList();
      String? chosen = _selectedRouteId;
      if (chosen == null || !validIds.contains(chosen)) {
        chosen = validIds.isNotEmpty ? validIds.first : null;
      }
      setState(() {
        _busRoutes
          ..clear()
          ..addAll(list);
        _selectedRouteId = chosen;
      });
      if (chosen != null) {
        await _loadBusDetails(chosen);
      }
    } catch (_) {}
  }

  Future<void> _addBusRoute() async {
    final busNum = _busNumCtrl.text.trim();
    final orgName = _busOrgCtrl.text.trim();
    if (busNum.isEmpty || orgName.isEmpty) {
      _snack(_t('أدخل رقم الباص واسم الجهة', 'Enter bus number and organization name'));
      return;
    }
    try {
      final created = await Supabase.instance.client
          .from('bus_routes')
          .insert({
            'bus_number': busNum,
            'org_name': orgName,
            'origin': _t('محطة البداية', 'Start Station'),
            'destination': _t('الوجهة النهائية', 'Final Destination'),
          })
          .select()
          .single();
      final newId = created['id']?.toString();
      if (newId != null) {
        await Supabase.instance.client.from('bus_route_stations').insert([
          {'route_id': newId, 'station_name': _t('المحطة 1', 'Station 1'), 'scheduled_time_label': '07:30 AM', 'stop_order': 1},
          {'route_id': newId, 'station_name': _t('المحطة 2', 'Station 2'), 'scheduled_time_label': '07:50 AM', 'stop_order': 2},
          {'route_id': newId, 'station_name': _t('المحطة 3', 'Station 3'), 'scheduled_time_label': '08:10 AM', 'stop_order': 3},
        ]);
      }
      if (!mounted) return;
      setState(() {
        _selectedRouteId = newId;
        _busNumCtrl.clear();
        _busOrgCtrl.clear();
      });
      await _loadBusRoutes();
      _snack('${_t("تم إضافة الباص رقم", "Added bus #")}: $busNum');
    } catch (e) {
      _snack('${_t("تعذر إضافة الباص", "Bus error")}: $e');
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
          ..addAll(_toMapList(stations));
        _busSubscribers
          ..clear()
          ..addAll(_toMapList(subs));
        _busAlerts
          ..clear()
          ..addAll(_toMapList(notifs).map((n) => n['notification_text']?.toString() ?? ''));
      });
    } catch (_) {}
  }

  Future<void> _addSubscriber() async {
    final name = _subNameCtrl.text.trim();
    final phone = _subPhoneCtrl.text.trim();
    final station = _subStationCtrl.text.trim();
    if (_selectedRouteId == null || name.isEmpty || station.isEmpty) {
      _snack(_t('اختر الباص وأدخل اسم المشترك ومحطته', 'Select a bus and enter subscriber name & station'));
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
        'subscriber_name': name,
        'subscriber_phone': phone,
        'station_name': station,
        'stop_order': _busSubscribers.length + 1,
      });
      _subNameCtrl.clear();
      _subPhoneCtrl.clear();
      _subStationCtrl.clear();
      await _loadBusDetails(_selectedRouteId!);
      _snack(_t('تم تسجيل المشترك ومحطته', 'Subscriber & station saved'));
    } catch (e) {
      _snack('${_t("تعذر التسجيل", "Subscriber error")}: $e');
    }
  }

  Future<void> _markStationArrived(Map<String, dynamic> station) async {
    if (_selectedRouteId == null) return;
    final stId = station['id'];
    final stName = station['station_name']?.toString() ?? _t('محطة', 'Station');
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final matchedSubs = _busSubscribers
        .where((s) => s['station_name']?.toString().trim().toLowerCase() == stName.trim().toLowerCase())
        .map((s) => s['subscriber_name']?.toString() ?? '')
        .where((n) => n.isNotEmpty)
        .toList();
    final subNote = matchedSubs.isEmpty
        ? ''
        : ' (${_t("تنبيه للمشتركين", "Alert for")}: ${matchedSubs.join(", ")})';

    try {
      await Supabase.instance.client
          .from('bus_route_stations')
          .update({'arrived_at': now.toIso8601String()})
          .eq('id', stId);
      await Supabase.instance.client.from('bus_tracking_notifications').insert({
        'route_id': _selectedRouteId,
        'notification_text': _t(
          'وصول الباص إلى $stName الساعة $timeStr$subNote',
          'Bus arrived at $stName at $timeStr$subNote',
        ),
      });
      await _loadBusDetails(_selectedRouteId!);
      _snack(_t('تم تأكيد الوصول إلى $stName', 'Arrived at $stName'));
    } catch (e) {
      _snack('${_t("تعذر التحديث", "Arrival error")}: $e');
    }
  }

  Widget _buildFeedAndBookings() {
    final visiblePosts = _posts.where((p) {
      if (_postFilter == 'all') return true;
      return (p['media_type']?.toString() ?? 'text') == _postFilter;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_lastSync != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '${_t("آخر مزامنة", "Last sync")}: ${_lastSync!.hour.toString().padLeft(2, '0')}:${_lastSync!.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _t('الموجز: نشر نص أو رابط صورة أو فيديو', 'Feed: Publish Text, Image URL, or Video URL'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _postMediaType,
                  items: [
                    DropdownMenuItem(value: 'text', child: Text(_t('منشور نصي', 'Text Post'))),
                    DropdownMenuItem(value: 'image', child: Text(_t('صورة', 'Image'))),
                    DropdownMenuItem(value: 'video', child: Text(_t('فيديو (حتى 3 دقائق)', 'Video (up to 3m)'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _postMediaType = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _postTextCtrl,
                  decoration: InputDecoration(
                    hintText: _t('اكتب منشورك (عربي / English)...', 'Write your post (Arabic / English)...'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _postMediaUrlCtrl,
                  decoration: InputDecoration(
                    hintText: _t('رابط الصورة أو الفيديو (اختياري)', 'Image or video URL (optional)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _publishPost,
                  child: Text(_t('نشر', 'Publish')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _t('معاينة وحجز الفنادق والمطاعم والكافيهات:', 'Preview & Book Hotels, Restaurants & Cafes:'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        ..._venues.map(
          (v) => Card(
            child: ListTile(
              leading: const Icon(Icons.storefront, color: _green),
              title: Text(_t(v['name_ar'].toString(), v['name_en'].toString())),
              subtitle: Text('${_t(v["offer_ar"].toString(), v["offer_en"].toString())} • ${_t(v["price_ar"].toString(), v["price_en"].toString())}'),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                onPressed: () => _openVenueDialog(v),
                child: Text(_t('معاينة وحجز', 'Preview & Book')),
              ),
            ),
          ),
        ),
        if (_bookings.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_t('حجوزاتي وتقييماتي:', 'My Bookings & Reviews:'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._bookings.map(
            (b) => Card(
              child: ListTile(
                title: Text('${b['venue_name']} • ${b['booking_date']}'),
                subtitle: Text('${_t("العدد", "Guests")}: ${b['guests_count']} • ${b['notes'] ?? ''}'),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _postFilter,
          decoration: InputDecoration(
            labelText: _t('تصفية منشورات الموجز', 'Filter feed posts'),
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          items: [
            DropdownMenuItem(value: 'all', child: Text(_t('الكل', 'All'))),
            DropdownMenuItem(value: 'text', child: Text(_t('نصي', 'Text'))),
            DropdownMenuItem(value: 'image', child: Text(_t('صور', 'Images'))),
            DropdownMenuItem(value: 'video', child: Text(_t('فيديو', 'Video'))),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _postFilter = v);
          },
        ),
        const SizedBox(height: 6),
        ...visiblePosts.map((p) {
          final id = p['id']?.toString() ?? p.hashCode.toString();
          final liked = _likedPostIds.contains(id);
          final url = p['media_url']?.toString();
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${p['author_name'] ?? _userName} • ${p['media_type'] ?? 'text'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(p['content']?.toString() ?? ''),
                  if (url != null && url.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    if (p['media_type'] == 'image')
                      Image.network(url, height: 180, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Text(url))
                    else
                      SelectableText('${_t("رابط الوسائط", "Media URL")}: $url', style: const TextStyle(fontSize: 12, color: _green)),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        icon: Icon(liked ? Icons.favorite : Icons.favorite_border, color: liked ? Colors.red : _green),
                        onPressed: () {
                          setState(() {
                            if (liked) {
                              _likedPostIds.remove(id);
                            } else {
                              _likedPostIds.add(id);
                            }
                          });
                        },
                      ),
                      Text(liked ? '1' : '0'),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildWalletRidesAndServices() {
    const billKeys = ['Internet', 'Electricity', 'Water', 'Gas'];
    const govKeys = [
      'Digital Egypt',
      'Real Estate Publicity',
      'Traffic',
      'Civil Registry',
      'Supply Card',
      'Taxes & Insurance',
    ];
    final currentKeys = _serviceKind == 'bill' ? billKeys : govKeys;
    if (!currentKeys.contains(_serviceName)) {
      _serviceName = currentKeys.first;
    }

    final paySources = <DropdownMenuItem<String>>[
      DropdownMenuItem(value: 'wallet_balance', child: Text(_t('رصيد المحفظة (خصم تلقائي)', 'Wallet Balance (Auto-deduct)'))),
      ..._paymentMethods.map(
        (m) => DropdownMenuItem(
          value: m['id']?.toString() ?? m['account_label'].toString(),
          child: Text('${m['provider_name']} - ${m['account_label']}'),
        ),
      ),
    ];
    final validPayIds = paySources.map((e) => e.value).toList();
    if (!validPayIds.contains(_selectedPaySource)) {
      _selectedPaySource = 'wallet_balance';
    }

    final estFare = _estimateFare(_rideType, double.tryParse(_distanceKmCtrl.text.trim()) ?? 10.0);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          color: _green,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_t('الرصيد والباركود', 'Balance & Barcode'), style: const TextStyle(color: Colors.white70)),
                Text(
                  '${_balance.toStringAsFixed(2)} ${_t("ج.م", "EGP")}',
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                SelectableText('${_t("الباركود", "Barcode")}: $_barcode', style: const TextStyle(color: Colors.white, fontSize: 12)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _topupAmountCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: _t('مبلغ شحن المحفظة', 'Top-up amount'),
                          labelStyle: const TextStyle(color: Colors.white70),
                          enabledBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white54)),
                          focusedBorder: const OutlineInputBorder(borderSide: BorderSide(color: Colors.white)),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _topupWallet,
                      child: Text(_t('شحن', 'Top-up')),
                    ),
                  ],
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
                Text(_t('وسيلة الدفع المفضلة وربط المحافظ/البطاقات', 'Preferred Payment & Linked Methods'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _selectedPaySource,
                  items: paySources,
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedPaySource = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _walletProvider,
                  items: [
                    DropdownMenuItem(value: 'Vodafone Cash', child: Text(_t('فودافون كاش', 'Vodafone Cash'))),
                    DropdownMenuItem(value: 'Etisalat Cash', child: Text(_t('اتصالات كاش', 'Etisalat Cash'))),
                    DropdownMenuItem(value: 'Orange Cash', child: Text(_t('أورانج كاش', 'Orange Cash'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _walletProvider = v);
                  },
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _walletPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          hintText: _t('رقم المحفظة', 'Wallet number'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        if (_walletPhoneCtrl.text.trim().length >= 11) {
                          _addPaymentMethod(
                            kind: 'mobile_wallet',
                            provider: _walletProvider,
                            label: _walletPhoneCtrl.text.trim(),
                          );
                          _walletPhoneCtrl.clear();
                        }
                      },
                      child: Text(_t('ربط المحفظة', 'Link Wallet')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _cardBrand,
                  items: [
                    DropdownMenuItem(value: 'visa', child: Text(_t('فيزا', 'Visa'))),
                    DropdownMenuItem(value: 'mastercard', child: Text(_t('ماستركارد', 'Mastercard'))),
                    DropdownMenuItem(value: 'meeza', child: Text(_t('ميزة', 'Meeza'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _cardBrand = v);
                  },
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cardNumCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          hintText: _t('رقم البطاقة البنكية', 'Bank card number'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        final digits = _cardNumCtrl.text.replaceAll(RegExp(r'\D'), '');
                        if (digits.length >= 4) {
                          final last4 = digits.substring(digits.length - 4);
                          _addPaymentMethod(
                            kind: 'bank_card',
                            provider: _cardBrand.toUpperCase(),
                            label: '•••• $last4',
                            last4: last4,
                          );
                          _cardNumCtrl.clear();
                        }
                      },
                      child: Text(_t('ربط البطاقة', 'Link Card')),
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
                if (_transactions.isNotEmpty) ...[
                  const Divider(),
                  Text(_t('سجل معاملات المحفظة:', 'Wallet Transactions:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ..._transactions.take(8).map(
                        (tx) => ListTile(
                          dense: true,
                          title: Text('${tx['type']} • ${tx['amount']} ${_t("ج.م", "EGP")}'),
                          subtitle: Text(tx['note']?.toString() ?? ''),
                        ),
                      ),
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
                Text(_t('طلب مشوار (كل نوع منفصل + تسعير تقديري)', 'Request Ride (Separate Types & Fare Estimate)'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _rideType,
                  items: [
                    DropdownMenuItem(value: 'motorcycle', child: Text(_t('موتسيكل', 'Motorcycle'))),
                    DropdownMenuItem(value: 'car', child: Text(_t('ملاكي', 'Car'))),
                    DropdownMenuItem(value: 'quarter_truck', child: Text(_t('ربع نقل', 'Quarter Truck'))),
                    DropdownMenuItem(value: 'jumbo', child: Text(_t('جامبو', 'Jumbo Truck'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _rideType = v);
                  },
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _pickupCtrl,
                  decoration: InputDecoration(
                    labelText: _t('من أين؟', 'Pickup location'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _dropoffCtrl,
                  decoration: InputDecoration(
                    labelText: _t('إلى أين؟', 'Dropoff location'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _distanceKmCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: _t('المسافة التقريبية (كم)', 'Approx. distance (km)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_t("التقدير", "Estimated fare")}: ${estFare.toStringAsFixed(0)} ${_t("ج.م", "EGP")}',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: _green),
                ),
                const SizedBox(height: 6),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _requestRide,
                  child: Text('${_t("طلب", "Request")} ${_rideLabel(_rideType)}'),
                ),
                const Divider(),
                ..._rides.map(
                  (r) => ListTile(
                    dense: true,
                    title: Text('${_rideLabel(r['ride_type']?.toString() ?? '')}: ${r['pickup_location']} ← ${r['dropoff_location']}'),
                    subtitle: Text('${_t("الحالة", "Status")}: ${r['status']}'),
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
                Text(
                  _t('الفواتير والخدمات الحكومية (مصر الرقمية والشهر العقاري)', 'Bills & Government Services (Digital Egypt & Real Estate)'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _serviceKind,
                  items: [
                    DropdownMenuItem(value: 'bill', child: Text(_t('فواتير: إنترنت / كهرباء / مياه / غاز', 'Bills: Internet / Electric / Water / Gas'))),
                    DropdownMenuItem(value: 'gov_service', child: Text(_t('خدمات حكومية ومواعيد', 'Government Services & Appointments'))),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _serviceKind = v;
                        _serviceName = v == 'bill' ? billKeys.first : govKeys.first;
                      });
                    }
                  },
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: _serviceName,
                  items: currentKeys.map((k) => DropdownMenuItem(value: k, child: Text(_serviceLabel(k)))).toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _serviceName = v);
                  },
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _refCtrl,
                  decoration: InputDecoration(
                    labelText: _t('رقم الاشتراك / العداد أو الرقم القومي', 'Account/Meter No. or National ID'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _officeCtrl,
                  decoration: InputDecoration(
                    labelText: _t('فرع الشهر العقاري أو المزود (اختياري)', 'Notary branch or provider (optional)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                if (_serviceKind == 'bill')
                  TextField(
                    controller: _amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _t('قيمة الفاتورة', 'Bill Amount'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  )
                else
                  TextField(
                    controller: _dateCtrl,
                    decoration: InputDecoration(
                      labelText: _t('تاريخ الموعد', 'Appointment Date'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _submitServiceRequest,
                  child: Text(_t('تسجيل الطلب', 'Submit Request')),
                ),
                const Divider(),
                ..._serviceRequests.map(
                  (sr) => ListTile(
                    dense: true,
                    title: Text('${_serviceLabel(sr['service_name']?.toString() ?? '')} • ${sr['subscriber_or_national_id']}'),
                    subtitle: Text('${_t("الحالة", "Status")}: ${sr['status']}${sr['appointment_date'] != null ? " • ${sr['appointment_date']}" : ""}'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCaptainAndBus() {
    final validRouteIds = _busRoutes.map((b) => b['id']?.toString()).whereType<String>().toList();
    final safeRouteId = validRouteIds.contains(_selectedRouteId) ? _selectedRouteId : (validRouteIds.isNotEmpty ? validRouteIds.first : null);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${_t("بوابة الكابتن", "Captain Portal")} • ${_t("أرباح اليوم", "Earnings")}: ${_captainEarnings.toStringAsFixed(0)} ${_t("ج.م", "EGP")}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                SwitchListTile(
                  title: Text(_captainOnline ? _t('متصل لاستقبال الطلبات', 'Online for Requests') : _t('غير متصل', 'Offline')),
                  value: _captainOnline,
                  onChanged: (v) => setState(() => _captainOnline = v),
                ),
                DropdownButtonFormField<String>(
                  value: _captainVehicle,
                  items: [
                    DropdownMenuItem(value: 'motorcycle', child: Text('${_t("المركبة", "Vehicle")}: ${_t("موتسيكل", "Motorcycle")}')),
                    DropdownMenuItem(value: 'car', child: Text('${_t("المركبة", "Vehicle")}: ${_t("ملاكي", "Car")}')),
                    DropdownMenuItem(value: 'quarter_truck', child: Text('${_t("المركبة", "Vehicle")}: ${_t("ربع نقل", "Quarter Truck")}')),
                    DropdownMenuItem(value: 'jumbo', child: Text('${_t("المركبة", "Vehicle")}: ${_t("جامبو", "Jumbo Truck")}')),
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
                          title: Text('${_rideLabel(r['ride_type']?.toString() ?? '')} • ${r['pickup_location']} ← ${r['dropoff_location']}'),
                          subtitle: Text('${_t("الحالة", "Status")}: ${r['status']}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (r['status'] == 'searching')
                                ElevatedButton(
                                  onPressed: () => _updateRideStatus(r, 'accepted'),
                                  child: Text(_t('قبول', 'Accept')),
                                ),
                              if (r['status'] == 'accepted')
                                ElevatedButton(
                                  onPressed: () => _updateRideStatus(r, 'in_progress'),
                                  child: Text(_t('بدء', 'Start')),
                                ),
                              if (r['status'] == 'in_progress')
                                ElevatedButton(
                                  onPressed: () => _updateRideStatus(r, 'completed'),
                                  child: Text(_t('إنهاء', 'Complete')),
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
                Text(
                  _t('تتبع الباص برقم الباص + المشتركين ومحطاتهم', 'Bus Tracking by Bus No. + Subscribers & Stations'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _busNumCtrl,
                  decoration: InputDecoration(
                    labelText: _t('رقم الباص (مثال: BUS-101)', 'Bus Number (e.g. BUS-101)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _busOrgCtrl,
                  decoration: InputDecoration(
                    labelText: _t('اسم الشركة أو المدرسة', 'Company or School Name'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white),
                  onPressed: _addBusRoute,
                  child: Text(_t('إضافة الباص', 'Add Bus')),
                ),
                const SizedBox(height: 10),
                if (safeRouteId != null)
                  DropdownButtonFormField<String>(
                    value: safeRouteId,
                    decoration: InputDecoration(
                      labelText: _t('اختر رقم الباص لمتابعته وحده', 'Select Bus Number to Track Individually'),
                      border: const OutlineInputBorder(),
                    ),
                    items: _busRoutes
                        .map((b) => DropdownMenuItem(value: b['id']?.toString(), child: Text('${_t("باص", "Bus")} #${b['bus_number'] ?? '-'} • ${b['org_name'] ?? ''}')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _selectedRouteId = v);
                        _loadBusDetails(v);
                      }
                    },
                  ),
                const SizedBox(height: 10),
                Text(_t('المحطات:', 'Stations:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                ..._busStations.map(
                  (st) => ListTile(
                    dense: true,
                    title: Text('${st['station_name']} (${st['scheduled_time_label'] ?? ''})'),
                    subtitle: Text(st['arrived_at'] == null ? _t('لم يصل بعد', 'Not arrived yet') : '${_t("وصل", "Arrived")}: ${st['arrived_at']}'),
                    trailing: st['arrived_at'] == null
                        ? ElevatedButton(onPressed: () => _markStationArrived(st), child: Text(_t('تأكيد الوصول', 'Mark Arrived')))
                        : const Icon(Icons.check_circle, color: _green),
                  ),
                ),
                const Divider(),
                Text(_t('إضافة مشترك في هذا الباص وتحديد محطته الخاصة:', 'Add Bus Subscriber & Custom Station:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                TextField(
                  controller: _subNameCtrl,
                  decoration: InputDecoration(
                    labelText: _t('اسم المشترك', 'Subscriber Name'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _subPhoneCtrl,
                  decoration: InputDecoration(
                    labelText: _t('هاتف المشترك', 'Subscriber Phone'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _subStationCtrl,
                  decoration: InputDecoration(
                    labelText: _t('محطة المشترك الخاصة', 'Subscriber Station'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                ElevatedButton(onPressed: _addSubscriber, child: Text(_t('إضافة المشترك', 'Add Subscriber'))),
                const SizedBox(height: 8),
                Text(_t('المشتركون المسجلون في الباص:', 'Subscribers on This Bus:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                ..._busSubscribers.map(
                  (s) => ListTile(
                    dense: true,
                    leading: const Icon(Icons.person_pin_circle, color: _green),
                    title: Text('${s['subscriber_name']}'),
                    subtitle: Text('${_t("محطته", "Station")}: ${s['station_name']} • ${s['subscriber_phone'] ?? '-'}'),
                  ),
                ),
                if (_busAlerts.isNotEmpty) ...[
                  const Divider(),
                  Text(_t('إشعارات المحطات:', 'Station Notifications:'), style: const TextStyle(fontWeight: FontWeight.bold)),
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
    final tabs = [_buildFeedAndBookings(), _buildWalletRidesAndServices(), _buildCaptainAndBus()];
    return Directionality(
      textDirection: _isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: _green,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _syncAll,
              tooltip: _t('مزامنة', 'Sync'),
            ),
            TextButton(
              onPressed: () => setState(() => _lang = _isAr ? 'en' : 'ar'),
              child: Text(
                _isAr ? 'EN' : 'عربي',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        body: tabs[_tab],
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _tab,
          selectedItemColor: _green,
          onTap: (i) => setState(() => _tab = i),
          items: [
            BottomNavigationBarItem(icon: const Icon(Icons.dynamic_feed), label: _t('الموجز والحجز', 'Feed & Book')),
            BottomNavigationBarItem(icon: const Icon(Icons.account_balance_wallet), label: _t('المحفظة والخدمات', 'Wallet & Bills')),
            BottomNavigationBarItem(icon: const Icon(Icons.directions_bus), label: _t('الكابتن والباص', 'Captain & Bus')),
          ],
        ),
      ),
    );
  }
}
