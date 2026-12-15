import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseWalletService {
  final SupabaseClient _client = Supabase.instance.client;

  Future> getOrCreateWallet({
    required String userPhone,
    double initialBalance = 500.00,
  }) async {
    final existing = await _client
        .from('wallets')
        .select()
        .eq('user_phone', userPhone)
        .maybeSingle();

    if (existing != null) {
      return Map<String, dynamic>.from(existing);
    }

    final inserted = await _client
        .from('wallets')
        .insert({
          'user_phone': userPhone,
          'balance': initialBalance,
        })
        .select()
        .single();

    return Map<String, dynamic>.from(inserted);
  }

  Future<void> updatePinHash({
    required String userPhone,
    required String pinHash,
  }) async {
    await _client
        .from('wallets')
        .update({
          'pin_hash': pinHash,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('user_phone', userPhone);
  }

  Future<double> executeBalanceOperation({
    required String walletId,
    required String userPhone,
    required double currentBalance,
    required String type, // 'deposit' | 'withdraw'
    required double amount,
    required String note,
    required String notificationTitle,
    required String notificationMessage,
  }) async {
    final nextBalance =
        type == 'deposit' ? currentBalance + amount : currentBalance - amount;

    await _client
        .from('wallets')
        .update({
          'balance': nextBalance,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', walletId);

    await _client.from('wallet_transactions').insert({
      'wallet_id': walletId,
      'type': type,
      'amount': amount,
      'note': note,
    });

    await _client.from('wallet_notifications').insert({
      'user_phone': userPhone,
      'title': notificationTitle,
      'message': notificationMessage,
    });

    return nextBalance;
  }

  Future<List>> fetchTransactions(String walletId) async {
    final rows = await _client
        .from('wallet_transactions')
        .select()
        .eq('wallet_id', walletId)
        .order('created_at', ascending: false);

    return List>.from(rows);
  }

  Future<List>> fetchNotifications(String userPhone) async {
    final rows = await _client
        .from('wallet_notifications')
        .select()
        .eq('user_phone', userPhone)
        .order('created_at', ascending: false);

    return List>.from(rows);
  }
}
