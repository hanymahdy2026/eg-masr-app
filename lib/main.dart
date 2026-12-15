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
  int _currentIndex = 0;

  final String _userPhone = '01012055498';
  late String _uniqueBarcode;
  double _balance = 1250.00;
  String? _pinHash;

  @override
  void initState() {
    super.initState();
    _uniqueBarcode = _generateUniqueBarcode(_userPhone);
  }

  String _generateUniqueBarcode(String phone) {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    final code = Random.secure().nextInt(900000) + 100000;
    return 'EGM-$clean-$code';
  }

  String _hashPin(String pin) => sha256.convert(utf8.encode(pin)).toString();

  void _showMsg(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), backgroundColor: primaryGreen),
    );
  }

  Widget _buildOverviewTab() {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'حالة قاعدة البيانات والتهيئة الأساسية',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text('رقم الحساب: $_userPhone'),
                SelectableText('الباركود الفريد: $_uniqueBarcode'),
                Text('الرصيد المبدئي: ${_balance.toStringAsFixed(2)} ج.م'),
                Text('حالة الرقم السري: ${_pinHash == null ? "غير معيّن" : "مُعيّن"}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryGreen,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            setState(() {
              _pinHash = _hashPin('1234');
              _balance += 100;
            });
            _showMsg('تم تحديث الحالة المبدئية بنجاح');
          },
          child: const Text('اختبار التحديث المبدئي'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildOverviewTab(),
      const Center(child: Text('الخطوة التالية: الشات والموجز')),
      const Center(child: Text('الخطوة التالية: المحفظة والخدمات')),
      const Center(child: Text('الخطوة التالية: الشركات وتتبع الباص')),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: pages[_currentIndex],
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _currentIndex,
          selectedItemColor: primaryGreen,
          onTap: (index) => setState(() => _currentIndex = index),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: 'الرئيسية'),
            BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'الشات'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet), label: 'المحفظة'),
            BottomNavigationBarItem(icon: Icon(Icons.business_center), label: 'الشركات'),
          ],
        ),
      ),
    );
  }
}
