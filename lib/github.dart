import 'dart:async';
import 'dart:convert';
import 'dart:io' show BytesBuilder;
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;

/// Client ID لتطبيق OAuth (اختياري) — يُمرَّر عند البناء: --dart-define=GH_CLIENT_ID=xxxx
const String kClientId = String.fromEnvironment('GH_CLIENT_ID', defaultValue: '');

class GhError implements Exception {
  final String message;
  final int? code;
  GhError(this.message, [this.code]);
  @override
  String toString() => message;
}

/// يتحقق من اسم المستودع دون أي تعديل عليه. يعيد رسالة الخطأ أو null إن كان صالحًا.
String? validateRepoName(String n) {
  if (n.isEmpty) return 'أدخل اسم المستودع';
  if (n.length > 100) return 'الاسم أطول من 100 حرف';
  if (n == '.' || n == '..' || !RegExp(r'^[A-Za-z0-9._-]+$').hasMatch(n)) {
    return 'الاسم يقبل حروفًا إنجليزية وأرقامًا و . - _ فقط. لن يعدّله التطبيق تلقائيًا، عدّله بنفسك.';
  }
  return null;
}

class GitHub {
  final String token;
  GitHub(this.token);
  static const _api = 'https://api.github.com';

  Map<String, String> get _h => {
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
      };

  String _enc(String p) => p.split('/').map(Uri.encodeComponent).join('/');

  Future<dynamic> _req(String method, String path, {Object? body, Map<String, String>? q}) async {
    final uri = Uri.parse('$_api$path').replace(queryParameters: q);
    final req = http.Request(method, uri)..headers.addAll(_h);
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final res = await http.Response.fromStream(await req.send());
    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (res.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(res.bodyBytes));
    }
    var msg = 'خطأ ${res.statusCode}';
    try {
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j['message'] != null) msg = '${j['message']}';
      if (j['errors'] != null) msg += ' ${jsonEncode(j['errors'])}';
    } catch (_) {}
    throw GhError(msg, res.statusCode);
  }

  // ---------- الحساب والمستودعات ----------
  Future<Map<String, dynamic>> user() async => Map<String, dynamic>.from(await _req('GET', '/user'));

  Future<List<dynamic>> repos() async => List<dynamic>.from(
      await _req('GET', '/user/repos', q: {'per_page': '100', 'sort': 'updated', 'affiliation': 'owner'}));

  Future<Map<String, dynamic>> createRepo(String name, {required bool isPrivate}) async =>
      Map<String, dynamic>.from(await _req('POST', '/user/repos',
          body: {'name': name, 'private': isPrivate, 'auto_init': true}));

  // ---------- الملفات ----------
  Future<List<Map<String, dynamic>>> listDir(String o, String r, String path, String ref) async {
    final res = await _req('GET', '/repos/$o/$r/contents${path.isEmpty ? '' : '/${_enc(path)}'}', q: {'ref': ref});
    final l = (res as List).map((e) => Map<String, dynamic>.from(e)).toList();
    l.sort((a, b) {
      final da = a['type'] == 'dir';
      final db = b['type'] == 'dir';
      if (da != db) return da ? -1 : 1;
      return (a['name'] as String).toLowerCase().compareTo((b['name'] as String).toLowerCase());
    });
    return l;
  }

  Future<Map<String, dynamic>> getFile(String o, String r, String path, String ref) async {
    final j = Map<String, dynamic>.from(await _req('GET', '/repos/$o/$r/contents/${_enc(path)}', q: {'ref': ref}));
    if (j['encoding'] != 'base64') throw GhError('الملف كبير جدًا للعرض هنا');
    j['bytes'] = Uint8List.fromList(base64Decode((j['content'] as String).replaceAll('\n', '')));
    return j;
  }

  Future<String?> shaOf(String o, String r, String path, String ref) async {
    try {
      final j = await _req('GET', '/repos/$o/$r/contents/${_enc(path)}', q: {'ref': ref});
      if (j is Map) return j['sha'] as String?;
    } catch (_) {}
    return null;
  }

  Future<void> putFile(String o, String r, String path, List<int> bytes, String msg, String branch, {String? sha}) async {
    await _req('PUT', '/repos/$o/$r/contents/${_enc(path)}', body: {
      'message': msg,
      'content': base64Encode(bytes),
      'branch': branch,
      if (sha != null) 'sha': sha,
    });
  }

  Future<String> _blob(String o, String r, List<int> bytes) async {
    final j = await _req('POST', '/repos/$o/$r/git/blobs', body: {'content': base64Encode(bytes), 'encoding': 'base64'});
    return j['sha'] as String;
  }

  /// يطبّق مجموعة تغييرات في commit واحد. sha = null يعني حذف المسار.
  Future<void> commitChanges(String o, String r, String branch, List<Map<String, dynamic>> entries, String msg) async {
    dynamic ref;
    for (var i = 0; i < 4; i++) {
      try {
        ref = await _req('GET', '/repos/$o/$r/git/ref/heads/$branch');
        break;
      } catch (e) {
        if (i == 3) rethrow;
        await Future.delayed(const Duration(seconds: 1));
      }
    }
    final head = ref['object']['sha'] as String;
    final c = await _req('GET', '/repos/$o/$r/git/commits/$head');
    final t = await _req('POST', '/repos/$o/$r/git/trees', body: {'base_tree': c['tree']['sha'], 'tree': entries});
    final nc = await _req('POST', '/repos/$o/$r/git/commits', body: {'message': msg, 'tree': t['sha'], 'parents': [head]});
    await _req('PATCH', '/repos/$o/$r/git/refs/heads/$branch', body: {'sha': nc['sha']});
  }

  Map<String, dynamic> _entry(String path, String? sha) => {'path': path, 'mode': '100644', 'type': 'blob', 'sha': sha};

  Future<List<Map<String, dynamic>>> _blobsUnder(String o, String r, String branch, String path) async {
    final t = await _req('GET', '/repos/$o/$r/git/trees/${Uri.encodeComponent(branch)}', q: {'recursive': '1'});
    return (t['tree'] as List)
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => e['type'] == 'blob' && (e['path'] == path || (e['path'] as String).startsWith('$path/')))
        .toList();
  }

  /// يحذف ملفًا أو مجلدًا (مع كل ما بداخله) في commit واحد.
  Future<void> deletePath(String o, String r, String branch, String path) async {
    final l = await _blobsUnder(o, r, branch, path);
    if (l.isEmpty) throw GhError('لم يُعثر على المسار في المستودع');
    await commitChanges(o, r, branch, [for (final e in l) _entry(e['path'] as String, null)], 'Delete $path via TM-VIP');
  }

  /// يعدّل اسم ملف أو مجلد (مع نقل كل محتوياته) في commit واحد.
  Future<void> renamePath(String o, String r, String branch, String from, String to) async {
    final l = await _blobsUnder(o, r, branch, from);
    if (l.isEmpty) throw GhError('لم يُعثر على المسار في المستودع');
    final entries = <Map<String, dynamic>>[];
    for (final e in l) {
      final old = e['path'] as String;
      final np = old == from ? to : '$to${old.substring(from.length)}';
      entries.add({'path': np, 'mode': e['mode'], 'type': 'blob', 'sha': e['sha']});
      entries.add(_entry(old, null));
    }
    await commitChanges(o, r, branch, entries, 'Rename $from to $to via TM-VIP');
  }

  /// يفك ZIP ويرفع كل ملفاته في commit واحد. إن كان كل المحتوى داخل مجلد جذر واحد يُرفع محتواه مباشرة.
  Future<int> pushZip(String o, String r, String branch, Uint8List zip,
      {String prefix = '', bool dropAutoReadme = false, void Function(int done, int total)? onProgress}) async {
    final arc = ZipDecoder().decodeBytes(zip);
    final files = arc.files
        .where((f) => f.isFile && !f.name.startsWith('__MACOSX/') && !f.name.endsWith('.DS_Store'))
        .toList();
    if (files.isEmpty) throw GhError('ملف ZIP فارغ');
    final roots = files.map((f) => f.name.split('/').first).toSet();
    final strip = roots.length == 1 && files.every((f) => f.name.contains('/'));
    String pathOf(ArchiveFile f) {
      var p = f.name;
      if (strip) p = p.substring(p.indexOf('/') + 1);
      return prefix.isEmpty ? p : '$prefix/$p';
    }

    final entries = <Map<String, dynamic>>[];
    var done = 0;
    var next = 0;
    final total = files.length;
    Future<void> worker() async {
      while (true) {
        final i = next++;
        if (i >= files.length) return;
        final f = files[i];
        final sha = await _blob(o, r, f.content as List<int>);
        entries.add(_entry(pathOf(f), sha));
        onProgress?.call(++done, total);
      }
    }

    await Future.wait(List.generate(5, (_) => worker()));
    if (dropAutoReadme && !entries.any((e) => e['path'] == 'README.md')) {
      entries.add(_entry('README.md', null));
    }
    await commitChanges(o, r, branch, entries, 'Upload via TM-VIP');
    return total;
  }

  // ---------- البناء (GitHub Actions) ----------
  Future<List<dynamic>> runs(String o, String r) async {
    final j = await _req('GET', '/repos/$o/$r/actions/runs', q: {'per_page': '10'});
    return List<dynamic>.from(j['workflow_runs']);
  }

  /// Counts completed successful and failed runs across GitHub's available run history.
  Future<Map<String, int>> runCounts(String o, String r) async {
    var success = 0;
    var failure = 0;
    var page = 1;
    while (true) {
      final j = await _req('GET', '/repos/$o/$r/actions/runs',
          q: {'per_page': '100', 'page': '$page'});
      final items = List<dynamic>.from(j['workflow_runs'] ?? const []);
      for (final run in items) {
        if (run['status'] != 'completed') continue;
        if (run['conclusion'] == 'success') success++;
        if (run['conclusion'] == 'failure') failure++;
      }
      if (items.length < 100) break;
      page++;
    }
    return {'success': success, 'failure': failure};
  }

  Future<List<dynamic>> jobs(String o, String r, int runId) async {
    final j = await _req('GET', '/repos/$o/$r/actions/runs/$runId/jobs');
    return List<dynamic>.from(j['jobs']);
  }

  Future<String> jobLog(String o, String r, int jobId) async {
    final req = http.Request('GET', Uri.parse('$_api/repos/$o/$r/actions/jobs/$jobId/logs'))
      ..headers.addAll(_h)
      ..followRedirects = false;
    final res = await http.Response.fromStream(await req.send());
    if (res.statusCode == 301 || res.statusCode == 302) {
      final loc = res.headers['location'];
      if (loc != null) {
        final r2 = await http.get(Uri.parse(loc));
        return utf8.decode(r2.bodyBytes, allowMalformed: true);
      }
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return utf8.decode(res.bodyBytes, allowMalformed: true);
    throw GhError('تعذّر جلب السجل (${res.statusCode})');
  }

  Future<List<dynamic>> artifacts(String o, String r, int runId) async {
    final j = await _req('GET', '/repos/$o/$r/actions/runs/$runId/artifacts');
    return List<dynamic>.from(j['artifacts']);
  }

  /// رابط APK العام المنشور كأصل في GitHub Release الخاص بتشغيلة البناء.
  Future<String> releaseApkUrl(String o, String r, int runNumber) async {
    final tag = 'build-$runNumber';
    Map<String, dynamic> release;
    try {
      release = Map<String, dynamic>.from(await _req(
        'GET',
        '/repos/$o/$r/releases/tags/${Uri.encodeComponent(tag)}',
      ));
    } on GhError catch (e) {
      if (e.code == 404) {
        throw GhError('لم يُنشر رابط مباشر لهذه التشغيلة. ستتوفر الروابط للتشغيلات الجديدة بعد نشر APK في Release.');
      }
      rethrow;
    }
    final assets = List<dynamic>.from(release['assets'] ?? const []);
    Map<String, dynamic>? apk;
    for (final item in assets) {
      if (item is Map && item['name'] == 'app-release.apk') {
        apk = Map<String, dynamic>.from(item);
        break;
      }
    }
    final url = apk?['browser_download_url'] as String?;
    if (url == null || url.isEmpty) {
      throw GhError('لم يُنشر ملف APK كرابط عام لهذه التشغيلة بعد.');
    }
    return url;
  }

  /// ينزّل ملف artifact (ZIP) مع تتبّع التقدّم.
  Future<Uint8List> downloadArtifact(String o, String r, int id, {void Function(int got, int? total)? onProgress}) async {
    final req = http.Request('GET', Uri.parse('$_api/repos/$o/$r/actions/artifacts/$id/zip'))
      ..headers.addAll(_h)
      ..followRedirects = false;
    final res = await http.Response.fromStream(await req.send());
    final loc = res.headers['location'];
    if ((res.statusCode == 301 || res.statusCode == 302) && loc != null) {
      final client = http.Client();
      try {
        final sr = await client.send(http.Request('GET', Uri.parse(loc)));
        if (sr.statusCode < 200 || sr.statusCode >= 300) throw GhError('تعذّر التنزيل (${sr.statusCode})');
        final buf = BytesBuilder(copy: false);
        var got = 0;
        await for (final chunk in sr.stream) {
          buf.add(chunk);
          got += chunk.length;
          onProgress?.call(got, sr.contentLength);
        }
        return buf.takeBytes();
      } finally {
        client.close();
      }
    }
    throw GhError('تعذّر تنزيل الملف (${res.statusCode})');
  }

  Future<void> rerun(String o, String r, int id) async {
    await _req('POST', '/repos/$o/$r/actions/runs/$id/rerun');
  }

  Future<void> deleteRun(String o, String r, int id) async {
    await _req('DELETE', '/repos/$o/$r/actions/runs/$id');
  }

  /// Deletes every workflow run in the repository, including older pages.
  Future<int> deleteAllRuns(String o, String r) async {
    final ids = <int>[];
    var page = 1;
    while (true) {
      final j = await _req('GET', '/repos/$o/$r/actions/runs',
          q: {'per_page': '100', 'page': '$page'});
      final items = List<dynamic>.from(j['workflow_runs'] ?? const []);
      if (items.isEmpty) break;
      for (final item in items) {
        final id = (item['id'] as num?)?.toInt();
        if (id != null) ids.add(id);
      }
      if (items.length < 100) break;
      page++;
    }
    var deleted = 0;
    for (final id in ids) {
      await deleteRun(o, r, id);
      deleted++;
    }
    return deleted;
  }

  Future<void> dispatch(String o, String r, String branch) async {
    final w = await _req('GET', '/repos/$o/$r/actions/workflows');
    final l = (w['workflows'] as List).where((x) => x['state'] == 'active').toList();
    if (l.isEmpty) throw GhError('لا يوجد Workflow في هذا المستودع');
    await _req('POST', '/repos/$o/$r/actions/workflows/${l.first['id']}/dispatches', body: {'ref': branch});
  }

  // ---------- الدخول بحساب GitHub (Device Flow) ----------
  static Future<Map<String, dynamic>> deviceCode(String cid) async {
    final res = await http.post(Uri.parse('https://github.com/login/device/code'),
        headers: {'Accept': 'application/json'}, body: {'client_id': cid, 'scope': 'repo workflow'});
    final j = jsonDecode(res.body);
    if (j['device_code'] == null) throw GhError(j['error_description']?.toString() ?? 'تعذّر بدء الدخول');
    return Map<String, dynamic>.from(j);
  }

  static Future<String?> pollToken(String cid, Map<String, dynamic> dc, bool Function() cancelled) async {
    var interval = (dc['interval'] as int?) ?? 5;
    final end = DateTime.now().add(Duration(seconds: (dc['expires_in'] as int?) ?? 900));
    while (DateTime.now().isBefore(end)) {
      await Future.delayed(Duration(seconds: interval));
      if (cancelled()) return null;
      final res = await http.post(Uri.parse('https://github.com/login/oauth/access_token'),
          headers: {'Accept': 'application/json'},
          body: {
            'client_id': cid,
            'device_code': dc['device_code'] as String,
            'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
          });
      final j = jsonDecode(res.body);
      if (j['access_token'] != null) return j['access_token'] as String;
      final e = j['error'];
      if (e == 'slow_down') {
        interval += 5;
      } else if (e != 'authorization_pending') {
        throw GhError(j['error_description']?.toString() ?? '$e');
      }
    }
    return null;
  }
}
