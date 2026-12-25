import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/widgets/glass_surface.dart';

/// An administrator assigns or removes a venue role without changing the account type.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, this.initialVenue});
  final String? initialVenue;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _email = TextEditingController();
  final _query = TextEditingController();
  FoundAccount? _account;
  String? _accountNote;
  bool _searching = false;
  Place? _place;
  int _role = 0; // 0 owner, 1 staff
  bool _saving = false;
  late Future<List<AdminMember>> _members;

  @override
  void initState() {
    super.initState();
    final id = widget.initialVenue;
    if (id != null) _place = context.read<AppState>().placeById(id);
    _members = repoOf(context).adminMembers();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _email.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final next = repoOf(context).adminMembers();
    setState(() => _members = next);
    await next.catchError((_) => <AdminMember>[]);
  }

  Future<void> _find() async {
    if (_searching || _saving) return;
    final email = _email.text.trim();
    if (email.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _accountNote = null;
      _account = null;
    });
    try {
      final found = await repoOf(context).adminFindAccount(email);
      if (!mounted || email != _email.text.trim()) return;
      setState(() {
        _account = found;
        _accountNote = found == null
            ? (isEn
                ? 'No account. Use Create owner account in the dashboard.'
                : 'ماكو حساب. اختار «إنشاء حساب صاحب مشروع» من لوحة الإدارة.')
            : null;
      });
    } catch (e) {
      if (mounted) toastError(context, e);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _save() async {
    final account = _account;
    final place = _place;
    if (account == null || place == null || _saving) return;
    final owner = _role == 0;
    setState(() => _saving = true);
    final app = context.read<AppState>();
    try {
      await repoOf(context)
          .adminSetMember(userId: account.id, placeId: place.id, role: owner ? 'owner' : 'staff');
      if (account.id == app.profile?.id) await app.refreshMemberships();
      if (!mounted) return;
      toast(context,
          trf('{0} صار {1} {2}', [(account.name), (owner ? tr('صاحب') : tr('موظف بـ')), (place.name)]));
      setState(() {
        _account = null;
        _place = null;
        _email.clear();
        _query.clear();
      });
      await app.refreshPlaces();
      if (mounted) await _reload();
    } catch (e) {
      if (mounted) toastError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove(AdminMember m) async {
    final ok = await confirmDestructive(
      context,
      title: trf('تشيل {0} من {1}؟', [(m.name), (m.placeName)]),
      message: isEn
          ? 'Access to this venue will be removed. If no active team remains, online bookings will stop.'
          : 'راح تنشال صلاحية هذا المكان من حسابه. إذا ما بقى أحد يستلم الطلبات يتوقّف الحجز عبر التطبيق.',
      action: tr('شيله'),
    );
    if (!ok || !mounted) return;
    final app = context.read<AppState>();
    try {
      await repoOf(context).adminRemoveMember(userId: m.userId, placeId: m.placeId);
      if (m.userId == app.profile?.id) await app.refreshMemberships();
      if (mounted) toast(context, trf('انشال {0} من {1}', [(m.name), (m.placeName)]));
      await app.refreshPlaces();
      if (mounted) await _reload();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Widget _section({Widget? header, Widget? footer, required List<Widget> children}) =>
      CupertinoListSection.insetGrouped(
        backgroundColor: Colors.transparent,
        separatorColor: AppColors.separator,
        decoration: glassBox(),
        header: header,
        footer: footer,
        children: children,
      );

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.profile?.isAdmin != true) {
      return InlinePage(
        title: tr('إدارة التطبيق'),
        previousTitle: tr('حسابي'),
        children: [EmptyNote(tr('هالصفحة للمدير بس.'), icon: AppIcons.lock_fill)],
      );
    }
    final account = _account;
    final q = normalizeArabic(_query.text.trim());
    final matches = q.isEmpty
        ? const <Place>[]
        : app.places.where((p) => normalizeArabic('${p.name} ${p.area}').contains(q)).take(8).toList();

    return InlinePage(
      title: isEn ? 'Owners and staff' : 'المالكين والموظفين',
      previousTitle: isEn ? 'Administration' : 'إدارة التطبيق',
      onRefresh: _reload,
      children: [
        _section(
          header: Text(isEn ? 'Link an existing account' : 'ربط حساب موجود', style: Txt.title3),
          footer: Text(
              isEn ? 'Search by email to link an existing account.' : 'دوّر بالإيميل حتى تربط حساب موجود.'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: CupertinoTextField(
                      controller: _email,
                      enabled: !_saving,
                      onChanged: (_) => setState(() {
                        _account = null;
                        _accountNote = null;
                      }),
                      placeholder: tr('إيميل الحساب'),
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      textDirection: TextDirection.ltr,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _find(),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      decoration:
                          glassBox(radius: 14, color: AppColors.glassTile, lifted: false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  CupertinoButton.filled(
                    color: AppColors.accent,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    minimumSize: const Size(44, 44),
                    onPressed: _searching ? null : _find,
                    child:
                        _searching ? const CupertinoActivityIndicator(color: Colors.white) : Text(tr('دوّر')),
                  ),
                ],
              ),
            ),
            if (_accountNote != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(_accountNote!, style: Txt.secondary),
              ),
            if (account != null)
              CupertinoListTile(
                leading: Avatar(name: account.name, size: 36),
                title: Text(account.name),
                subtitle: Text(account.email, textDirection: TextDirection.ltr),
                trailing: Icon(AppIcons.checkmark_alt_circle_fill, color: AppColors.accentInk),
              ),
          ],
        ),
        if (account != null) ...[
          _section(
            header: Text(tr('المكان'), style: Txt.title3),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: CupertinoSearchTextField(
                  padding: const EdgeInsetsDirectional.fromSTEB(6, 13, 6, 13),
                  decoration: glassBox(radius: Gap.field, lifted: false),
                    controller: _query, placeholder: tr('دوّر على المكان بالاسم أو المنطقة')),
              ),
              for (final p in matches)
                CupertinoListTile(
                  title: Text(p.name),
                  subtitle: Text(p.area),
                  trailing:
                      _place?.id == p.id ? Icon(AppIcons.checkmark_alt, color: AppColors.accentInk) : null,
                  onTap: () => setState(() => _place = p),
                ),
              if (_place != null && matches.every((p) => p.id != _place!.id))
                CupertinoListTile(
                  title: Text(_place!.name),
                  subtitle: Text(_place!.area),
                  trailing: Icon(AppIcons.checkmark_alt, color: AppColors.accentInk),
                ),
            ],
          ),
          _section(
            header: Text(tr('الصلاحية'), style: Txt.title3),
            footer: Text(tr('صاحب المكان يعدّل كلشي. الموظف يأكد الحجوزات ويمسح أكواد العروض.')),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: AppSegmented(
                  labels: [tr('صاحب المكان'), tr('موظف')],
                  index: _role,
                  label: tr('الصلاحية'),
                  onChanged: (i) {
                    if (!_saving) setState(() => _role = i);
                  },
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.pad, 4, Gap.pad, 8),
            child: CupertinoButton.filled(
              color: AppColors.accent,
              onPressed: _place == null || _saving ? null : _save,
              child: _saving
                  ? const CupertinoActivityIndicator(color: Colors.white)
                  : Text(_place == null
                      ? tr('اختار المكان')
                      : trf('ثبّت {0} على {1}', [(account.name), (_place!.name)])),
            ),
          ),
        ],
        FutureBuilder<List<AdminMember>>(
          future: _members,
          builder: (context, snap) {
            if (snap.hasError) {
              return ErrorRetry(message: friendlyError(snap.error!), onRetry: _reload);
            }
            final list = snap.data;
            if (list == null)
              return const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator());
            return _section(
              header: Text(trf('أصحاب الأماكن والموظفين ({0})', [(formatCount(list.length))]), style: Txt.title3),
              children: [
                if (list.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(tr('بعد ماكو أحد مربوط بمكان.')),
                  ),
                for (final m in list)
                  CupertinoListTile(
                    leading: Avatar(name: m.name, size: 36),
                    title: Text('${m.name} · ${m.placeName}'),
                    subtitle: Text('${m.isOwner ? tr('صاحب المكان') : tr('موظف')} · ${m.email}'),
                    trailing: CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(44, 44),
                      onPressed: () => _remove(m),
                      child: Icon(AppIcons.minus_circle_fill,
                          color: AppColors.danger, semanticLabel: tr('شيله')),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
