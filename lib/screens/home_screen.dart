import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/barakah_texts.dart';
import '../core/error_ar.dart';
import '../core/theme.dart';
import '../services/notification_service.dart';
import '../services/sound_service.dart';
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
  double _reservedTotal = 0;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _myTx = [];
  List<Map<String, dynamic>> _family = [];
  bool _loading = true;
  int _pulseTrigger = 0;
  int _duaIndex = 0;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
    _loadData();
    NotificationService.scheduleDailyReminder();
  }

  Future<void> _checkBiometric() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool('biometric_lock') ?? false)) return;
    final auth = LocalAuthentication();
    try {
      if (await auth.canCheckBiometrics) {
        final ok = await auth.authenticate(
          localizedReason: 'افتح خزنتنا بالبصمة لحماية خصوصيتك',
        );
        if (!ok && mounted) SystemNavigator.pop();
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
      double reserved = 0;
      try {
        final bills = await VaultService.getBills();
        final buckets = await VaultService.getBuckets();
        reserved = bills.fold<double>(0, (s, b) => s + (b['amount'] as num).toDouble()) +
            buckets.fold<double>(0, (s, b) => s + (b['reserved_amount'] as num).toDouble());
      } catch (_) {}
      List<Map<String, dynamic>> fam = [];
      try {
        fam = await VaultService.getFamilyNames();
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _vaultBalance = vault;
        _reservedTotal = reserved;
        _categories = cats;
        _myTx = txs;
        _family = fam;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatArabicError(e)), backgroundColor: AppTheme.coral),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildWeekStrip() {
    final days = List.generate(7, (i) => DateTime.now().subtract(Duration(days: 6 - i)));
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: days.map((d) {
            final ds = d.toIso8601String().split('T').first;
            final dayTxs = _myTx.where((t) => t['tx_date'] == ds).toList();
            final hasReal = dayTxs.any((t) => t['type'] != 'zero_spend');
            final hasZero = dayTxs.any((t) => t['type'] == 'zero_spend');
            final color = hasReal
                ? AppTheme.primary
                : (hasZero ? AppTheme.textMuted : AppTheme.coral);
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openTxSheet('expense', 'تسجيل ليوم ${d.day}/${d.month}', initialDate: d),
              child: Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 1.5),
                    ),
                    child: Center(
                      child: Icon(
                        hasReal
                            ? Icons.check_rounded
                            : (hasZero ? Icons.remove_rounded : Icons.priority_high_rounded),
                        size: 14,
                        color: color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${d.day}/${d.month}', style: const TextStyle(fontSize: 10, color: AppTheme.textMuted)),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _openTxSheet(String type, String title, {DateTime? initialDate}) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String? catId = _categories.isNotEmpty ? _categories.first['id'] as String : null;
    DateTime pickedDate = initialDate ?? DateTime.now();
    final quickAmounts = [20, 50, 100, 200, 500];

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: quickAmounts
                    .map((v) => ActionChip(
                          label: Text('$v ج'),
                          onPressed: () => setSheet(() => amountCtrl.text = '$v'),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'المبلغ (ج.م)',
                  prefixIcon: Icon(Icons.payments_outlined),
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
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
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
                      if (type == 'deposit') {
                        SoundService.playEda3();
                      } else if (type == 'withdraw') {
                        SoundService.playSahb();
                      } else if (type == 'expense') {
                        SoundService.playMasrafi();
                      } else if (type == 'return_to_vault') {
                        SoundService.playBaqi();
                      } else {
                        SoundService.playSuccess();
                      }
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(formatArabicError(e)), backgroundColor: AppTheme.coral),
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
        ),
      ),
    );

    if (ok == true) {
      setState(() => _pulseTrigger++);
      await _loadData();
    }
  }

  Future<void> _openTransferSheet() async {
    final myId = VaultService.currentUser?.id;
    final others = _family.where((f) => f['id'] != myId).toList();
    if (others.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('مفيش أفراد تانيين مسجلين لسه')),
      );
      return;
    }
    String toId = others.first['id'] as String;
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تحويل مباشر من جيبي لفرد تاني',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: toId,
                decoration: const InputDecoration(labelText: 'تحويل إلى'),
                items: others
                    .map((f) => DropdownMenuItem(
                          value: f['id'] as String,
                          child: Text(f['full_name'] as String),
                        ))
                    .toList(),
                onChanged: (v) => setSheet(() => toId = v!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'المبلغ (ج.م)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'سبب التحويل'),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () async {
                    final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                    if (amt <= 0) return;
                    try {
                      await VaultService.transferBetweenPockets(
                        toUserId: toId, amount: amt, note: noteCtrl.text.trim());
                      SoundService.playSalfa();
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(formatArabicError(e)), backgroundColor: AppTheme.coral),
                        );
                      }
                    }
                  },
                  child: const Text('تأكيد التحويل'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) _loadData();
  }

  Future<void> _markZeroSpend() async {
    await VaultService.performTransaction(
      type: 'zero_spend',
      amount: 0,
      note: 'لا توجد مصاريف اليوم',
    );
    SoundService.playSuccess();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تمام! تم تسجيل يوم بدون مصاريف')),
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
              icon: const Icon(Icons.dashboard_customize_rounded, color: AppTheme.primary),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminDashboardScreen(vaultBalance: _vaultBalance),
                ),
              ).then((_) => _loadData()),
            ),
          IconButton(
            tooltip: 'تشغيل/كتم الصوت',
            icon: Icon(SoundService.enabled ? Icons.volume_up_rounded : Icons.volume_off_rounded),
            onPressed: () async {
              final on = await SoundService.toggle();
              if (!mounted) return;
              setState(() {});
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(on ? 'تم تشغيل المؤثرات الصوتية' : 'تم كتم المؤثرات الصوتية')),
              );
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
                SnackBar(content: Text(!curr ? 'تم تفعيل قفل البصمة' : 'تم إلغاء قفل البصمة')),
              );
            },
          ),
          IconButton(
            tooltip: 'خروج',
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
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      SoundService.playTap();
                      setState(() => _duaIndex = (_duaIndex + 1) % BarakahTexts.items.length);
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.honeySoft,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppTheme.honey.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.auto_awesome_rounded, color: AppTheme.honey, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              BarakahTexts.items[_duaIndex],
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textMain,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _buildWeekStrip(),
                  const SizedBox(height: 10),
                  Vault3DWidget(
                    balance: _vaultBalance,
                    reservedAmount: _reservedTotal,
                    referenceMax: _vaultBalance > 10000 ? _vaultBalance : 10000,
                    pulseTrigger: _pulseTrigger,
                    isAdmin: isAdmin,
                  ),
                  const SizedBox(height: 14),
                  Card(
                    color: AppTheme.skySoft,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('في جيبك الآن',
                                  style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
                              Text(
                                '${fmt.format(pocket)} ج.م',
                                style: const TextStyle(
                                    fontSize: 28, fontWeight: FontWeight.w900, color: AppTheme.sky),
                              ),
                            ],
                          ),
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              final ok = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ReconcileScreen(expectedPocket: pocket),
                                ),
                              );
                              if (ok == true) _loadData();
                            },
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('جرد جيبي'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.05,
                    children: [
                      _btn('سحب من الخزنة', Icons.south_rounded, AppTheme.honey, AppTheme.honeySoft,
                          () => _openTxSheet('withdraw', 'سحب من الخزنة لجيبي')),
                      _btn('تسجيل مصروف', Icons.shopping_bag_outlined, AppTheme.coral, AppTheme.coralSoft,
                          () => _openTxSheet('expense', 'تسجيل مصروف من جيبي')),
                      _btn('إرجاع باقي', Icons.undo_rounded, AppTheme.primary, AppTheme.primarySoft,
                          () => _openTxSheet('return_to_vault', 'إرجاع باقي للخزنة')),
                      _btn('تحويل لفرد تاني', Icons.swap_horiz_rounded, AppTheme.sky, AppTheme.skySoft,
                          _openTransferSheet),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _markZeroSpend,
                      icon: const Icon(Icons.check_circle_outline_rounded, color: AppTheme.primary),
                      label: const Text('مفيش مصاريف النهاردة',
                          style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _openTxSheet('deposit', 'إيداع مبلغ جديد في الخزنة'),
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      label: const Text('إيداع مبلغ جديد في الخزنة',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('سجل حركاتي الخاصة (سري ومخفي عن الباقين)',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  if (_myTx.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: Text('لسه مسجلتش أي حركة')),
                      ),
                    )
                  else
                    ..._myTx.map((tx) {
                      final cat = tx['categories']?['name_ar'] as String?;
                      return Card(
                        child: ListTile(
                          title: Text('${tx['type']} ${cat != null ? '• $cat' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('${tx['note'] ?? ''} • ${tx['tx_date']}'),
                          trailing: Text('${fmt.format(tx['amount'])} ج',
                              style: const TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }

  Widget _btn(String label, IconData icon, Color fg, Color bg, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: fg.withValues(alpha: 0.3)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 12.5),
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
