import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

class WalletTransactionItem {
  final String title;
  final String type; // 'deposit' | 'withdraw'
  final double amount;
  final String dateLabel;

  const WalletTransactionItem({
    required this.title,
    required this.type,
    required this.amount,
    required this.dateLabel,
  });
}

class WalletAlertMessage {
  final String body;
  final String timeLabel;

  const WalletAlertMessage({
    required this.body,
    required this.timeLabel,
  });
}

class LinkedWalletModel {
  final String providerLabel;
  final String phone;
  final bool isDefault;

  const LinkedWalletModel({
    required this.providerLabel,
    required this.phone,
    this.isDefault = false,
  });
}

class LinkedCardModel {
  final String holderName;
  final String brandLabel;
  final String last4;
  final String expiry;
  final bool isDefault;

  const LinkedCardModel({
    required this.holderName,
    required this.brandLabel,
    required this.last4,
    required this.expiry,
    this.isDefault = false,
  });
}

class WalletScreen extends StatefulWidget {
  final String userPhone;

  const WalletScreen({super.key, required this.userPhone});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  static const Color primaryGreen = Color(0xFF006A4E);

  double _balance = 500.00;
  String? _pinHash; // مشفر SHA-256

  final List<WalletTransactionItem> _transactions = [];
  final List<WalletAlertMessage> _accountMessages = [];
  final List<LinkedWalletModel> _linkedWallets = [];
  final List<LinkedCardModel> _linkedCards = [];

  String _hashPin(String pin) {
    return sha256.convert(utf8.encode(pin)).toString();
  }

  bool _isValidFourDigitPin(String pin) {
    return RegExp(r'^\d{4}$').hasMatch(pin);
  }

  Future<void> _setOrChangePinDialog() async {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(_pinHash == null ? 'تعيين رقم سري (4 أرقام)' : 'تغيير الرقم السري'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinCtrl,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'الرقم السري (4 أرقام)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmCtrl,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'تأكيد الرقم السري',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final p1 = pinCtrl.text.trim();
                final p2 = confirmCtrl.text.trim();
                if (!_isValidFourDigitPin(p1) || p1 != p2) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('أدخل 4 أرقام متطابقة بشكل صحيح')),
                  );
                  return;
                }
                setState(() {
                  _pinHash = _hashPin(p1);
                });
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم حفظ الرقم السري للمحفظة بنجاح')),
                );
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _verifyPinBeforeOperation() async {
    if (_pinHash == null) {
      await _setOrChangePinDialog();
      if (_pinHash == null) return false;
    }

    final enteredPinCtrl = TextEditingController();
    bool verified = false;

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تأكيد الرقم السري (4 أرقام)'),
          content: TextField(
            controller: enteredPinCtrl,
            keyboardType: TextInputType.number,
            maxLength: 4,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'أدخل الرقم السري للمحفظة',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                if (_hashPin(enteredPinCtrl.text.trim()) == _pinHash) {
                  verified = true;
                  Navigator.pop(ctx);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('الرقم السري غير صحيح')),
                  );
                }
              },
              child: const Text('تأكيد'),
            ),
          ],
        ),
      ),
    );

    return verified;
  }

  void _openOperationSheet({required bool isDeposit}) {
    final amountCtrl = TextEditingController();

    List<String> options = ['محفظة EG MASR'];
    for (final w in _linkedWallets) {
      options.add('${w.providerLabel} (${w.phone})');
    }
    for (final c in _linkedCards) {
      options.add('${c.brandLabel} •••• ${c.last4}');
    }
    String selectedSource = options.first;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isDeposit ? 'إيداع رصيد في محفظة EG MASR' : 'سحب رصيد من محفظة EG MASR',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'المبلغ (ج.م)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedSource,
                  decoration: const InputDecoration(
                    labelText: 'الوسيلة المرتبطة',
                    border: OutlineInputBorder(),
                  ),
                  items: options
                      .map((opt) => DropdownMenuItem(value: opt, child: Text(opt)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedSource = val);
                    }
                  },
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDeposit ? primaryGreen : Colors.red.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () async {
                    final amount = double.tryParse(amountCtrl.text.trim());
                    if (amount == null || amount <= 0) return;

                    if (!isDeposit && amount > _balance) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('الرصيد غير كافٍ لإتمام السحب')),
                      );
                      return;
                    }

                    Navigator.pop(ctx);
                    final ok = await _verifyPinBeforeOperation();
                    if (!ok) return;

                    final opLabel = isDeposit ? 'إيداع' : 'سحب';

                    setState(() {
                      if (isDeposit) {
                        _balance += amount;
                      } else {
                        _balance -= amount;
                      }

                      _transactions.insert(
                        0,
                        WalletTransactionItem(
                          title: '$opLabel عبر $selectedSource',
                          type: isDeposit ? 'deposit' : 'withdraw',
                          amount: amount,
                          dateLabel: 'الآن',
                        ),
                      );

                      final alertText =
                          'تمت عملية $opLabel بقيمة ${amount.toStringAsFixed(2)} ج.م عبر ($selectedSource). رصيدك الحالي: ${_balance.toStringAsFixed(2)} ج.م';

                      _accountMessages.insert(
                        0,
                        WalletAlertMessage(
                          body: alertText,
                          timeLabel: 'الآن',
                        ),
                      );
                    });

                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: primaryGreen,
                        content: Text(
                          'رسالة لحساب ${widget.userPhone}: تمت عملية $opLabel بقيمة ${amount.toStringAsFixed(2)} ج.م',
                        ),
                      ),
                    );
                  },
                  child: Text(isDeposit ? 'متابعة الإيداع' : 'متابعة السحب'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAddWalletSheet() {
    String selectedProvider = 'فودافون كاش';
    final phoneCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'إضافة محفظة إلكترونية',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedProvider,
                  decoration: const InputDecoration(
                    labelText: 'نوع المحفظة',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'فودافون كاش', child: Text('فودافون كاش')),
                    DropdownMenuItem(value: 'اتصالات كاش', child: Text('اتصالات كاش')),
                    DropdownMenuItem(value: 'أورانج / موبينيل كاش', child: Text('أورانج / موبينيل كاش')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedProvider = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم المحفظة (01xxxxxxxxx)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () {
                    final cleanPhone = phoneCtrl.text.trim();
                    if (cleanPhone.length < 11) return;

                    setState(() {
                      _linkedWallets.add(
                        LinkedWalletModel(
                          providerLabel: selectedProvider,
                          phone: cleanPhone,
                          isDefault: _linkedWallets.isEmpty,
                        ),
                      );
                    });
                    Navigator.pop(ctx);
                  },
                  child: const Text('حفظ المحفظة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showAddCardSheet() {
    final holderCtrl = TextEditingController();
    final cardNumCtrl = TextEditingController();
    final expiryCtrl = TextEditingController();
    final cvvCtrl = TextEditingController();
    String selectedBrand = 'ميزة (Meeza)';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'إضافة كارت بنكي',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedBrand,
                  decoration: const InputDecoration(
                    labelText: 'شبكة البطاقة',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'ميزة (Meeza)', child: Text('ميزة (Meeza)')),
                    DropdownMenuItem(value: 'Visa', child: Text('Visa')),
                    DropdownMenuItem(value: 'Mastercard', child: Text('Mastercard')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setModalState(() => selectedBrand = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: holderCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الاسم على البطاقة',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: cardNumCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'رقم البطاقة',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: expiryCtrl,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(
                          labelText: 'الانتهاء (MM/YY)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: cvvCtrl,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'CVV',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  onPressed: () {
                    final digitsOnly = cardNumCtrl.text.replaceAll(RegExp(r'\D'), '');
                    if (holderCtrl.text.trim().isEmpty || digitsOnly.length < 12) {
                      return;
                    }
                    final lastFour = digitsOnly.substring(digitsOnly.length - 4);

                    setState(() {
                      _linkedCards.add(
                        LinkedCardModel(
                          holderName: holderCtrl.text.trim(),
                          brandLabel: selectedBrand,
                          last4: lastFour,
                          expiry: expiryCtrl.text.trim().isEmpty ? '--/--' : expiryCtrl.text.trim(),
                          isDefault: _linkedCards.isEmpty,
                        ),
                      );
                    });
                    Navigator.pop(ctx);
                  },
                  child: const Text('حفظ البطاقة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7F6),
        appBar: AppBar(
          title: const Text('محفظة EG MASR'),
          backgroundColor: primaryGreen,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              tooltip: 'الرقم السري (PIN)',
              icon: const Icon(Icons.lock),
              onPressed: _setOrChangePinDialog,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: primaryGreen,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الحساب: ${widget.userPhone}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _pinHash == null
                        ? 'الرقم السري: غير مضبوط (اضغط أيقونة القفل لتعيينه)'
                        : 'الرقم السري (4 أرقام): مفعل',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'الرصيد الحالي',
                    style: TextStyle(color: Colors.white, fontSize: 15),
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: primaryGreen,
                          ),
                          onPressed: () => _openOperationSheet(isDeposit: true),
                          icon: const Icon(Icons.add),
                          label: const Text('إيداع'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.red.shade700,
                          ),
                          onPressed: () => _openOperationSheet(isDeposit: false),
                          icon: const Icon(Icons.remove),
                          label: const Text('سحب'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'المحافظ المرتبطة',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                TextButton.icon(
                  onPressed: _showAddWalletSheet,
                  icon: const Icon(Icons.add, color: primaryGreen),
                  label: const Text('إضافة محفظة', style: TextStyle(color: primaryGreen)),
                ),
              ],
            ),
            if (_linkedWallets.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('أضف فودافون كاش أو اتصالات كاش أو أورانج كاش.'),
                ),
              )
            else
              ..._linkedWallets.map(
                (w) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.account_balance_wallet, color: primaryGreen),
                    title: Text(w.providerLabel),
                    subtitle: Text('رقم: ${w.phone}'),
                    trailing: w.isDefault ? const Chip(label: Text('افتراضي')) : null,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'الكروت البنكية',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                TextButton.icon(
                  onPressed: _showAddCardSheet,
                  icon: const Icon(Icons.add, color: primaryGreen),
                  label: const Text('إضافة كارت', style: TextStyle(color: primaryGreen)),
                ),
              ],
            ),
            if (_linkedCards.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('أضف بطاقة ميزة أو Visa أو Mastercard.'),
                ),
              )
            else
              ..._linkedCards.map(
                (c) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.credit_card, color: primaryGreen),
                    title: Text('${c.brandLabel} •••• ${c.last4}'),
                    subtitle: Text('${c.holderName} | انتهاء: ${c.expiry}'),
                    trailing: c.isDefault ? const Chip(label: Text('افتراضي')) : null,
                  ),
                ),
              ),
            const SizedBox(height: 18),
            const Text(
              'رسائل العمليات لصاحب الحساب',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_accountMessages.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('ستظهر هنا رسائل تأكيد السحب والإيداع بعد كل عملية.'),
                ),
              )
            else
              ..._accountMessages.map(
                (msg) => Card(
                  color: const Color(0xFFE9F5F0),
                  child: ListTile(
                    leading: const Icon(Icons.mark_email_unread, color: primaryGreen),
                    title: Text(msg.body),
                    subtitle: Text(msg.timeLabel),
                  ),
                ),
              ),
            const SizedBox(height: 18),
            const Text(
              'سجل المعاملات',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_transactions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('لا توجد معاملات بعد.'),
                ),
              )
            else
              ..._transactions.map(
                (item) {
                  final isDeposit = item.type == 'deposit';
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        isDeposit ? Icons.arrow_downward : Icons.arrow_upward,
                        color: isDeposit ? primaryGreen : Colors.red.shade700,
                      ),
                      title: Text(item.title),
                      subtitle: Text(item.dateLabel),
                      trailing: Text(
                        '${isDeposit ? '+' : '-'}${item.amount.toStringAsFixed(2)} ج.م',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isDeposit ? primaryGreen : Colors.red.shade700,
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
