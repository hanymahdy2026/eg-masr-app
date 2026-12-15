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
      home: const EgMasrStarterScreen(),
    );
  }
}

class EgMasrStarterScreen extends StatefulWidget {
  const EgMasrStarterScreen({super.key});

  @override
  State<EgMasrStarterScreen> createState() => _EgMasrStarterScreenState();
}

class _EgMasrStarterScreenState extends State<EgMasrStarterScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color(0xFF006A4E);
    final pages = [
      const Center(child: Text('الشات والجروبات - قيد الربط')),
      const Center(child: Text('الموجز والأصدقاء - قيد الربط')),
      const Center(child: Text('المحفظة والخدمات - قيد الربط')),
      const Center(child: Text('الشركات وتتبع الباص - قيد الربط')),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('EG MASR'),
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
        ),
        body: pages[_selectedIndex],
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _selectedIndex,
          selectedItemColor: primaryGreen,
          onTap: (index) => setState(() => _selectedIndex = index),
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
