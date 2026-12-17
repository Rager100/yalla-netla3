import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../models/models.dart';
import '../theme/app_icons.dart';
import '../l10n/tr.dart';
import 'yalla_widgets.dart';

const reasons = {'spam': 'رسائل مزعجة', 'offensive': 'محتوى مسيء', 'false': 'معلومات مضللة', 'other': 'سبب آخر'};
const safetyNote = 'للإبلاغ عن إساءة، اضغط (…) على التقييم. نتعامل مع البلاغات خلال 24 ساعة.';

// Invalidate already mounted tabs as well as the current screen.
final _changes = ValueNotifier<int>(0);
mixin RefreshReviews<T extends StatefulWidget> on State<T> {
  void reloadReviews();
  @override
  void initState() {
    super.initState();
    _changes.addListener(reloadReviews);
  }

  @override
  void dispose() {
    _changes.removeListener(reloadReviews);
    super.dispose();
  }
}

class SafetyMenu extends StatelessWidget {
  final Review review;
  final bool reply;
  final Color? color;
  const SafetyMenu(this.review, {super.key, this.reply = false, this.color});
  @override
  Widget build(BuildContext context) {
    final id = reply ? review.reply?.authorId : review.userId;
    final name = reply ? tr('صاحب الرد') : review.authorName;
    if (id == null || id == repoOf(context).currentUser?.id) return const SizedBox.shrink();
    return IconButton(
        icon: const Icon(AppIcons.ellipsis),
        color: color,
        tooltip: tr('خيارات المحتوى'),
        onPressed: () async {
          if (!await requireSignIn(context) || !context.mounted) return;
          final repo = repoOf(context);
          final choice = await showAppSheet<String>(context,
              title: name,
              builder: (c) => Column(children: [
                    ListTile(title: Text(tr('إبلاغ')), onTap: () => Navigator.pop(c, 'report')),
                    ListTile(title: Text(trf('حظر {0}', [name])), onTap: () => Navigator.pop(c, 'block')),
                  ]));
          if (!context.mounted || choice == null) return;
          try {
            if (choice == 'block') {
              if (!await confirmDestructive(context,
                  title: trf('حظر {0}؟', [name]),
                  action: tr('حظر'),
                  message: tr('راح تختفي تقييماته وردوده وتنلغي المتابعة بينكم.'))) return;
              await repo.blockUser(id);
              _changes.value++;
            } else {
              final draft = await showAppSheet<(String, String)>(context, title: tr('إبلاغ'), builder: (_) => const ReportForm());
              if (draft == null) return;
              await repo.reportContent(review.id, reply, draft.$1, draft.$2);
              if (context.mounted) toast(context, tr('شكراً، نراجع بلاغك خلال 24 ساعة.'));
            }
          } catch (e) {
            if (context.mounted) {
              if (e is PostgrestException && e.code == '23505') {
                toast(context, tr('سبق وقدّمت هذا البلاغ.'));
              } else {
                toastError(context, e);
              }
            }
          }
        });
  }
}

class ReportForm extends StatefulWidget {
  const ReportForm({super.key});
  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  String? reason;
  String notes = '';
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in reasons.entries)
          ListTile(
              selected: r.key == reason,
              leading: Icon(reason == r.key ? Icons.radio_button_checked : Icons.radio_button_off),
              title: Text(tr(r.value)),
              onTap: () => setState(() => reason = r.key)),
        TextField(
            maxLength: 500, maxLines: 3, decoration: InputDecoration(labelText: tr('تفاصيل اختيارية')), onChanged: (v) => notes = v.trim()),
        FilledButton(onPressed: reason == null ? null : () => Navigator.pop(context, (reason!, notes)), child: Text(tr('إرسال البلاغ'))),
      ]);
}

class SafetyLinks extends StatelessWidget {
  const SafetyLinks({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        Text(tr(safetyNote), style: Theme.of(context).textTheme.bodySmall),
        TextButton(
            onPressed: () async {
              if (!await launchUrl(Uri(scheme: 'mailto', path: AppConfig.supportEmail)) && context.mounted)
                toast(context, AppConfig.supportEmail);
            },
            child: Text(tr('تواصل ويانا'))),
      ]);
}

class SafetyListButton extends StatelessWidget {
  final bool admin;
  const SafetyListButton({super.key, this.admin = false});
  @override
  Widget build(BuildContext context) {
    final title = admin ? tr('بلاغات المحتوى') : tr('المستخدمون المحظورون');
    return Material(
        type: MaterialType.transparency,
        child: ListTile(
            title: Text(title),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showAppSheet<void>(context, title: title, builder: (_) => _SafetyList(admin))));
  }
}

class _SafetyList extends StatefulWidget {
  final bool admin;
  const _SafetyList(this.admin);
  @override
  State<_SafetyList> createState() => _SafetyListState();
}

class _SafetyListState extends State<_SafetyList> {
  late Future<List<Map<String, dynamic>>> rows = load();
  Future<List<Map<String, dynamic>>> load() => repoOf(context).safetyItems(widget.admin);
  bool busy = false;
  Future<void> act(String id, String action) async {
    if (busy) return;
    if (action == 'suspend' &&
        !await confirmDestructive(context, title: tr('حذف المحتوى ومنع صاحبه من نشر التقييمات والردود؟'), action: tr('منع النشر'))) return;
    if (action == 'remove' && !await confirmDestructive(context, title: tr('حذف المحتوى نهائياً؟'), action: tr('حذف المحتوى'))) return;
    if (!mounted) return;
    setState(() => busy = true);
    try {
      final repo = repoOf(context);
      if (widget.admin) {
        await repo.handleReport(id, action);
      } else {
        await repo.unblockUser(id);
      }
      _changes.value++;
      if (mounted) setState(() => rows = load());
    } catch (e) {
      if (mounted) toastError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, dynamic>>>(
      future: rows,
      builder: (context, s) {
        if (s.hasError) return TextButton(onPressed: () => setState(() => rows = load()), child: Text(tr('إعادة المحاولة')));
        if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (s.data!.isEmpty) return Text(widget.admin ? tr('ماكو بلاغات مفتوحة') : tr('ماكو مستخدمين محظورين'));
        return Column(children: [
          for (final r in s.data!)
            if (!widget.admin)
              ListTile(
                  title: Text(r['display_name']),
                  trailing: TextButton(onPressed: busy ? null : () => act(r['id'], 'unblock'), child: Text(tr('إلغاء الحظر'))))
            else
              Card(
                  child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text("${r['reporter']} · ${tr(reasons[r['reason']]!)} · ${r['created_at']}"),
                        Text(r['details'] ?? ''),
                        Text(r['body'] ?? tr('المحتوى محذوف')),
                        for (final k in ['photo_path', 'video_path'])
                          if (r[k] != null)
                            TextButton(
                                onPressed: () => launchUrl(Uri.parse(repoOf(context).mediaUrl(r[k]))),
                                child: Text(k == 'photo_path' ? tr('عرض الصورة') : tr('عرض الفيديو'))),
                        Wrap(children: [
                          if (r['body'] != null)
                            TextButton(onPressed: busy ? null : () => act(r['id'], 'remove'), child: Text(tr('حذف المحتوى'))),
                          if (r['body'] != null)
                            TextButton(onPressed: busy ? null : () => act(r['id'], 'suspend'), child: Text(tr('منع النشر'))),
                          TextButton(onPressed: busy ? null : () => act(r['id'], 'dismiss'), child: Text(tr('رفض البلاغ')))
                        ])
                      ])))
        ]);
      });
}
