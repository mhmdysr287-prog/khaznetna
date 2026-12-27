import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme.dart';
import '../services/notification_service.dart';
import '../services/vault_service.dart';
import '../widgets/vault_3d_widget.dart';
import 'admin_dashboard_screen.dart';
import 'auth_screen.dart';
import 'reconcile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _profile;
  double _vaultBalance = 0;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _myTx = [];
  bool _loading = true;
  int _pulseTrigger = 0;
  bool _missedYesterday = false;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
    _loadData();
    NotificationService.scheduleDailyReminder();
  }

  Future<void> _checkBiometric() async {
    final prefs = await SharedPreferences.getInstance();
    final lockEnabled = prefs.getBool('biometric_lock') ?? false;
    if (!lockEnabled) return;
    final auth = LocalAuthentication();
    try {
      final canCheck = await auth.canCheckBiometrics;
      if (canCheck) {
        final ok = await auth.authenticate(
          localizedReason: 'افتح خزنتنا بالبصمة لحماية خصوصيتك',
        );
        if (!ok && mounted) {
          SystemNavigator.pop();
        }
      }
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final profile = await VaultService.getMyProfile();
      final vault = await VaultService.getVaultBalance();
      final cats = await VaultService.getCategories();
      final txs = await VaultService.getMyTransactions();

      final yesterday = DateTime.now()
          .subtract(const Duration(days: 1))
          .toIso8601String()
          .split('T')
          .first;
      final loggedYesterday = txs.any((t) => t['tx_date'] == yesterday);

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _vaultBalance = vault;
        _categories = cats;
        _myTx = txs;
        _missedYesterday = !loggedYesterday;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ تحميل البيانات: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openTxSheet(String type, String title) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String? catId = _categories.isNotEmpty ? _categories.first['id'] as String : null;
    DateTime pickedDate = DateTime.now();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: amountCtrl,
                    autofocus: true,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'المبلغ (ج.م)',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                  ),
                  if (type == 'expense') ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: catId,
                      decoration: const InputDecoration(labelText: 'التصنيف'),
                      items: _categories
                          .map((c) => DropdownMenuItem(
                                value: c['id'] as String,
                                child: Text(c['name_ar'] as String),
                              ))
                          .toList(),
                      onChanged: (v) => setSheet(() => catId = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة (مثال: عيش ولبن)',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('التاريخ: ${DateFormat('yyyy-MM-dd').format(pickedDate)}'),
                      TextButton(
                        onPressed: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime.now().subtract(const Duration(days: 60)),
                            lastDate: DateTime.now(),
                            initialDate: pickedDate,
                          );
                          if (d != null) setSheet(() => pickedDate = d);
                        },
                        child: const Text('تغيير اليوم'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () async {
                        final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                        if (amount <= 0) return;
                        try {
                          await VaultService.performTransaction(
                            type: type,
                            amount: amount,
                            categoryId: type == 'expense' ? catId : null,
                            note: noteCtrl.text.trim(),
                            txDate: pickedDate,
                          );
                          HapticFeedback.heavyImpact();
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(e.toString()),
                                backgroundColor: AppTheme.danger,
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('تأكيد وحفظ',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (ok == true) {
      setState(() => _pulseTrigger++);
      await _loadData();
    }
  }

  Future<void> _markZeroSpend() async {
    await VaultService.performTransaction(
      type: 'zero_spend',
      amount: 0,
      note: 'لا توجد مصاريف اليوم',
    );
    HapticFeedback.lightImpact();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم تأكيد: مفيش مصاريف النهاردة')),
    );
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _profile?['role'] == 'admin';
    final name = _profile?['full_name'] as String? ?? 'أهلاً';
    final pocket = (_profile?['pocket_balance'] as num?)?.toDouble() ?? 0;
    final fmt = NumberFormat('#,##0.##', 'en_US');

    return Scaffold(
      appBar: AppBar(
        title: Text('خزنتنا • $name'),
        actions: [
          if (isAdmin)
            IconButton(
              tooltip: 'لوحة الأدمن',
              icon: const Icon(Icons.admin_panel_settings_rounded,
                  color: AppTheme.gold),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AdminDashboardScreen(vaultBalance: _vaultBalance),
                  ),
                ).then((_) => _loadData());
              },
            ),
          IconButton(
            tooltip: 'تفعيل/إلغاء البصمة',
            icon: const Icon(Icons.fingerprint_rounded),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              final curr = prefs.getBool('biometric_lock') ?? false;
              await prefs.setBool('biometric_lock', !curr);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(!curr
                      ? 'تم تفعيل قفل البصمة عند الفتح'
                      : 'تم إلغاء قفل البصمة'),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'تسجيل خروج',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () async {
              await VaultService.signOut();
              if (!mounted) return;
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const AuthScreen()),
              );
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_missedYesterday)
                    Card(
                      color: AppTheme.gold.withValues(alpha: 0.14),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded,
                                color: AppTheme.gold),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'ملاحظة: يوم أمس لم يتم التسجيل فيه — اضغط على أي عملية واختر تاريخ أمس لو نسيت.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Vault3DWidget(
                    balance: _vaultBalance,
                    referenceMax: _vaultBalance > 10000 ? _vaultBalance : 10000,
                    pulseTrigger: _pulseTrigger,
                    isAdmin: isAdmin,
                  ),
                  const SizedBox(height: 16),
                  // Personal Pocket Balance Card
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E1B4B), Color(0xFF131B2E)],
                      ),
                      border: Border.all(
                          color: AppTheme.indigo.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('الرصيد المفروض في جيبك',
                                style: TextStyle(
                                    color: AppTheme.textMuted, fontSize: 13)),
                            const SizedBox(height: 4),
                            Text(
                              '${fmt.format(pocket)} ج.م',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () async {
                            final changed = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ReconcileScreen(expectedPocket: pocket),
                              ),
                            );
                            if (changed == true) _loadData();
                          },
                          icon: const Icon(Icons.fact_check_rounded),
                          label: const Text('جرد جيبي'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.0,
                    children: [
                      _actionBtn(
                        'سحب من الخزنة',
                        Icons.arrow_downward_rounded,
                        AppTheme.gold,
                        () => _openTxSheet('withdraw', 'سحب من الخزنة لجيبي'),
                      ),
                      _actionBtn(
                        'تسجيل مصروف',
                        Icons.shopping_bag_rounded,
                        AppTheme.danger,
                        () => _openTxSheet('expense', 'تسجيل مصروف من جيبي'),
                      ),
                      _actionBtn(
                        'إرجاع باقي',
                        Icons.undo_rounded,
                        AppTheme.primary,
                        () => _openTxSheet(
                            'return_to_vault', 'إرجاع باقي من جيبي للخزنة'),
                      ),
                      _actionBtn(
                        'مفيش مصاريف اليوم',
                        Icons.check_circle_outline_rounded,
                        AppTheme.indigo,
                        _markZeroSpend,
                      ),
                    ],
                  ),
                  if (isAdmin) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.gold,
                          foregroundColor: Colors.black,
                        ),
                        onPressed: () =>
                            _openTxSheet('deposit', 'إيداع راتب للخزنة'),
                        icon: const Icon(Icons.add_card_rounded),
                        label: const Text(
                          'إيداع راتب / مبلغ جديد في الخزنة',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const Text(
                    'سجل حركاتي الخاصة (سري ومخفي عن الباقين)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  if (_myTx.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(
                          child: Text('لسه مسجلتش أي حركة — ابدأ بأول سحب أو مصروف'),
                        ),
                      ),
                    )
                  else
                    ..._myTx.map((tx) {
                      final type = tx['type'] as String;
                      final cat = tx['categories']?['name_ar'] as String?;
                      return Card(
                        child: ListTile(
                          title: Text(
                            _txTitle(type, cat),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${tx['note'] ?? ''} • ${tx['tx_date']}',
                            style: const TextStyle(
                                color: AppTheme.textMuted, fontSize: 12),
                          ),
                          trailing: Text(
                            '${fmt.format(tx['amount'])} ج',
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }

  Widget _actionBtn(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _txTitle(String type, String? cat) {
    switch (type) {
      case 'deposit':
        return 'إيداع للخزنة';
      case 'withdraw':
        return 'سحب من الخزنة لجيبي';
      case 'expense':
        return cat != null ? 'مصروف • $cat' : 'مصروف';
      case 'return_to_vault':
        return 'إرجاع باقي للخزنة';
      case 'reconcile_diff':
        return 'تسوية فرق الجرد';
      case 'zero_spend':
        return 'يوم بدون مصاريف';
      default:
        return type;
    }
  }
}
