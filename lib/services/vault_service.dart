import 'package:supabase_flutter/supabase_flutter.dart';

class VaultService {
  static SupabaseClient get _db => Supabase.instance.client;
  static User? get currentUser => _db.auth.currentUser;

  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) =>
      _db.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'full_name': fullName.trim()},
      );

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) =>
      _db.auth.signInWithPassword(email: email.trim(), password: password);

  static Future<void> signOut() => _db.auth.signOut();

  static Future<Map<String, dynamic>?> getMyProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    return await _db.from('profiles').select().eq('id', uid).maybeSingle();
  }

  static Future<double> getVaultBalance() async {
    final res = await _db.from('vault').select('balance').eq('id', 1).single();
    return (res['balance'] as num).toDouble();
  }

  static Future<List<Map<String, dynamic>>> getCategories() async {
    final res = await _db.from('categories').select().order('sort_order');
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getFamilyNames() async {
    final res = await _db.rpc('list_family_names');
    return List<Map<String, dynamic>>.from(res as List);
  }

  static Future<List<Map<String, dynamic>>> getBills() async {
    final res = await _db.from('recurring_bills').select().eq('is_active', true);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<void> addBill(String title, double amount, int dueDay) =>
      _db.from('recurring_bills').insert({
        'title': title,
        'amount': amount,
        'due_day': dueDay,
      });

  static Future<List<Map<String, dynamic>>> getBuckets() async {
    final res = await _db.from('savings_buckets').select();
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<void> addBucket(String title, double target, double reserved) =>
      _db.from('savings_buckets').insert({
        'title': title,
        'target_amount': target,
        'reserved_amount': reserved,
      });

  static Future<Map<String, dynamic>> performTransaction({
    required String type,
    required double amount,
    String? categoryId,
    String? note,
    DateTime? txDate,
  }) async {
    final dateStr = (txDate ?? DateTime.now()).toIso8601String().split('T').first;
    final res = await _db.rpc('perform_transaction', params: {
      'p_type': type,
      'p_amount': amount,
      'p_category_id': categoryId,
      'p_note': note,
      'p_tx_date': dateStr,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<void> transferBetweenPockets({
    required String toUserId,
    required double amount,
    String note = 'تحويل بين فردين',
  }) async {
    await _db.rpc('transfer_between_pockets', params: {
      'p_to_user_id': toUserId,
      'p_amount': amount,
      'p_note': note,
    });
  }

  static Future<Map<String, dynamic>> performReconciliation({
    required double actualPocket,
    String note = 'جرد دوري',
    bool recordDiff = true,
  }) async {
    final res = await _db.rpc('perform_reconciliation', params: {
      'p_actual_pocket': actualPocket,
      'p_note': note,
      'p_record_diff_as_expense': recordDiff,
    });
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<List<Map<String, dynamic>>> getMyTransactions() async {
    final uid = currentUser?.id;
    if (uid == null) return [];
    final res = await _db
        .from('transactions')
        .select('*, categories(name_ar, color_hex)')
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(120);
    return List<Map<String, dynamic>>.from(res);
  }

  // ---- Admin Only ----
  static Future<List<Map<String, dynamic>>> getAllProfiles() async {
    final res = await _db.from('profiles').select().order('full_name');
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getAllTransactions({String? userId}) async {
    var q = _db.from('transactions').select('*, categories(name_ar, color_hex)');
    if (userId != null) q = q.eq('user_id', userId);
    final res = await q.order('created_at', ascending: false).limit(300);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getTransactionsInRange(
      DateTime from, DateTime to) async {
    final f = from.toIso8601String().split('T').first;
    final t = to.toIso8601String().split('T').first;
    final res = await _db
        .from('transactions')
        .select('*, categories(name_ar, color_hex)')
        .gte('tx_date', f)
        .lte('tx_date', t)
        .order('tx_date', ascending: false)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }


  static Future<List<Map<String, dynamic>>> getMemberTransactionsInRange(
      String userId, DateTime from, DateTime to) async {
    final f = from.toIso8601String().split('T').first;
    final t = to.toIso8601String().split('T').first;
    final res = await _db
        .from('transactions')
        .select('*, categories(name_ar, color_hex)')
        .eq('user_id', userId)
        .gte('tx_date', f)
        .lte('tx_date', t)
        .order('tx_date', ascending: false)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<Map<String, dynamic>> getVaultAudit(DateTime from, DateTime to) async {
    final f = from.toIso8601String().split('T').first;
    final t = to.toIso8601String().split('T').first;
    final res = await _db.rpc('get_vault_audit', params: {'p_from': f, 'p_to': t});
    return Map<String, dynamic>.from(res as Map);
  }

  static Future<void> deleteTransactionSafe(String id) =>
      _db.rpc('delete_transaction_safe', params: {'p_tx_id': id});

  static Future<List<Map<String, dynamic>>> getAllReconciliations() async {
    final res = await _db
        .from('reconciliations')
        .select()
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getAuditLogs() async {
    final res = await _db
        .from('audit_logs')
        .select()
        .order('created_at', ascending: false)
        .limit(100);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getMissedMembers(DateTime date) async {
    final dateStr = date.toIso8601String().split('T').first;
    final res = await _db.rpc('get_missed_members', params: {'p_date': dateStr});
    return List<Map<String, dynamic>>.from(res as List);
  }
}
