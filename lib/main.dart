import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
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
  static const Color primaryGreen = Color(0xFF006A4E);
  int _selectedIndex = 2;

  final String _userPhone = '01012055498';
  late String _uniqueBarcode;
  String? _walletId;
  double _balance = 1250.00;
  String? _pinHash;
  bool _isSyncing = false;

  final TextEditingController _amountCtrl = TextEditingController();
  final List<String> _transactions = [];
  final List<String> _notifications = [
    'مرحبًا بك في محفظة EG MASR. الباركود الفريد جاهز للدفع.',
  ];

  @override
  void initState() {
    super.initState();
    _uniqueBarcode = _generateUniqueBarcode(_userPhone);
    _loadWalletFromSupabase();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  String _generateUniqueBarcode(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final code = Random.secure().nextInt(900000) + 100000;
    return 'EGM-$digits-$code';
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

  String _formatNow(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}/${dt.month}/${dt.day} - $h:$m';
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: primaryGreen),
    );
  }

  Future<void> _loadWalletFromSupabase() async {
    setState(() => _isSyncing = true);
    try {
      final client = Supabase.instance.client;
      var wallet = await client
          .from('wallets')
          .select()
          .eq('user_phone', _userPhone)
          .maybeSingle();

      if (wallet == null) {
        wallet = await client
            .from('wallets')
            .insert({
              'user_phone': _userPhone,
              'balance': _balance,
              'account_barcode': _uniqueBarcode,
            })
            .select()
            .single();
      }

      final wId = wallet['id']?.toString();
      final dbBalance = double.tryParse(wallet['balance'].toString()) ?? _balance;
      final dbPin = wallet['pin_hash']?.toString();
      final dbBarcode = wallet['account_barcode']?.toString();

      if (wId != null) {
        final txRows = await client
            .from('wallet_transactions')
            .select()
            .eq('wallet_id', wId)
            .order('created_at', ascending: false);

        final noteRows = await client
            .from('wallet_notifications')
            .select()
            .eq('user_phone', _userPhone)
            .order('created_at', ascending: false);

        if (!mounted) return;
        setState(() {
          _walletId = wId;
          _balance = dbBalance;
          if (dbBarcode != null && dbBarcode.isNotEmpty) {
            _uniqueBarcode = dbBarcode;
          }
          if (dbPin != null && dbPin.isNotEmpty) {
            _pinHash = dbPin;
          }
          if (txRows.isNotEmpty) {
            _transactions
              ..clear()
              ..addAll(
                txRows.map((r) {
                  final typeAr = r['type'] == 'deposit' ? 'إيداع' : 'سحب';
                  final amt = double.tryParse(r['amount'].toString()) ?? 0;
                  final note = r['note']?.toString() ?? '';
                  return '$typeAr بقيمة ${amt.toStringAsFixed(2)} ج.م${note.isNotEmpty ? " - $note" : ""}';
                }),
              );
          }
          if (noteRows.isNotEmpty) {
            _notifications
              ..clear()
              ..addAll(noteRows.map((n) => n['message']?.toString() ?? ''));
          }
        });
      }
    } catch (e) {
      _showMsg('تعذر مزامنة المحفظة حالياً: $e');
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<bool> _confirmPin() async {
    if (_pinHash == null) {
      final ctrl = TextEditingController();
      bool saved = false;
      await showDialog(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تعيين رقم سري (4 أرقام)'),
            content: TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'أدخل 4 أرقام',
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              ElevatedButton(
                onPressed: () async {
                  final pin = ctrl.text.trim();
                  if (RegExp(r'^\d{4}$').hasMatch(pin)) {
                    final hashed = _hashPin(pin);
                    _pinHash = hashed;
                    saved = true;
                    try {
                      await Supabase.instance.client
                          .from('wallets')
                          .update({'pin_hash': hashed})
                          .eq('user_phone', _userPhone);
                    } catch (_) {}
                    if (ctx.mounted) Navigator.pop(ctx);
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      );
      if (!saved) return false;
    }

    final checkCtrl = TextEditingController();
    bool ok = false;
    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الرقم السري (4 أرقام)'),
          content: TextField(
            controller: checkCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'الرقم السري',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () {
                if (_hashPin(checkCtrl.text.trim()) == _pinHash) {
                  ok = true;
                  Navigator.pop(ctx);
                } else {
                  _showMsg('الرقم السري غير صحيح');
                }
              },
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );
    return ok;
  }

  Future<void> _executeOperation({required bool isDeposit}) async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) {
      _showMsg('أدخل مبلغاً صحيحاً أكبر من صفر');
      return;
    }
    if (!isDeposit && amount > _balance) {
      _showMsg('الرصيد الحالي غير كافٍ');
      return;
    }

    final verified = await _confirmPin();
    if (!verified) return;

    final nextBalance = isDeposit ? _balance + amount : _balance - amount;
    final opText = isDeposit ? 'إيداع' : 'سحب';
    final txSummary = '$opText بقيمة ${amount.toStringAsFixed(2)} ج.م';
    final msgText =
        'رسالة لحساب $_userPhone: تمت عملية $opText بقيمة ${amount.toStringAsFixed(2)} ج.م. الرصيد الحالي: ${nextBalance.toStringAsFixed(2)} ج.م (${_formatNow(DateTime.now())})';

    setState(() {
      _balance = nextBalance;
      _transactions.insert(0, txSummary);
      _notifications.insert(0, msgText);
      _amountCtrl.clear();
    });

    try {
      final client = Supabase.instance.client;
      String? wId = _walletId;
      if (wId == null) {
        final created = await client
            .from('wallets')
            .insert({
              'user_phone': _userPhone,
              'balance': nextBalance,
              'account_barcode': _uniqueBarcode,
            })
            .select()
            .single();
        wId = created['id'].toString();
        _walletId = wId;
      } else {
        await client
            .from('wallets')
            .update({
              'balance': nextBalance,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', wId);
      }

      await client.from('wallet_transactions').insert({
        'wallet_id': wId,
        'type': isDeposit ? 'deposit' : 'withdraw',
        'amount': amount,
        'note': 'عملية $opText عبر تطبيق EG MASR',
      });

      await client.from('wallet_notifications').insert({
        'user_phone': _userPhone,
        'title': 'تأكيد $opText في المحفظة',
        'message': msgText,
      });

      _showMsg('تم تنفيذ عملية الـ$opText وحفظها في Supabase');
    } catch (e) {
      _showMsg('تم التحديث محلياً وتعذر الحفظ السحابي: $e');
    }
  }

  Widget _buildWalletTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: primaryGreen,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('رصيد محفظة EG MASR', style: TextStyle(color: Colors.white70)),
                  IconButton(
                    onPressed: _isSyncing ? null : _loadWalletFromSupabase,
                    icon: const Icon(Icons.sync, color: Colors.white),
                    tooltip: 'مزامنة من قاعدة البيانات',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${_balance.toStringAsFixed(2)} ج.م',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              SelectableText(
                'الباركود الفريد للحساب: $_uniqueBarcode',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'أدخل المبلغ بالجنيه المصري',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _executeOperation(isDeposit: true),
                      child: const Text('إيداع'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _executeOperation(isDeposit: false),
                      child: const Text('سحب'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text('رسائل صاحب الحساب:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        ..._notifications.map(
          (n) => Card(
            color: const Color(0xFFE9F5F0),
            child: ListTile(leading: const Icon(Icons.message), title: Text(n)),
          ),
        ),
        const SizedBox(height: 12),
        const Text('سجل العمليات:', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        if (_transactions.isEmpty)
          const Card(child: ListTile(title: Text('لا توجد عمليات مسجلة بعد')))
        else
          ..._transactions.map(
            (t) => Card(child: ListTile(leading: const Icon(Icons.receipt_long), title: Text(t))),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      const Center(child: Text('الشات والجروبات - المرحلة القادمة')),
      const Center(child: Text('الموجز والأصدقاء - المرحلة القادمة')),
      _buildWalletTab(),
      const Center(child: Text('الشركات وتتبع الباص - المرحلة القادمة')),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: tabs[_selectedIndex],
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _selectedIndex,
          selectedItemColor: primaryGreen,
          onTap: (i) => setState(() => _selectedIndex = i),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'الشات'),
            BottomNavigationBarItem(icon: Icon(Icons.dynamic_feed), label: 'الموجز'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة'),
            BottomNavigationBarItem(icon: Icon(Icons.business_center), label: 'الشركات'),
          ],
        ),
      ),
    );
  }
}
