import 'dart:async';
import 'dart:io' show File;
import 'package:archive/archive.dart' show ZipDecoder;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';
import 'editor_screen.dart';

class RepoScreen extends StatefulWidget {
  final String owner, repo, branch, url;
  final int initialTab;
  const RepoScreen({super.key, required this.owner, required this.repo, required this.branch, required this.url, this.initialTab = 0});
  @override
  State<RepoScreen> createState() => _RepoState();
}

class _RepoState extends State<RepoScreen> {
  late int tab = widget.initialTab;
  final _bk = GlobalKey<BuildViewState>();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  IconBtn(Icons.arrow_back, 'رجوع', () => Navigator.pop(context)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(widget.repo, textDirection: TextDirection.ltr, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
                ]),
                const SizedBox(height: 14),
                SegTabs(
                  labels: const ['الملفات', 'البناء'],
                  index: tab,
                  onChanged: (i) {
                    setState(() => tab = i);
                    if (i == 1) _bk.currentState?.refresh();
                  },
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: IndexedStack(index: tab, children: [
                    FilesView(owner: widget.owner, repo: widget.repo, branch: widget.branch),
                    BuildView(key: _bk, owner: widget.owner, repo: widget.repo, branch: widget.branch, url: widget.url),
                  ]),
                ),
              ],
            ),
          ),
        ),
      );
}

// ======================= الملفات =======================
class FilesView extends StatefulWidget {
  final String owner, repo, branch;
  const FilesView({super.key, required this.owner, required this.repo, required this.branch});
  @override
  State<FilesView> createState() => _FilesState();
}

class _FilesState extends State<FilesView> {
  String path = '';
  String query = '';
  bool bySize = false;
  String? busy;
  double? prog;
  late Future<List<Map<String, dynamic>>> fut;

  String get o => widget.owner;
  String get r => widget.repo;
  String get b => widget.branch;
  String _join(String n) => path.isEmpty ? n : '$path/$n';

  @override
  void initState() {
    super.initState();
    fut = app.gh!.listDir(o, r, path, b);
  }

  void _reload() => setState(() => fut = app.gh!.listDir(o, r, path, b));

  void _go(String p) {
    path = p;
    query = '';
    _reload();
  }

  Future<void> _run(String msg, Future<void> Function() f, String ok) async {
    setState(() { busy = msg; prog = null; });
    try {
      await f();
      if (mounted) snack(context, ok);
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
    if (mounted) setState(() => busy = null);
    _reload();
  }

  void _edit(String p, {bool isNew = false}) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => EditorScreen(owner: o, repo: r, branch: b, path: p, isNew: isNew)));
    _reload();
  }

  void _addSheet() {
    showSheet(context, 'إضافة إلى المسار الحالي', [
      SheetRow(Icons.note_add_outlined, 'ملف جديد', () async {
        final n = await askText(context, 'اسم الملف الجديد', hint: 'main.py');
        if (n != null && n.isNotEmpty) _edit(_join(n), isNew: true);
      }),
      SheetRow(Icons.create_new_folder_outlined, 'مجلد جديد', () async {
        final n = await askText(context, 'اسم المجلد الجديد');
        if (n == null || n.isEmpty) return;
        _run('جارٍ إنشاء المجلد…', () => app.gh!.putFile(o, r, '${_join(n)}/.gitkeep', [], 'Add folder $n via TM-VIP', b), 'تم إنشاء المجلد');
      }),
      SheetRow(Icons.upload_file, 'رفع ملف من الهاتف', () async {
        final res = await FilePicker.platform.pickFiles(withData: true);
        if (res == null || res.files.single.bytes == null) return;
        final f = res.files.single;
        _run('جارٍ رفع ${f.name}…', () async {
          final sha = await app.gh!.shaOf(o, r, _join(f.name), b);
          await app.gh!.putFile(o, r, _join(f.name), f.bytes!, 'Upload ${f.name} via TM-VIP', b, sha: sha);
        }, 'تم رفع الملف');
      }),
    ]);
  }

  Future<void> _uploadZip() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['zip'], withData: true);
    if (res == null || res.files.single.bytes == null) return;
    _run('جارٍ رفع ZIP…', () async {
      await app.gh!.pushZip(o, r, b, res.files.single.bytes!, prefix: path, onProgress: (d, t) {
        if (mounted) setState(() { busy = 'رفع الملفات $d / $t'; prog = d / t; });
      });
    }, 'تم رفع الملفات');
  }

  void _itemMenu(Map<String, dynamic> it) {
    final p = it['path'] as String;
    showSheet(context, it['name'] as String, [
      SheetRow(Icons.visibility_outlined, 'عرض', () => _edit(p)),
      SheetRow(Icons.edit_outlined, 'تعديل الاسم', () async {
        final n = await askText(context, 'الاسم الجديد', initial: it['name'] as String);
        if (n == null || n.isEmpty || n == it['name']) return;
        final to = _join(n);
        _run('جارٍ تغيير الاسم…', () => app.gh!.renameFile(o, r, b, p, to, it['sha'] as String), 'تم تغيير الاسم');
      }),
      SheetRow(Icons.delete_outline, 'حذف', () async {
        if (!await confirm(context, 'حذف الملف', 'سيُحذف ${it['name']} من المستودع.')) return;
        _run('جارٍ الحذف…', () => app.gh!.deleteFile(o, r, b, p), 'تم الحذف');
      }, color: C.bad),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final segs = path.isEmpty ? <String>[] : path.split('/');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Btn('إضافة', icon: Icons.add, kind: 1, onTap: busy == null ? _addSheet : null)),
          const SizedBox(width: 10),
          Expanded(child: Btn('رفع ZIP', icon: Icons.folder_zip_outlined, kind: 2, onTap: busy == null ? _uploadZip : null)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          PopupMenuButton<int>(
            color: C.card,
            tooltip: 'ترتيب',
            icon: const Icon(Icons.sort),
            onSelected: (v) => setState(() => bySize = v == 1),
            itemBuilder: (_) => const [PopupMenuItem(value: 0, child: Text('حسب الاسم')), PopupMenuItem(value: 1, child: Text('حسب الحجم'))],
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              onChanged: (v) => setState(() => query = v),
              decoration: inputDeco('ابحث عن ملف أو مجلد...', prefix: const Icon(Icons.search, color: C.muted)).copyWith(fillColor: C.card),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12)),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              InkWell(onTap: () => _go(''), child: const Row(children: [Icon(Icons.home_outlined, size: 18, color: C.muted), SizedBox(width: 4), Text('/', style: TextStyle(color: C.muted, fontSize: 16))])),
              for (var i = 0; i < segs.length; i++) ...[
                const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.chevron_left, size: 16, color: C.dim)),
                InkWell(
                  onTap: () => _go(segs.sublist(0, i + 1).join('/')),
                  child: Text(segs[i], textDirection: TextDirection.ltr, style: TextStyle(fontSize: 15, fontWeight: i == segs.length - 1 ? FontWeight.w700 : FontWeight.w400, color: i == segs.length - 1 ? C.accent : C.muted)),
                ),
              ],
            ]),
          ),
        ),
        if (busy != null) ...[
          const SizedBox(height: 10),
          LinearProgressIndicator(value: prog, color: C.accent, backgroundColor: C.line),
          const SizedBox(height: 6),
          Text(busy!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13)),
        ],
        const SizedBox(height: 10),
        Expanded(
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: fut,
            builder: (_, s) {
              if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(color: C.accent));
              if (s.hasError) return Center(child: Text('${s.error}', style: const TextStyle(color: C.bad)));
              var items = s.data!.where((e) => query.isEmpty || (e['name'] as String).toLowerCase().contains(query.toLowerCase())).toList();
              if (bySize) items.sort((a, c) => ((c['size'] ?? 0) as int).compareTo((a['size'] ?? 0) as int));
              if (items.isEmpty) return const Center(child: Text('لا توجد عناصر', style: TextStyle(color: C.muted)));
              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _item(items[i]),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _item(Map<String, dynamic> it) {
    final dir = it['type'] == 'dir';
    final name = it['name'] as String;
    final ext = name.contains('.') ? name.split('.').last.toUpperCase() : 'ملف';
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => dir ? _go(it['path'] as String) : _edit(it['path'] as String),
      child: Container(
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.line)),
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: C.tile, borderRadius: BorderRadius.circular(12)), child: Icon(dir ? Icons.folder : Icons.insert_drive_file_outlined, color: dir ? C.gold : C.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, textDirection: TextDirection.ltr, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(dir ? 'مجلد' : '$ext · ${fmtSize((it['size'] ?? 0) as int)}', style: const TextStyle(fontSize: 13, color: C.muted)),
            ]),
          ),
          dir
              ? const Icon(Icons.chevron_left, color: C.dim)
              : IconButton(icon: const Icon(Icons.more_vert, color: C.muted), tooltip: 'خيارات', onPressed: () => _itemMenu(it)),
        ]),
      ),
    );
  }
}

// ======================= البناء =======================
class BuildView extends StatefulWidget {
  final String owner, repo, branch, url;
  const BuildView({super.key, required this.owner, required this.repo, required this.branch, required this.url});
  @override
  State<BuildView> createState() => BuildViewState();
}

class BuildViewState extends State<BuildView> {
  List<dynamic>? runs;
  List<dynamic> jobs = [];
  int sel = 0;
  String? failStep, log, err;
  bool loading = true;
  Timer? _timer;
  int _emptyPolls = 0;
  String? dlMsg;
  double? dlProg;

  String get o => widget.owner;
  String get r => widget.repo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void refresh() => _load(quiet: true);

  void _schedule() {
    if (runs == null) return;
    final live = runs!.isNotEmpty && sel == 0 && runs!.first['status'] != 'completed';
    final waiting = runs!.isEmpty && _emptyPolls++ < 8;
    if (live || waiting) {
      _timer = Timer(const Duration(seconds: 12), () {
        if (mounted) _load(quiet: true);
      });
    }
  }

  Future<void> _getApp() async {
    final run = runs![sel] as Map;
    setState(() { dlMsg = 'جارٍ البحث عن التطبيق…'; dlProg = null; });
    try {
      final arts = (await app.gh!.artifacts(o, r, run['id'] as int)).where((a) => a['expired'] != true).toList();
      if (arts.isEmpty) throw 'لا توجد ملفات ناتجة لهذه التشغيلة (تأكد أن الـ workflow يرفع APK كـ artifact، أو أن صلاحيتها لم تنتهِ).';
      final a = arts.firstWhere((x) => '${x['name']}'.toLowerCase().contains('apk'), orElse: () => arts.first);
      final bytes = await app.gh!.downloadArtifact(o, r, a['id'] as int, onProgress: (g, t) {
        if (mounted) setState(() { dlMsg = 'جارٍ التنزيل… ${fmtSize(g)}'; dlProg = t == null || t == 0 ? null : g / t; });
      });
      final apks = ZipDecoder().decodeBytes(bytes).files.where((f) => f.isFile && f.name.toLowerCase().endsWith('.apk')).toList();
      if (apks.isEmpty) throw 'الملف الناتج لا يحتوي على APK.';
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${apks.first.name.split('/').last}');
      await file.writeAsBytes(apks.first.content as List<int>);
      if (mounted) setState(() { dlMsg = 'جارٍ فتح المثبّت…'; dlProg = null; });
      final res = await OpenFilex.open(file.path, type: 'application/vnd.android.package-archive');
      if (res.type != ResultType.done && mounted) snack(context, res.message);
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
    if (mounted) setState(() { dlMsg = null; dlProg = null; });
  }

  static String _clean(String s) => s
      .replaceAll(RegExp(r'(\x1B)?\[[0-9;]{1,8}m'), '')
      .replaceAll(RegExp(r'^\d{4}-\d{2}-\d{2}T[\d:.]+Z ', multiLine: true), '');

  Future<void> _load({bool quiet = false}) async {
    _timer?.cancel();
    if (!quiet) setState(() { loading = true; err = null; });
    try {
      runs = await app.gh!.runs(o, r);
      if (!quiet || sel >= runs!.length) sel = 0;
      await _loadRun();
    } catch (e) {
      if (!quiet) err = '$e';
    }
    if (mounted) setState(() => loading = false);
    _schedule();
  }

  Future<void> _loadRun() async {
    jobs = [];
    log = null;
    failStep = null;
    if (runs == null || runs!.isEmpty) return;
    jobs = await app.gh!.jobs(o, r, runs![sel]['id'] as int);
    for (final j in jobs) {
      for (final s in (j['steps'] as List? ?? [])) {
        if (s['conclusion'] == 'failure') {
          failStep = s['name'] as String?;
          break;
        }
      }
      if (failStep != null) {
        try {
          log = _clean(await app.gh!.jobLog(o, r, j['id'] as int));
        } catch (_) {}
        break;
      }
    }
  }

  Future<void> _act(Future<void> Function() f, String ok, {bool reload = true}) async {
    try {
      await f();
      if (mounted) snack(context, ok);
      if (reload) {
        await Future.delayed(const Duration(seconds: 3));
        if (mounted) _load();
      }
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
  }

  String _statusText(Map run) {
    if (run['status'] != 'completed') return 'قيد التنفيذ';
    switch (run['conclusion']) {
      case 'success': return 'نجح';
      case 'failure': return 'فشل';
      case 'cancelled': return 'أُلغي';
      default: return '${run['conclusion']}';
    }
  }

  Color _statusColor(Map run) {
    if (run['status'] != 'completed') return C.gold;
    return run['conclusion'] == 'success' ? C.ok : (run['conclusion'] == 'failure' ? C.bad : C.muted);
  }

  String _excerpt() {
    final lines = (log ?? '').split('\n').where((l) => l.trim().isNotEmpty).toList();
    return lines.sublist(lines.length > 25 ? lines.length - 25 : 0).join('\n');
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator(color: C.accent));
    if (err != null) {
      return Center(child: AppCard(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(err!, style: const TextStyle(color: C.bad)),
        const SizedBox(height: 12),
        Btn('إعادة المحاولة', icon: Icons.refresh, kind: 2, onTap: _load),
      ])));
    }
    if (runs == null || runs!.isEmpty) {
      return ListView(children: [
        AppCard(child: Column(children: [
          const Text('لا توجد تشغيلات بناء بعد.', style: TextStyle(fontSize: 16, color: C.muted)),
          const SizedBox(height: 6),
          const Text('أضف ملف workflow في .github/workflows ثم ابدأ البناء.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: C.dim)),
          const SizedBox(height: 14),
          Btn('ابدأ بناء', icon: Icons.play_arrow, kind: 1, onTap: () => _act(() => app.gh!.dispatch(o, r, widget.branch), 'بدأ البناء')),
        ])),
      ]);
    }
    final run = runs![sel] as Map;
    final col = _statusColor(run);
    final created = DateTime.tryParse('${run['created_at']}');
    final allSteps = [for (final j in jobs) ...(j['steps'] as List? ?? [])];
    final success = run['status'] == 'completed' && run['conclusion'] == 'success';
    return RefreshIndicator(
      color: C.accent,
      onRefresh: () => _load(quiet: true),
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(run['conclusion'] == 'success' ? Icons.check_circle : Icons.error_outline, color: col, size: 26),
            const SizedBox(width: 10),
            Expanded(child: Text(_statusText(run), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: col))),
            Text(created == null ? '' : ago(created.toLocal()), style: const TextStyle(fontSize: 13, color: C.muted)),
          ]),
          if (failStep != null) ...[
            const SizedBox(height: 10),
            Text('الخطوة الفاشلة: $failStep', textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.bad)),
            if (log != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.line)),
                child: Text(_excerpt(), textDirection: TextDirection.ltr, style: mono(const Color(0xFFD4E8DC)).copyWith(fontSize: 13)),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Btn('نسخ الخطأ', icon: Icons.copy, kind: 1, onTap: () { Clipboard.setData(ClipboardData(text: _excerpt())); snack(context, 'تم النسخ'); })),
                const SizedBox(width: 10),
                Expanded(child: Btn('عرض اللوج كاملاً', icon: Icons.article_outlined, kind: 2, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LogScreen(text: log!))))),
              ]),
            ],
          ],
        ]),
      ),
      if (success) ...[
        const SizedBox(height: 14),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('التطبيق جاهز', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('اكتمل البناء بنجاح. نزّل التطبيق وثبّته على هاتفك.', style: TextStyle(fontSize: 14, color: C.muted)),
            const SizedBox(height: 12),
            if (dlMsg != null) ...[
              LinearProgressIndicator(value: dlProg, color: C.accent, backgroundColor: C.line),
              const SizedBox(height: 6),
              Text(dlMsg!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 13)),
              const SizedBox(height: 10),
            ],
            Btn('تنزيل وتثبيت التطبيق', icon: Icons.download, height: 56, onTap: dlMsg == null ? _getApp : null),
          ]),
        ),
      ],
      const SizedBox(height: 14),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('خطوات البناء', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (allSteps.isEmpty) const Text('لا توجد خطوات بعد.', style: TextStyle(color: C.muted)),
          for (final s in allSteps) _step(s),
        ]),
      ),
      const SizedBox(height: 14),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('الإجراءات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Btn('ابدأ بناء', icon: Icons.play_arrow, kind: 1, onTap: () => _act(() => app.gh!.dispatch(o, r, widget.branch), 'بدأ البناء'))),
            const SizedBox(width: 10),
            Expanded(child: Btn('إعادة التشغيل', icon: Icons.refresh, kind: 2, onTap: () => _act(() => app.gh!.rerun(o, r, run['id'] as int), 'أُعيد التشغيل'))),
          ]),
          const SizedBox(height: 10),
          Btn('حذف التشغيلة', icon: Icons.delete_outline, kind: 3, onTap: () async {
            if (await confirm(context, 'حذف التشغيلة', 'سيتم حذف هذه التشغيلة من سجل GitHub.')) {
              _act(() => app.gh!.deleteRun(o, r, run['id'] as int), 'تم الحذف');
            }
          }),
          const SizedBox(height: 10),
          Btn('فتح في GitHub', icon: Icons.open_in_new, kind: 2, onTap: () => launchUrl(Uri.parse('${run['html_url'] ?? widget.url}'), mode: LaunchMode.externalApplication)),
        ]),
      ),
      const SizedBox(height: 14),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('سجل التشغيلات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          for (var i = 0; i < runs!.length; i++) _runTile(i),
        ]),
      ),
    ]),
    );
  }

  Widget _step(dynamic s) {
    final c = s['conclusion'];
    Widget icon;
    Color tc = C.text;
    if (c == 'success') {
      icon = const Icon(Icons.check_circle, color: C.ok, size: 22);
    } else if (c == 'failure') {
      icon = const Icon(Icons.error_outline, color: C.bad, size: 22);
      tc = C.bad;
    } else if (s['status'] == 'in_progress') {
      icon = const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: C.gold));
    } else {
      icon = const Icon(Icons.remove_circle_outline, color: C.dim, size: 22);
      tc = C.dim;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [
        icon,
        const SizedBox(width: 10),
        Expanded(child: Text('${s['name']}', textDirection: TextDirection.ltr, textAlign: TextAlign.right, style: TextStyle(fontSize: 15, color: tc))),
      ]),
    );
  }

  Widget _runTile(int i) {
    final run = runs![i] as Map;
    final t = DateTime.tryParse('${run['created_at']}');
    final on = i == sel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          setState(() { sel = i; loading = true; });
          try { await _loadRun(); } catch (_) {}
          if (mounted) setState(() => loading = false);
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: on ? C.tile : Colors.transparent, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? C.accent : C.line)),
          child: Row(children: [
            Icon(run['conclusion'] == 'success' ? Icons.check_circle : (run['status'] != 'completed' ? Icons.timelapse : Icons.error_outline), color: _statusColor(run), size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${('${run['head_sha']}').substring(0, 7)} · ${_statusText(run)}', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: on ? C.accent : C.text)),
                Text(t == null ? '' : ago(t.toLocal()), style: const TextStyle(fontSize: 13, color: C.muted)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class LogScreen extends StatelessWidget {
  final String text;
  const LogScreen({super.key, required this.text});
  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    final shown = lines.length > 3000 ? lines.sublist(lines.length - 3000) : lines;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconBtn(Icons.arrow_back, 'رجوع', () => Navigator.pop(context)),
              const SizedBox(width: 12),
              const Expanded(child: Text('اللوج الكامل', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
              IconBtn(Icons.copy, 'نسخ', () { Clipboard.setData(ClipboardData(text: text)); snack(context, 'تم النسخ'); }),
            ]),
            const SizedBox(height: 14),
            Expanded(
              child: AppCard(
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText(shown.join('\n'), textDirection: TextDirection.ltr, style: mono(const Color(0xFFD4E8DC)).copyWith(fontSize: 12)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
