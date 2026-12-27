import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../services/vault_service.dart';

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
  List<Map<String, dynamic>> _auditLogs = [];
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
        VaultService.getAuditLogs(),
        VaultService.getMissedMembers(
            DateTime.now().subtract(const Duration(days: 1))),
      ]);
      if (!mounted) return;
      setState(() {
        _profiles = results[0];
        _transactions = results[1];
        _reconciliations = results[2];
        _auditLogs = results[3];
        _missedYesterday = results[4];
      });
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

  double _dailyBurnRate() {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    double spent = 0;
    for (final tx in _transactions) {
      if (tx['type'] == 'expense') {
        final dt = DateTime.tryParse(tx['tx_date']?.toString() ?? '');
        if (dt != null && !dt.isBefore(weekAgo)) {
          spent += (tx['amount'] as num).toDouble();
        }
      }
    }
    return spent / 7.0;
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.##', 'en_US');
    final burn = _dailyBurnRate();
    final daysLeft = burn > 0 ? (widget.vaultBalance / burn).floor() : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة الأدمن الشاملة'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: AppTheme.gold,
          labelColor: AppTheme.gold,
          unselectedLabelColor: AppTheme.textMuted,
          tabs: const [
            Tab(text: 'الأفراد'),
            Tab(text: 'الحركات'),
            Tab(text: 'الجرد'),
            Tab(text: 'التعديلات'),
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
                  _buildMembersTab(fmt, burn, daysLeft),
                  _buildTransactionsTab(fmt),
                  _buildReconcileTab(fmt),
                  _buildAuditTab(),
                ],
              ),
            ),
    );
  }

  Widget _buildMembersTab(NumberFormat fmt, double burn, int? daysLeft) {
    final catMap = _categoryTotals();
    final totalSpent = catMap.values.fold<double>(0, (a, b) => a + b);
    final colors = [
      AppTheme.primary,
      AppTheme.gold,
      AppTheme.indigo,
      AppTheme.danger,
      Colors.cyan,
      Colors.pinkAccent,
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_missedYesterday.isNotEmpty)
          Card(
            color: AppTheme.danger.withValues(alpha: 0.14),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_rounded,
                      color: AppTheme.danger),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'لم يسجلوا أمس: ${_missedYesterday.map((e) => e['full_name']).join('، ')}',
                      style: const TextStyle(
                        color: AppTheme.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('معدل الصرف اليومي (آخر 7 أيام)',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                    Text(
                      '${fmt.format(burn)} ج.م / يوم',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('توقّع كفاية الخزنة',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 12)),
                    Text(
                      daysLeft == null ? '—' : '$daysLeft يوم تقريباً',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: (daysLeft ?? 30) < 7
                            ? AppTheme.danger
                            : AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (totalSpent > 0) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('توزيع المصاريف حسب التصنيف',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 170,
                    child: PieChart(
                      PieChartData(
                        sections: catMap.entries.toList().asMap().entries.map((e) {
                          final idx = e.key;
                          final entry = e.value;
                          final pct = (entry.value / totalSpent) * 100;
                          return PieChartSectionData(
                            value: entry.value,
                            color: colors[idx % colors.length],
                            title: '${pct.toStringAsFixed(0)}%',
                            radius: 56,
                            titleStyle: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: catMap.entries.toList().asMap().entries.map((e) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: colors[e.key % colors.length],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text('${e.value.key} (${fmt.format(e.value.value)})',
                              style: const TextStyle(fontSize: 12)),
                        ],
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        const Text('أرصدة جيوب الأسرة',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        ..._profiles.map((p) {
          final pocket = (p['pocket_balance'] as num).toDouble();
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppTheme.indigo.withValues(alpha: 0.2),
                child: Text(
                  (p['full_name'] as String).characters.first,
                  style: const TextStyle(
                      color: AppTheme.indigo, fontWeight: FontWeight.w900),
                ),
              ),
              title: Text(p['full_name'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                'آخر تسجيل: ${p['last_logged_date'] ?? 'لسه مسجلش'}',
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
              trailing: Text(
                '${fmt.format(pocket)} ج.م',
                style: const TextStyle(
                    fontWeight: FontWeight.w900, color: AppTheme.gold),
              ),
              onTap: () {
                setState(() => _selectedUserId = p['id'] as String);
                _tabs.animateTo(1);
                _loadAll();
              },
            ),
          );
        }),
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
        const SizedBox(height: 12),
        ..._transactions.map((tx) {
          final type = tx['type'] as String;
          final amount = (tx['amount'] as num).toDouble();
          final catName = tx['categories']?['name_ar'] as String?;
          return Card(
            child: ListTile(
              title: Text(
                '${tx['person_name']} — ${_typeLabel(type)}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                '${catName != null ? '$catName • ' : ''}${tx['note'] ?? ''} (${tx['tx_date']})',
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
              ),
              trailing: Text(
                '${fmt.format(amount)} ج',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: _typeColor(type),
                ),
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
            title: Text(
              'جرد: ${r['person_name']}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              'المسجل: ${fmt.format(r['expected_balance'])} | الفعلي: ${fmt.format(r['actual_pocket_balance'])}\n${r['note'] ?? ''}',
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
            isThreeLine: true,
            trailing: Text(
              diff == 0 ? 'مظبوط' : 'فرق ${fmt.format(diff.abs())} ج',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: diff == 0 ? AppTheme.primary : AppTheme.danger,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAuditTab() {
    if (_auditLogs.isEmpty) {
      return const Center(child: Text('لا توجد تعديلات أو حذف — السجل نظيف'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _auditLogs.length,
      itemBuilder: (_, i) {
        final log = _auditLogs[i];
        return Card(
          child: ListTile(
            leading: Icon(
              log['action'] == 'DELETE'
                  ? Icons.delete_forever_rounded
                  : Icons.edit_rounded,
              color: AppTheme.danger,
            ),
            title: Text('عملية: ${log['action']}'),
            subtitle: Text(
              'قديم: ${log['old_data']?['amount']} — جديد: ${log['new_data']?['amount'] ?? 'محذوف'}',
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ),
        );
      },
    );
  }

  String _typeLabel(String t) {
    switch (t) {
      case 'deposit':
        return 'إيداع للخزنة';
      case 'withdraw':
        return 'سحب للجيب';
      case 'expense':
        return 'مصروف';
      case 'return_to_vault':
        return 'إرجاع للخزنة';
      case 'reconcile_diff':
        return 'فرق جرد';
      case 'zero_spend':
        return 'مفيش مصاريف اليوم';
      default:
        return t;
    }
  }

  Color _typeColor(String t) {
    switch (t) {
      case 'deposit':
      case 'return_to_vault':
        return AppTheme.primary;
      case 'withdraw':
        return AppTheme.gold;
      case 'expense':
      case 'reconcile_diff':
        return AppTheme.danger;
      default:
        return AppTheme.textMuted;
    }
  }
}
