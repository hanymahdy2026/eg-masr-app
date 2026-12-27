import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ملاحظة: هذا الملف يعتمد على الدوال والويدجت الموجودة في lib/main.dart:
// sb, kBlue, kGreen, t(), normPhone(), snack(), errText(),
// pickContactPhone(), currentCoords(), ensurePermission(), LiveBusMap

class BusAssignment {
  final String passengerId;
  final String busId;
  final String busCode;
  final String routeName;
  final String status;
  final String currentStop;
  final String nextStop;
  final double? lat;
  final double? lng;
  final int seatNo;
  final String employeeCode;
  final String? stopId;
  final String stopName;
  final String scheduledTime;

  const BusAssignment({
    required this.passengerId,
    required this.busId,
    required this.busCode,
    required this.routeName,
    required this.status,
    required this.currentStop,
    required this.nextStop,
    this.lat,
    this.lng,
    required this.seatNo,
    required this.employeeCode,
    this.stopId,
    required this.stopName,
    required this.scheduledTime,
  });

  factory BusAssignment.fromMap(Map<String, dynamic> m) => BusAssignment(
        passengerId: '${m['passenger_id'] ?? ''}',
        busId: '${m['bus_id'] ?? ''}',
        busCode: '${m['bus_code'] ?? ''}',
        routeName: '${m['route_name'] ?? ''}',
        status: '${m['status'] ?? 'idle'}',
        currentStop: '${m['current_stop'] ?? '-'}',
        nextStop: '${m['next_stop'] ?? '-'}',
        lat: (m['lat'] as num?)?.toDouble(),
        lng: (m['lng'] as num?)?.toDouble(),
        seatNo: (m['seat_no'] as num?)?.toInt() ?? 1,
        employeeCode: '${m['employee_code'] ?? ''}',
        stopId: m['stop_id']?.toString(),
        stopName: '${m['stop_name'] ?? '-'}',
        scheduledTime: '${m['scheduled_time'] ?? ''}',
      );
}

Future<List<BusAssignment>> fetchMyBusAssignments() async {
  final res = await sb.rpc('my_bus_assignments');
  if (res is! List) return const [];
  return res
      .map((e) => BusAssignment.fromMap(Map<String, dynamic>.from(e as Map)))
      .toList();
}

// 1) إدارة حتى 50 باص في جدول شبيه بـ Excel
class BusHubScreenV2 extends StatefulWidget {
  const BusHubScreenV2({super.key});
  @override
  State<BusHubScreenV2> createState() => _BusHubScreenV2State();
}

class _BusHubScreenV2State extends State<BusHubScreenV2> {
  final _code = TextEditingController();
  final _route = TextEditingController();
  List> _buses = [];
  bool _loading = true;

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
      final rows = await sb
          .from('bus_routes')
          .select()
          .order('updated_at', ascending: false)
          .limit(50);
      if (mounted) {
        setState(() {
          _buses = List>.from(rows);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        snack(context, errText(e), err: true);
      }
    }
  }

  Future<void> _add() async {
    if (_buses.length >= 50) {
      snack(context, t('الحد الأقصى 50 باص', 'Max 50 buses reached'), err: true);
      return;
    }
    if (_code.text.trim().isEmpty || _route.text.trim().isEmpty) return;
    try {
      await sb.from('bus_routes').insert({
        'bus_code': _code.text.trim(),
        'route_name': _route.text.trim(),
        'status': 'idle',
      });
      _code.clear();
      _route.clear();
      await _load();
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final atLimit = _buses.length >= 50;
    return Scaffold(
      appBar: AppBar(
        title: Text('${t('إدارة الباصات', 'Buses')} (${_buses.length}/50)'),
      ),
      body: RefreshIndicator(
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
                      controller: _code,
                      decoration: InputDecoration(
                        labelText: t('رقم / كود الباص', 'Bus code'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _route,
                      decoration: InputDecoration(
                        labelText: t('اسم الخط / خط السير', 'Route name'),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: atLimit ? null : _add,
                      icon: const Icon(Icons.add),
                      label: Text(
                        atLimit
                            ? t('وصلت للحد الأقصى (50)', 'Limit reached (50)')
                            : t('إضافة باص', 'Add bus'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else
              Card(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: [
                      DataColumn(label: Text(t('#', '#'))),
                      DataColumn(label: Text(t('كود الباص', 'Code'))),
                      DataColumn(label: Text(t('اسم الخط', 'Route'))),
                      DataColumn(label: Text(t('الحالة', 'Status'))),
                      DataColumn(label: Text(t('المحطة الحالية', 'Current stop'))),
                      DataColumn(label: Text(t('فتح', 'Open'))),
                    ],
                    rows: List.generate(_buses.length, (i) {
                      final b = _buses[i];
                      return DataRow(cells: [
                        DataCell(Text('${i + 1}')),
                        DataCell(Text('${b['bus_code'] ?? ''}')),
                        DataCell(Text('${b['route_name'] ?? ''}')),
                        DataCell(Text('${b['status'] ?? ''}')),
                        DataCell(Text('${b['current_stop'] ?? '-'}')),
                        DataCell(
                          IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => BusDetailScreenV2(bus: b),
                                ),
                              );
                              _load();
                            },
                          ),
                        ),
                      ]);
                    }),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class BusDetailScreenV2 extends StatelessWidget {
  final Map<String, dynamic> bus;
  const BusDetailScreenV2({super.key, required this.bus});

  @override
  Widget build(BuildContext context) {
    final id = '${bus['id']}';
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: Text('${bus['bus_code']} — ${bus['route_name']}')),
        body: Column(
          children: [
            TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: t('المحطات (ذهاب/عودة)', 'Stops')),
                Tab(text: t('الركاب (1-50)', 'Passengers')),
                Tab(text: t('السائق والسجل', 'Driver & log')),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  StopsTabV2(busId: id),
                  PassengersExcelTabV2(busId: id),
                  DriverAssignTabV2(bus: bus),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// 2) المحطات (ذهاب / عودة) + مواعيد الوصول
class StopsTabV2 extends StatefulWidget {
  final String busId;
  const StopsTabV2({super.key, required this.busId});
  @override
  State<StopsTabV2> createState() => _StopsTabV2State();
}

class _StopsTabV2State extends State<StopsTabV2> {
  final _name = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  String _direction = 'outbound';
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);
  List> _stops = [];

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

  String _fmtTime(TimeOfDay x) =>
      '${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}:00';

  Future<void> _load() async {
    final rows = await sb
        .from('bus_stops')
        .select()
        .eq('bus_id', widget.busId)
        .order('direction')
        .order('seq');
    if (mounted) setState(() => _stops = List>.from(rows));
  }

  Future<void> _add() async {
    final la = double.tryParse(_lat.text.trim());
    final ln = double.tryParse(_lng.text.trim());
    if (_name.text.trim().isEmpty || la == null || ln == null) {
      snack(context, t('أدخل اسم المحطة والإحداثيات', 'Enter stop name & coords'), err: true);
      return;
    }
    final dirCount =
        _stops.where((s) => (s['direction'] ?? 'outbound') == _direction).length;
    await sb.from('bus_stops').insert({
      'bus_id': widget.busId,
      'direction': _direction,
      'name': _name.text.trim(),
      'lat': la,
      'lng': ln,
      'seq': dirCount + 1,
      'scheduled_time': _fmtTime(_time),
    });
    _name.clear();
    _lat.clear();
    _lng.clear();
    await _load();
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
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'outbound', label: Text(t('ذهاب', 'Outbound'))),
                    ButtonSegment(value: 'return', label: Text(t('عودة', 'Return'))),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (v) => setState(() => _direction = v.first),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: t('اسم المحطة', 'Stop name'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _lat,
                        decoration: const InputDecoration(
                          labelText: 'Lat',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _lng,
                        decoration: const InputDecoration(
                          labelText: 'Lng',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final xy = await currentCoords(context);
                        if (xy != null) {
                          final p = xy.split(',');
                          _lat.text = p[0];
                          _lng.text = p[1];
                        }
                      },
                      icon: const Icon(Icons.my_location),
                      label: Text(t('موقعي', 'My location')),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final x = await showTimePicker(context: context, initialTime: _time);
                        if (x != null) setState(() => _time = x);
                      },
                      icon: const Icon(Icons.access_time),
                      label: Text(_fmtTime(_time).substring(0, 5)),
                    ),
                    FilledButton.icon(
                      onPressed: _add,
                      icon: const Icon(Icons.add),
                      label: Text(t('إضافة', 'Add')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        ..._stops.map(
          (st) => Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${st['seq']}')),
              title: Text('${st['name']}'),
              subtitle: Text(
                '${st['direction'] == 'return' ? t('عودة', 'Return') : t('ذهاب', 'Outbound')} · ${'${st['scheduled_time'] ?? ''}'.substring(0, 5)}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await sb.from('bus_stops').delete().eq('id', st['id']);
                  _load();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// 3) جدول الركاب (حد أقصى 50، مسلسل 1..50، الاسم، الهاتف، المحطة، الموعد، كود الموظف، الإيميل)
class PassengersExcelTabV2 extends StatefulWidget {
  final String busId;
  const PassengersExcelTabV2({super.key, required this.busId});
  @override
  State<PassengersExcelTabV2> createState() => _PassengersExcelTabV2State();
}

class _PassengersExcelTabV2State extends State<PassengersExcelTabV2> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _empCode = TextEditingController();
  String? _stopId;
  List> _stops = [];
  List> _pax = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _empCode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final st = await sb.from('bus_stops').select().eq('bus_id', widget.busId).order('seq');
    final px = await sb
        .from('bus_passengers')
        .select('*, bus_stops(name,scheduled_time,direction)')
        .eq('bus_id', widget.busId)
        .order('seat_no');
    if (mounted) {
      setState(() {
        _stops = List>.from(st);
        _pax = List>.from(px);
        _stopId ??= _stops.isNotEmpty ? '${_stops.first['id']}' : null;
      });
    }
  }

  Future<void> _add() async {
    if (_pax.length >= 50) {
      snack(context, t('الحد الأقصى 50 راكب لكل باص', 'Max 50 passengers per bus'), err: true);
      return;
    }
    if (_name.text.trim().isEmpty ||
        _stopId == null ||
        (_phone.text.trim().isEmpty && _email.text.trim().isEmpty)) {
      snack(
        context,
        t('أدخل الاسم والمحطة والهاتف أو الإيميل', 'Enter name, stop and phone or email'),
        err: true,
      );
      return;
    }
    try {
      await sb.from('bus_passengers').insert({
        'bus_id': widget.busId,
        'stop_id': _stopId,
        'passenger_name': _name.text.trim(),
        'passenger_phone': _phone.text.trim().isEmpty ? null : normPhone(_phone.text),
        'passenger_email':
            _email.text.trim().isEmpty ? null : _email.text.trim().toLowerCase(),
        'employee_code': _empCode.text.trim().isEmpty ? null : _empCode.text.trim(),
      });
      _name.clear();
      _phone.clear();
      _email.clear();
      _empCode.clear();
      await _load();
      if (mounted) {
        snack(
          context,
          t('تمت الإضافة وسيظهر الباص تلقائيًا للموظف', 'Added; bus appears automatically'),
        );
      }
    } catch (e) {
      if (mounted) snack(context, errText(e), err: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final atLimit = _pax.length >= 50;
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
                  '${t('إضافة راكب/موظف', 'Add passenger')} (${_pax.length}/50)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: t('الاسم', 'Name'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: t('رقم الهاتف', 'Phone'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.contacts),
                      onPressed: () async {
                        final ph = await pickContactPhone(context);
                        if (ph != null) _phone.text = ph;
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: t('الإيميل', 'Email'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _empCode,
                  decoration: InputDecoration(
                    labelText: t('كود الموظف', 'Employee code'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _stopId,
                  decoration: InputDecoration(
                    labelText: t('المحطة والموعد', 'Stop & time'),
                    border: const OutlineInputBorder(),
                  ),
                  items: _stops
                      .map(
                        (s) => DropdownMenuItem(
                          value: '${s['id']}',
                          child: Text(
                            '${s['name']} (${'${s['scheduled_time'] ?? ''}'.substring(0, 5)})',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _stopId = v),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: atLimit ? null : _add,
                  icon: const Icon(Icons.person_add),
                  label: Text(
                    atLimit ? t('مكتمل (50/50)', 'Full (50/50)') : t('إضافة للجدول', 'Add to table'),
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                DataColumn(label: Text(t('مسلسل', '#'))),
                DataColumn(label: Text(t('الاسم', 'Name'))),
                DataColumn(label: Text(t('الهاتف', 'Phone'))),
                DataColumn(label: Text(t('المحطة', 'Stop'))),
                DataColumn(label: Text(t('الموعد', 'Time'))),
                DataColumn(label: Text(t('كود الموظف', 'Code'))),
                DataColumn(label: Text(t('الإيميل', 'Email'))),
                DataColumn(label: Text(t('حذف', 'Delete'))),
              ],
              rows: List.generate(_pax.length, (i) {
                final x = _pax[i];
                final st = x['bus_stops'] as Map?;
                final timeStr = '${st?['scheduled_time'] ?? ''}';
                return DataRow(cells: [
                  DataCell(Text('${x['seat_no'] ?? (i + 1)}')),
                  DataCell(Text('${x['passenger_name'] ?? ''}')),
                  DataCell(Text('${x['passenger_phone'] ?? '-'}')),
                  DataCell(Text('${st?['name'] ?? '-'}')),
                  DataCell(Text(timeStr.length >= 5 ? timeStr.substring(0, 5) : '-')),
                  DataCell(Text('${x['employee_code'] ?? '-'}')),
                  DataCell(Text('${x['passenger_email'] ?? '-'}')),
                  DataCell(
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await sb.from('bus_passengers').delete().eq('id', x['id']);
                        _load();
                      },
                    ),
                  ),
                ]);
              }),
            ),
          ),
        ),
      ],
    );
  }
}

class DriverAssignTabV2 extends StatefulWidget {
  final Map<String, dynamic> bus;
  const DriverAssignTabV2({super.key, required this.bus});
  @override
  State<DriverAssignTabV2> createState() => _DriverAssignTabV2State();
}

class _DriverAssignTabV2State extends State<DriverAssignTabV2> {
  final _phone = TextEditingController();
  List> _events = [];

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
    final ev = await sb
        .from('bus_stop_events')
        .select('*, bus_stops(name,direction), bus_trips!inner(bus_id)')
        .eq('bus_trips.bus_id', widget.bus['id'])
        .order('arrived_at', ascending: false)
        .limit(40);
    if (mounted) setState(() => _events = List>.from(ev));
  }

  Future<void> _assign() async {
    await sb.rpc('assign_driver', params: {
      'p_bus': widget.bus['id'],
      'p_phone': normPhone(_phone.text),
    });
    _phone.clear();
    if (mounted) snack(context, t('تم تعيين السائق', 'Driver assigned'));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: t('هاتف السائق', 'Driver phone'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _assign, child: Text(t('تعيين', 'Assign'))),
              ],
            ),
          ),
        ),
        ..._events.map((e) {
          final st = e['bus_stops'] as Map?;
          final delay = (e['delay_minutes'] as num?)?.toInt() ?? 0;
          return ListTile(
            dense: true,
            leading: const Icon(Icons.check_circle, color: Colors.green),
            title: Text(
              '${st?['name'] ?? ''} (${st?['direction'] == 'return' ? t('عودة', 'Return') : t('ذهاب', 'Outbound')})',
            ),
            subtitle: Text('${e['arrived_at'] ?? ''}'),
            trailing: Text(
              delay > 0 ? '+$delay ${t('د', 'm')}' : t('في الموعد', 'On time'),
              style: TextStyle(color: delay > 5 ? Colors.red : Colors.green),
            ),
          );
        }),
      ],
    );
  }
}

// 4) شاشة السائق: ذهاب/عودة + تأكيد الوصول للمحطات (record_bus_stop_arrival_v2)
class DriverScreenV2 extends StatefulWidget {
  const DriverScreenV2({super.key});
  @override
  State<DriverScreenV2> createState() => _DriverScreenV2State();
}

class _DriverScreenV2State extends State<DriverScreenV2> {
  List> _buses = [];
  List> _stops = [];
  String? _busId;
  String? _tripId;
  String _direction = 'outbound';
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
    final rows = await sb
        .from('bus_routes')
        .select()
        .eq('driver_id', sb.auth.currentUser!.id);
    if (!mounted) return;
    setState(() {
      _buses = List>.from(rows);
      _busId ??= _buses.isNotEmpty ? '${_buses.first['id']}' : null;
    });
    if (_busId != null) {
      await _loadStops();
      final trip = await sb
          .from('bus_trips')
          .select('id,direction')
          .eq('bus_id', _busId!)
          .eq('status', 'active')
          .maybeSingle();
      if (trip != null && mounted) {
        _tripId = '${trip['id']}';
        _direction = '${trip['direction'] ?? 'outbound'}';
        _startTimer();
      }
    }
  }

  Future<void> _loadStops() async {
    if (_busId == null) return;
    final st = await sb
        .from('bus_stops')
        .select()
        .eq('bus_id', _busId!)
        .eq('direction', _direction)
        .order('seq');
    if (mounted) setState(() => _stops = List>.from(st));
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
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      await sb.rpc('report_location', params: {
        'p_trip': _tripId,
        'p_lat': pos.latitude,
        'p_lng': pos.longitude,
      });
      if (mounted) {
        setState(
          () => _status =
              '${t('آخر إرسال', 'Last sent')}: ${TimeOfDay.now().format(context)}',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _status = errText(e));
    }
  }

  Future<void> _start() async {
    if (_busId == null) return;
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted) snack(context, t('شغّل GPS', 'Turn on GPS'), err: true);
      return;
    }
    if (!mounted || !await ensurePermission(context, Permission.locationWhenInUse)) {
      return;
    }
    final id = await sb.rpc('start_trip', params: {'p_bus': _busId});
    _tripId = '$id';
    await sb.from('bus_trips').update({'direction': _direction}).eq('id', _tripId!);
    _startTimer();
  }

  Future<void> _end() async {
    _timer?.cancel();
    if (_tripId != null) await sb.rpc('end_trip', params: {'p_trip': _tripId});
    if (mounted) {
      setState(() {
        _tripId = null;
        _status = '';
      });
    }
  }

  Future<void> _confirmArrival(String stopId) async {
    if (_tripId == null) return;
    try {
      final r = await sb.rpc('record_bus_stop_arrival_v2', params: {
        'p_trip_id': _tripId,
        'p_stop_id': stopId,
      });
      if (mounted) {
        final delay = (r is Map ? r['delay_minutes'] : null) ?? 0;
        snack(
          context,
          '${t('تم تأكيد الوصول (التأخير:', 'Arrival recorded (delay:')} $delay ${t('دقيقة)', 'min)')}',
        );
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
          if (_buses.isNotEmpty)
            DropdownButtonFormField<String>(
              value: _busId,
              decoration: InputDecoration(
                labelText: t('الباص', 'Bus'),
                border: const OutlineInputBorder(),
              ),
              items: _buses
                  .map(
                    (b) => DropdownMenuItem(
                      value: '${b['id']}',
                      child: Text('${b['bus_code']} — ${b['route_name']}'),
                    ),
                  )
                  .toList(),
              onChanged: active
                  ? null
                  : (v) {
                      setState(() => _busId = v);
                      _loadStops();
                    },
            ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'outbound', label: Text(t('ذهاب', 'Outbound'))),
              ButtonSegment(value: 'return', label: Text(t('عودة', 'Return'))),
            ],
            selected: {_direction},
            onSelectionChanged: active
                ? null
                : (v) {
                    setState(() => _direction = v.first);
                    _loadStops();
                  },
          ),
          const SizedBox(height: 12),
          if (!active)
            FilledButton.icon(
              onPressed: _busId == null ? null : _start,
              icon: const Icon(Icons.play_arrow),
              label: Text(t('بدء الرحلة', 'Start trip')),
            )
          else
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: _end,
              icon: const Icon(Icons.stop),
              label: Text(t('إنهاء الرحلة', 'End trip')),
            ),
          if (_status.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(_status)),
          const Divider(height: 24),
          Text(t('محطات الرحلة', 'Trip stops'), style: const TextStyle(fontWeight: FontWeight.bold)),
          ..._stops.map(
            (st) => Card(
              child: ListTile(
                leading: CircleAvatar(child: Text('${st['seq']}')),
                title: Text('${st['name']}'),
                subtitle: Text('${'${st['scheduled_time'] ?? ''}'.substring(0, 5)}'),
                trailing: FilledButton(
                  onPressed: active ? () => _confirmArrival('${st['id']}') : null,
                  child: Text(t('تأكيد الوصول', 'Arrived')),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 5) شاشة الموظف / الراكب: ظهور تلقائي + ذهاب/عودة + خريطة مباشرة
class MyBusScreenV2 extends StatefulWidget {
  const MyBusScreenV2({super.key});
  @override
  State<MyBusScreenV2> createState() => _MyBusScreenV2State();
}

class _MyBusScreenV2State extends State<MyBusScreenV2> {
  List<BusAssignment> _items = [];
  String _direction = 'outbound';
  List> _stops = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await fetchMyBusAssignments();
      List> stops = [];
      if (list.isNotEmpty) {
        final rows = await sb
            .from('bus_stops')
            .select()
            .eq('bus_id', list.first.busId)
            .eq('direction', _direction)
            .order('seq');
        stops = List>.from(rows);
      }
      if (mounted) {
        setState(() {
          _items = list;
          _stops = stops;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        snack(context, errText(e), err: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('باصي', 'My bus'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(child: Text(t('لم يتم إضافتك في أي باص بعد', 'Not assigned to any bus yet')))
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.directions_bus, color: kBlue),
                        title: Text('${_items.first.busCode} — ${_items.first.routeName}'),
                        subtitle: Text(
                          '${t('محطتك', 'Your stop')}: ${_items.first.stopName} (${_items.first.scheduledTime}) · #${_items.first.seatNo}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(value: 'outbound', label: Text(t('خط الذهاب', 'Outbound'))),
                        ButtonSegment(value: 'return', label: Text(t('خط العودة', 'Return'))),
                      ],
                      selected: {_direction},
                      onSelectionChanged: (v) {
                        setState(() => _direction = v.first);
                        _load();
                      },
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 320,
                      child: LiveBusMap(
                        busId: _items.first.busId,
                        stops: _stops,
                        highlightStopId: _items.first.stopId,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._stops.map(
                      (s) => ListTile(
                        dense: true,
                        leading: CircleAvatar(radius: 14, child: Text('${s['seq']}')),
                        title: Text('${s['name']}'),
                        trailing: Text('${s['scheduled_time'] ?? ''}'.substring(0, 5)),
                      ),
                    ),
                  ],
                ),
    );
  }
}
