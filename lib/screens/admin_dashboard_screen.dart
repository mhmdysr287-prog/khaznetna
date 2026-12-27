import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/error_ar.dart';
import '../core/theme.dart';
import '../services/vault_service.dart';
import 'member_report_screen.dart';
import 'vault_audit_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final double vaultBalance;
  const AdminDashboardScreen({super.key, required this.vaultBalance});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  bool _loading = true;
  List<Map<String, dynamic>> _profiles = [];
  List<Map<String, dynamic>> _transactions = [];
  List<Map<String, dynamic>> _reconciliations = [];
  List<Map<String, dynamic>> _bills = [];
  List<Map<String, dynamic>> _buckets = [];
  List<Map<String, dynamic>> _missedYesterday = [];
  String? _selectedUserId;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        VaultService.getAllProfiles(),
        VaultService.getAllTransactions(userId: _selectedUserId),
        VaultService.getAllReconciliations(),
        VaultService.getBills(),
        VaultService.getBuckets(),
        VaultService.getMissedMembers(
            DateTime.now().subtract(const Duration(days: 1))),
      ]);
      if (!mounted) return;
      setState(() {
        _profiles = results[0];
        _transactions = results[1];
        _reconciliations = results[2];
        _bills = results[3];
        _buckets = results[4];
        _missedYesterday = results[5];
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

  Map<String, double> _categoryTotals() {
    final map = <String, double>{};
    for (final tx in _transactions) {
      if (tx['type'] == 'expense' || tx['type'] == 'reconcile_diff') {
        final cat = tx['categories']?['name_ar'] as String? ?? 'أخرى';
        map[cat] = (map[cat] ?? 0) + (tx['amount'] as num).toDouble();
      }
    }
    return map;
  }

  Future<void> _addBillDialog() async {
    final t = TextEditingController();
    final a = TextEditingController();
    final d = TextEditingController(text: '1');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة التزام شهري ثابت'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: t, decoration: const InputDecoration(labelText: 'الاسم (مثال: كهرباء / إنترنت)')),
            const SizedBox(height: 8),
            TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المبلغ (ج.م)')),
            const SizedBox(height: 8),
            TextField(controller: d, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'يوم الاستحقاق بالشهر')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(a.text) ?? 0;
              if (t.text.trim().isEmpty || amt <= 0) return;
              await VaultService.addBill(t.text.trim(), amt, int.tryParse(d.text) ?? 1);
              if (ctx.mounted) Navigator.pop(ctx);
              _loadAll();
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _addBucketDialog() async {
    final t = TextEditingController();
    final target = TextEditingController();
    final resv = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إنشاء حصّالة هدف'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: t, decoration: const InputDecoration(labelText: 'اسم الهدف (مثال: طوارئ / صيانة)')),
            const SizedBox(height: 8),
            TextField(controller: target, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المبلغ المستهدف')),
            const SizedBox(height: 8),
            TextField(controller: resv, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المحجوز حالياً')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              final tg = double.tryParse(target.text) ?? 0;
              if (t.text.trim().isEmpty || tg <= 0) return;
              await VaultService.addBucket(t.text.trim(), tg, double.tryParse(resv.text) ?? 0);
              if (ctx.mounted) Navigator.pop(ctx);
              _loadAll();
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##', 'en_US');
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة الأدمن'),
        actions: [
          IconButton(
            tooltip: 'جرد الخزنة بالمدة',
            icon: const Icon(Icons.assessment_outlined, color: AppTheme.primary),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VaultAuditScreen()),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppTheme.primary,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.textMuted,
          tabs: const [
            Tab(text: 'الأفراد'),
            Tab(text: 'الحركات'),
            Tab(text: 'الجرد'),
            Tab(text: 'الفواتير'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAll,
              child: TabBarView(
                controller: _tabs,
                children: [
                  _buildMembersTab(fmt),
                  _buildTransactionsTab(fmt),
                  _buildReconcileTab(fmt),
                  _buildBillsBucketsTab(fmt),
                ],
              ),
            ),
    );
  }

  Widget _buildMembersTab(NumberFormat fmt) {
    final catMap = _categoryTotals();
    final totalSpent = catMap.values.fold<double>(0, (a, b) => a + b);
    final colors = [AppTheme.primary, AppTheme.honey, AppTheme.sky, AppTheme.coral, Colors.teal];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: AppTheme.primarySoft,
          child: ListTile(
            leading: const Icon(Icons.inventory_2_outlined, color: AppTheme.primary),
            title: const Text('فتح جرد الخزنة الشامل (من تاريخ ← إلى تاريخ)',
                style: TextStyle(fontWeight: FontWeight.w800)),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const VaultAuditScreen()),
            ),
          ),
        ),
        if (_missedYesterday.isNotEmpty) ...[
          const SizedBox(height: 10),
          Card(
            color: AppTheme.coralSoft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'لم يسجلوا أمس: ${_missedYesterday.map((e) => e['full_name']).join('، ')}',
                style: const TextStyle(color: AppTheme.coral, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (totalSpent > 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('توزيع المصاريف', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 160,
                    child: PieChart(
                      PieChartData(
                        sections: catMap.entries.toList().asMap().entries.map((e) {
                          final pct = (e.value.value / totalSpent) * 100;
                          return PieChartSectionData(
                            value: e.value.value,
                            color: colors[e.key % colors.length],
                            title: '${pct.toStringAsFixed(0)}%',
                            radius: 52,
                            titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        const Text('أفراد الأسرة وأرصدة الجيوب',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        ..._profiles.map((p) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppTheme.skySoft,
                  child: Text(
                    (p['full_name'] as String).characters.first,
                    style: const TextStyle(color: AppTheme.sky, fontWeight: FontWeight.w900),
                  ),
                ),
                title: Text(p['full_name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('آخر تسجيل: ${p['last_logged_date'] ?? 'لسه مسجلش'}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                trailing: Text('${fmt.format(p['pocket_balance'])} ج',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: AppTheme.primary)),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MemberReportScreen(member: p),
                  ),
                ),
              ),
            )),
      ],
    );
  }

  Widget _buildTransactionsTab(NumberFormat fmt) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('الكل'),
                selected: _selectedUserId == null,
                onSelected: (_) {
                  setState(() => _selectedUserId = null);
                  _loadAll();
                },
              ),
              const SizedBox(width: 8),
              ..._profiles.map((p) => Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(p['full_name'] ?? ''),
                      selected: _selectedUserId == p['id'],
                      onSelected: (_) {
                        setState(() => _selectedUserId = p['id'] as String);
                        _loadAll();
                      },
                    ),
                  )),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ..._transactions.map((tx) {
          final cat = tx['categories']?['name_ar'] as String?;
          return Card(
            child: ListTile(
              title: Text('${tx['person_name']} — ${tx['type']}'),
              subtitle: Text('${cat != null ? '$cat • ' : ''}${tx['note'] ?? ''} (${tx['tx_date']})'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${fmt.format(tx['amount'])} ج',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.coral, size: 20),
                    onPressed: () async {
                      await VaultService.deleteTransactionSafe(tx['id'] as String);
                      _loadAll();
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildReconcileTab(NumberFormat fmt) {
    if (_reconciliations.isEmpty) {
      return const Center(child: Text('لا توجد تقارير جرد بعد'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _reconciliations.length,
      itemBuilder: (_, i) {
        final r = _reconciliations[i];
        final diff = (r['difference'] as num).toDouble();
        return Card(
          child: ListTile(
            title: Text('جرد: ${r['person_name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('المسجل: ${fmt.format(r['expected_balance'])} | الفعلي: ${fmt.format(r['actual_pocket_balance'])}\n${r['note'] ?? ''}'),
            isThreeLine: true,
            trailing: Text(
              diff == 0 ? 'مظبوط' : 'فرق ${fmt.format(diff.abs())} ج',
              style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: diff == 0 ? AppTheme.primary : AppTheme.coral),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBillsBucketsTab(NumberFormat fmt) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('الالتزامات الثابتة الشهرية',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            TextButton.icon(onPressed: _addBillDialog, icon: const Icon(Icons.add), label: const Text('إضافة')),
          ],
        ),
        ..._bills.map((b) => Card(
              child: ListTile(
                title: Text(b['title'] ?? ''),
                subtitle: Text('يوم الاستحقاق: ${b['due_day']}'),
                trailing: Text('${fmt.format(b['amount'])} ج',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: AppTheme.coral)),
              ),
            )),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('الحصّالات / الأهداف المحجوزة',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            TextButton.icon(onPressed: _addBucketDialog, icon: const Icon(Icons.add), label: const Text('إضافة')),
          ],
        ),
        ..._buckets.map((bk) {
          final target = (bk['target_amount'] as num).toDouble();
          final resv = (bk['reserved_amount'] as num).toDouble();
          return Card(
            child: ListTile(
              title: Text(bk['title'] ?? ''),
              subtitle: LinearProgressIndicator(
                value: target > 0 ? (resv / target).clamp(0, 1) : 0,
                backgroundColor: AppTheme.surfaceSoft,
                color: AppTheme.primary,
              ),
              trailing: Text('${fmt.format(resv)} / ${fmt.format(target)} ج',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          );
        }),
      ],
    );
  }
}
