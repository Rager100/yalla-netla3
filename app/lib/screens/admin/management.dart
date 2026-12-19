import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/tr.dart';
import '../../models/models.dart';
import '../../theme/yalla_theme.dart';
import '../../utils/logic.dart' show normalizeArabic;
import '../../widgets/moderation.dart';

class ManagementPanel extends StatelessWidget {
  const ManagementPanel(
      {super.key,
      required this.data,
      required this.retry,
      required this.venues,
      required this.selected,
      required this.select});
  final Future<Map<String, dynamic>> data;
  final VoidCallback retry;
  final List<Place> venues;
  final String? selected;
  final ValueChanged<String> select;
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (context, s) {
        final values = s.data;
        final pending = values?['by_place'] as Map? ?? {};
        final stats = {
          'users': isEn ? 'Members' : 'المستخدمين',
          'new_users': isEn ? 'New · 7 days' : 'جدد خلال أسبوع',
          'places': isEn ? 'Active venues' : 'أماكن نشطة',
          'unassigned': isEn ? 'No owner' : 'بدون مالك',
          'today': isEn ? 'Bookings today' : 'حجوزات اليوم',
          'pending': isEn ? 'Pending' : 'بانتظار التأكيد',
          'redeemed': isEn ? 'Redeemed · 7d' : 'استبدالات الأسبوع',
          'reports': isEn ? 'Open reports' : 'بلاغات مفتوحة'
        };
        return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (s.hasError)
                TextButton(onPressed: retry, child: Text(isEn ? 'Retry overview' : 'إعادة تحميل الإحصائيات'))
              else if (values == null)
                const LinearProgressIndicator()
              else
                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: const Color(0xff0b278b), borderRadius: BorderRadius.circular(24)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(isEn ? 'Outly  /  Overview' : 'اوتلي  /  نظرة عامة',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                          builder: (_, box) => Wrap(runSpacing: 16, children: [
                                for (final e in stats.entries)
                                  SizedBox(
                                      width: box.maxWidth / (box.maxWidth > 540 ? 4 : 2),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Text('${values[e.key]}',
                                            style: const TextStyle(
                                                color: Color(0xffe8ff76),
                                                fontSize: 25,
                                                fontWeight: FontWeight.w800)),
                                        Text(e.value,
                                            style: const TextStyle(color: Colors.white, fontSize: 13))
                                      ]))
                              ])),
                      if ((values['urgent'] ?? 0) > 0)
                        Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                                isEn
                                    ? "${values['urgent']} reports open for 20+ hours"
                                    : "${values['urgent']} بلاغ مفتوح من 20 ساعة أو أكثر",
                                style: const TextStyle(color: Colors.white)))
                    ])),
              const SizedBox(height: 10),
              const SafetyListButton(admin: true),
              ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: Text(isEn ? 'Owners and staff' : 'المالكين والموظفين'),
                  onTap: () async {
                    await context.push(Uri(
                            path: '/account/admin',
                            queryParameters: selected == null ? null : {'venue': selected})
                        .toString());
                    if (context.mounted) retry();
                  }),
              if (venues.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: OutlinedButton.icon(
                        icon: const Icon(Icons.storefront),
                        label: Text(venues.where((v) => v.id == selected).firstOrNull?.name ??
                            (isEn ? 'Find a venue' : 'اختار مكان من الدليل')),
                        onPressed: () async {
                          final sorted = [...venues]
                            ..sort((a, b) => ((pending[b.id] ?? 0) as int).compareTo(pending[a.id] ?? 0));
                          var query = '';
                          final id = await showModalBottomSheet<String>(
                              context: context,
                              useSafeArea: true,
                              isScrollControlled: true,
                              builder: (c) => StatefulBuilder(builder: (c, update) {
                                    final results = sorted
                                        .where((v) => normalizeArabic('${v.name} ${v.area}')
                                            .contains(normalizeArabic(query)))
                                        .toList();
                                    return Padding(
                                        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
                                        child: SizedBox(
                                            height: MediaQuery.sizeOf(c).height * .72,
                                            child: Column(children: [
                                              Padding(
                                                  padding: const EdgeInsets.all(16),
                                                  child: TextField(
                                                      decoration: InputDecoration(
                                                          prefixIcon: const Icon(Icons.search),
                                                          hintText: isEn ? 'Find a venue' : 'ابحث عن مكان'),
                                                      onChanged: (v) =>
                                                          update(() => query = v.trim().toLowerCase()))),
                                              if (results.isEmpty)
                                                Text(isEn ? 'No matches' : 'ماكو نتائج', style: Txt.body),
                                              Expanded(
                                                  child: ListView.builder(
                                                      itemCount: results.length,
                                                      itemBuilder: (_, i) {
                                                        final v = results[i];
                                                        final n = pending[v.id] ?? 0;
                                                        return ListTile(
                                                            selected: v.id == selected,
                                                            title: Text(v.name),
                                                            subtitle: n == 0
                                                                ? Text(v.area)
                                                                : Text(isEn
                                                                    ? '$n pending bookings'
                                                                    : '$n حجز بانتظار التأكيد'),
                                                            onTap: () => Navigator.pop(c, v.id));
                                                      }))
                                            ])));
                                  }));
                          if (id != null && context.mounted) select(id);
                        }))
            ]));
      });
}
