import 'package:supabase_flutter/supabase_flutter.dart';

class VaultService {
  static SupabaseClient get _db => Supabase.instance.client;

  static User? get currentUser => _db.auth.currentUser;

  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String fullName,
  }) {
    return _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
    );
  }

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) {
    return _db.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  static Future<void> signOut() => _db.auth.signOut();

  static Future<Map<String, dynamic>?> getMyProfile() async {
    final uid = currentUser?.id;
    if (uid == null) return null;
    final res = await _db.from('profiles').select().eq('id', uid).maybeSingle();
    return res;
  }

  static Future<double> getVaultBalance() async {
    final res = await _db.from('vault').select('balance').eq('id', 1).single();
    return (res['balance'] as num).toDouble();
  }

  static Future<List<Map<String, dynamic>>> getCategories() async {
    final res = await _db
        .from('categories')
        .select()
        .order('sort_order', ascending: true);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<Map<String, dynamic>> performTransaction({
    required String type,
    required double amount,
    String? categoryId,
    String? note,
    DateTime? txDate,
  }) async {
    final dateStr = txDate != null
        ? txDate.toIso8601String().split('T').first
        : DateTime.now().toIso8601String().split('T').first;

    final res = await _db.rpc('perform_transaction', params: {
      'p_type': type,
      'p_amount': amount,
      'p_category_id': categoryId,
      'p_note': note,
      'p_tx_date': dateStr,
    });
    return Map<String, dynamic>.from(res as Map);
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
        .limit(80);
    return List<Map<String, dynamic>>.from(res);
  }

  // ---- Admin-Only Queries (enforced by PostgreSQL RLS) ----
  static Future<List<Map<String, dynamic>>> getAllProfiles() async {
    final res = await _db
        .from('profiles')
        .select()
        .order('role', ascending: true)
        .order('full_name', ascending: true);
    return List<Map<String, dynamic>>.from(res);
  }

  static Future<List<Map<String, dynamic>>> getAllTransactions({
    String? userId,
  }) async {
    var query = _db
        .from('transactions')
        .select('*, categories(name_ar, color_hex)');
    if (userId != null) {
      query = query.eq('user_id', userId);
    }
    final res = await query.order('created_at', ascending: false).limit(250);
    return List<Map<String, dynamic>>.from(res);
  }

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
