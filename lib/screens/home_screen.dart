import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../github.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';
import 'repo_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  int tab = 0;
  final _pk = GlobalKey<ProjectsViewState>();

  void _openRepo(String owner, String repo, String branch, String url, {int tab = 0}) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => RepoScreen(owner: owner, repo: repo, branch: branch, url: url, initialTab: tab)));
  }

  void _about() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: C.card,
        title: const Text('TM-VIP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('رفع وتنزيل مشاريعك على GitHub ومتابعة البناء من هاتفك.'),
            const SizedBox(height: 12),
            if (app.loggedIn) Text('الحساب: @${app.login}', textDirection: TextDirection.ltr, style: const TextStyle(color: C.muted)),
            const SizedBox(height: 12),
            const Credit(),
          ],
        ),
        actions: [
          if (app.loggedIn)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                app.signOut();
              },
              child: const Text('تسجيل خروج', style: TextStyle(color: C.bad)),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/icon.png', width: 52, height: 52)),
                  const SizedBox(width: 12),
                  const Text('رفع وتنزيل', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  IconBtn(Icons.settings_outlined, 'الإعدادات', _about),
                ],
              ),
              const SizedBox(height: 16),
              SegTabs(
                labels: const ['القائمة الرئيسية', 'مشاريعي'],
                icons: const [Icons.menu, Icons.folder_outlined],
                index: tab,
                onChanged: (i) => setState(() => tab = i),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: IndexedStack(
                  index: tab,
                  children: [
                    MenuView(onCreated: (o, r, b, u) {
                      setState(() => tab = 1);
                      _pk.currentState?.reload();
                      _openRepo(o, r, b, u, tab: 1);
                    }),
                    ProjectsView(key: _pk, onGoMenu: () => setState(() => tab = 0), onOpen: (o, r, b, u) => _openRepo(o, r, b, u)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================= مشاريعي =======================
class ProjectsView extends StatefulWidget {
  final VoidCallback onGoMenu;
  final void Function(String owner, String repo, String branch, String url) onOpen;
  const ProjectsView({super.key, required this.onGoMenu, required this.onOpen});
  @override
  State<ProjectsView> createState() => ProjectsViewState();
}

class ProjectsViewState extends State<ProjectsView> {
  List<dynamic>? repos;
  String? err;
  bool loading = false;
  final Map<String, Future<Map<String, int>>> _runCountRequests = {};

  Future<Map<String, int>> _countsFor(dynamic repo) {
    final key = '${repo['full_name'] ?? repo['name']}';
    return _runCountRequests.putIfAbsent(key, () => app.gh!.runCounts('${repo['owner']['login']}', '${repo['name']}'));
  }

  @override
  void initState() {
    super.initState();
    app.addListener(reload);
    reload();
  }

  @override
  void dispose() {
    app.removeListener(reload);
    super.dispose();
  }

  Future<void> reload() async {
    if (!app.loggedIn) {
      if (mounted) setState(() { repos = null; err = null; });
      return;
    }
    if (mounted) setState(() => loading = true);
    try {
      final r = await app.gh!.repos();
      _runCountRequests.clear();
      if (mounted) setState(() { repos = r; err = null; loading = false; });
    } catch (e) {
      if (mounted) setState(() { err = '$e'; loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!app.loggedIn) {
      return Align(
        alignment: Alignment.topCenter,
        child: AppCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('سجّل الدخول أولًا لعرض مشاريعك.', style: TextStyle(fontSize: 16, color: C.muted)),
              const SizedBox(height: 14),
              Btn('القائمة الرئيسية', icon: Icons.menu, onTap: widget.onGoMenu),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Text('مشاريعي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
            SizedBox(width: 150, child: Btn('مشروع جديد', icon: Icons.add, kind: 1, height: 44, onTap: widget.onGoMenu)),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: err != null
              ? Center(child: AppCard(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(err!, style: const TextStyle(color: C.bad)),
                  const SizedBox(height: 12),
                  Btn('إعادة المحاولة', icon: Icons.refresh, kind: 2, onTap: reload),
                ])))
              : (repos == null || loading && repos == null)
                  ? const Center(child: CircularProgressIndicator(color: C.accent))
                  : RefreshIndicator(
                      color: C.accent,
                      onRefresh: reload,
                      child: repos!.isEmpty
                          ? ListView(children: const [Padding(padding: EdgeInsets.all(24), child: Text('لا توجد مشاريع بعد.', textAlign: TextAlign.center, style: TextStyle(color: C.muted)))])
                          : ListView.separated(
                              itemCount: repos!.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 12),
                              itemBuilder: (_, i) => _tile(repos![i]),
                            ),
                    ),
        ),
      ],
    );
  }

  Widget _tile(dynamic r) {
    final priv = r['private'] == true;
    final upd = DateTime.tryParse('${r['pushed_at'] ?? r['updated_at']}');
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => widget.onOpen(r['owner']['login'], r['name'], r['default_branch'], r['html_url']),
      child: Container(
        height: 88,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line)),
        child: Row(
          children: [
            Container(width: 48, height: 48, decoration: BoxDecoration(color: C.tile, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.code, color: C.accent)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r['name'], textDirection: TextDirection.ltr, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(upd == null ? '' : ago(upd.toLocal()), style: const TextStyle(fontSize: 13, color: C.muted)),
                ],
              ),
            ),
            FutureBuilder<Map<String, int>>(
              future: _countsFor(r),
              builder: (context, snapshot) {
                final counts = snapshot.data;
                if (counts == null) {
                  return const SizedBox(width: 62, child: Center(
                    child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))));
                }
                return Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle, color: C.ok, size: 17),
                  const SizedBox(width: 3),
                  Text('${counts['success']}', style: const TextStyle(color: C.ok, fontWeight: FontWeight.w800, fontSize: 13)),
                  const SizedBox(width: 7),
                  Icon(Icons.cancel, color: C.bad, size: 17),
                  const SizedBox(width: 3),
                  Text('${counts['failure']}', style: const TextStyle(color: C.bad, fontWeight: FontWeight.w800, fontSize: 13)),
                ]);
              },
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: priv ? C.line : const Color(0xFF203D63), borderRadius: BorderRadius.circular(99)),
              child: Text(priv ? 'خاص' : 'عام', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: priv ? C.muted : C.gold)),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_left, color: C.dim),
          ],
        ),
      ),
    );
  }
}

// ======================= القائمة الرئيسية =======================
class MenuView extends StatefulWidget {
  final void Function(String owner, String repo, String branch, String url) onCreated;
  const MenuView({super.key, required this.onCreated});
  @override
  State<MenuView> createState() => _MenuState();
}

class _MenuState extends State<MenuView> {
  final nameCtrl = TextEditingController();
  var zipName = '';
  List<int>? zip;
  bool isPrivate = true;
  bool busy = false;
  String status = '';
  double? prog;

  @override
  void initState() {
    super.initState();
    app.addListener(_r);
  }

  @override
  void dispose() {
    app.removeListener(_r);
    nameCtrl.dispose();
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  Future<void> _tokenLogin() async {
    final t = await askText(context, 'الدخول بالتوكن', hint: 'ghp_… أو github_pat_…', obscure: true);
    if (t == null || t.isEmpty) return;
    try {
      await app.signIn(t);
    } catch (e) {
      if (mounted) snack(context, 'التوكن غير صالح: $e');
    }
  }

  Future<void> _deviceLogin() async {
    if (kClientId.isEmpty) {
      snack(context, 'الدخول بحساب GitHub يحتاج Client ID (انظر README). استخدم التوكن حاليًا.');
      return;
    }
    try {
      final dc = await GitHub.deviceCode(kClientId);
      var cancelled = false;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dctx) => AlertDialog(
          backgroundColor: C.card,
          title: const Text('تأكيد الدخول'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('افتح GitHub وأدخل هذا الكود:'),
              const SizedBox(height: 12),
              SelectableText('${dc['user_code']}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 3, color: C.accent)),
              const SizedBox(height: 8),
              const Text('بانتظار التأكيد…', style: TextStyle(color: C.muted, fontSize: 13)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                cancelled = true;
                Navigator.pop(dctx);
              },
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '${dc['user_code']}'));
                launchUrl(Uri.parse('${dc['verification_uri']}'), mode: LaunchMode.externalApplication);
              },
              child: const Text('نسخ الكود وفتح GitHub', style: TextStyle(color: C.accent)),
            ),
          ],
        ),
      );
      final tok = await GitHub.pollToken(kClientId, dc, () => cancelled);
      if (!cancelled && mounted) Navigator.of(context, rootNavigator: true).pop();
      if (tok != null) await app.signIn(tok);
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
  }

  Future<void> _pickZip() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['zip'], withData: true);
    if (r == null || r.files.single.bytes == null) return;
    setState(() {
      zip = r.files.single.bytes!;
      zipName = r.files.single.name;
    });
  }

  Future<void> _upload() async {
    final name = nameCtrl.text; // يُستخدم كما كُتب دون أي تعديل
    if (zip == null) {
      snack(context, 'اختر ملف ZIP أولًا');
      return;
    }
    final bad = validateRepoName(name);
    if (bad != null) {
      snack(context, bad);
      return;
    }
    setState(() { busy = true; status = 'جارٍ إنشاء المستودع…'; prog = null; });
    try {
      final repo = await app.gh!.createRepo(name, isPrivate: isPrivate);
      final owner = repo['owner']['login'] as String;
      final branch = repo['default_branch'] as String;
      await app.gh!.pushZip(owner, name, branch, Uint8List.fromList(zip!), dropAutoReadme: true, onProgress: (d, t) {
        if (mounted) setState(() { status = 'رفع الملفات $d / $t'; prog = d / t; });
      });
      if (!mounted) return;
      snack(context, 'تم الرفع بنجاح');
      setState(() { zip = null; zipName = ''; nameCtrl.clear(); });
      widget.onCreated(owner, name, branch, repo['html_url'] as String);
    } catch (e) {
      if (mounted) snack(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!app.loggedIn) return _loginCard();
    return ListView(
      children: [
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: C.tile,
                backgroundImage: app.user?['avatar_url'] != null ? NetworkImage('${app.user!['avatar_url']}') : null,
                child: app.user?['avatar_url'] == null ? const Icon(Icons.person_outline, color: C.gold) : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(width: 9, height: 9, decoration: BoxDecoration(
                        color: app.connectionOnline ? C.ok : C.bad,
                        shape: BoxShape.circle,
                      )),
                      const SizedBox(width: 7),
                      Expanded(child: Text('${app.user?['name'] ?? app.login}', overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                    ]),
                    Text('@${app.login}',
                        textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 13, color: C.muted)),
                    const SizedBox(height: 3),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(
                        color: app.connectionOnline ? C.ok : C.bad,
                        shape: BoxShape.circle,
                      )),
                      const SizedBox(width: 6),
                      Text(app.connectionOnline ? 'متصل الآن' : 'غير متصل',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                              color: app.connectionOnline ? C.ok : C.bad)),
                    ]),
                  ],
                ),
              ),
              SizedBox(width: 130, child: Btn('تسجيل خروج', icon: Icons.logout, kind: 2, height: 44, onTap: app.signOut)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('ملف السورس (ZIP)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Btn(zipName.isEmpty ? 'اختيار ملف ZIP' : zipName, icon: Icons.folder_zip_outlined, kind: 1, onTap: busy ? null : _pickZip),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('اسم المستودع', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                enabled: !busy,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\n'))],
                decoration: inputDeco('أدخل اسم المشروع بالإنجليزية'),
              ),
              const SizedBox(height: 8),
              const Text('يُستخدم الاسم كما كتبته تمامًا دون أي تعديل.', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(15), border: Border.all(color: C.line)),
                child: Row(
                  children: [
                    _vis('خاص', Icons.lock_outline, true),
                    _vis('عام', Icons.public, false),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (busy) ...[
          LinearProgressIndicator(value: prog, color: C.accent, backgroundColor: C.line),
          const SizedBox(height: 8),
          Text(status, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
          const SizedBox(height: 12),
        ],
        Btn('رفع', icon: Icons.cloud_upload_outlined, height: 60, onTap: busy ? null : _upload),
      ],
    );
  }

  Widget _vis(String l, IconData i, bool priv) {
    final on = isPrivate == priv;
    return Expanded(
      child: Material(
        color: on ? C.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : () => setState(() => isPrivate = priv),
          child: SizedBox(
            height: 44,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(i, size: 18, color: on ? C.onAccent : C.text),
              const SizedBox(width: 6),
              Text(l, style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w800 : FontWeight.w700, color: on ? C.onAccent : C.text)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _loginCard() => ListView(
        children: [
          AppCard(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
            child: Column(
              children: [
                ClipRRect(borderRadius: BorderRadius.circular(28), child: Image.asset('assets/icon.png', width: 96, height: 96)),
                const SizedBox(height: 16),
                const Text('رفع وتنزيل', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                const Text('سجّل الدخول بحساب GitHub لرفع مشاريعك ومتابعة البناء وتنزيل التطبيق مباشرة من هاتفك.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.7, color: C.muted)),
                const SizedBox(height: 22),
                SizedBox(width: double.infinity, child: Btn('تسجيل الدخول بجيت هاب', icon: Icons.login, height: 56, onTap: _deviceLogin)),
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: Btn('الدخول بالتوكن (بديل)', icon: Icons.key, kind: 1, onTap: _tokenLogin)),
              ],
            ),
          ),
        ],
      );
}
