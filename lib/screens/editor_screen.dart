import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';

TextStyle mono(Color c) => TextStyle(fontFamily: 'monospace', fontSize: 14, height: 1.6, color: c);

class EditorScreen extends StatefulWidget {
  final String owner, repo, branch, path;
  final bool isNew;
  const EditorScreen({super.key, required this.owner, required this.repo, required this.branch, required this.path, this.isNew = false});
  @override
  State<EditorScreen> createState() => _EditorState();
}

class _EditorState extends State<EditorScreen> {
  final ctrl = TextEditingController();
  final undo = UndoHistoryController();
  final focus = FocusNode();
  String? sha;
  bool loading = true, saving = false;
  String? err;

  String get name => widget.path.split('/').last;

  @override
  void initState() {
    super.initState();
    ctrl.addListener(() => setState(() {}));
    if (widget.isNew) {
      loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    ctrl.dispose();
    undo.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final f = await app.gh!.getFile(widget.owner, widget.repo, widget.path, widget.branch);
      sha = f['sha'] as String?;
      ctrl.text = utf8.decode(f['bytes'] as Uint8List);
    } on FormatException {
      err = 'هذا ملف ثنائي ولا يمكن تحريره كنص';
    } catch (e) {
      err = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      await app.gh!.putFile(widget.owner, widget.repo, widget.path, utf8.encode(ctrl.text),
          '${widget.isNew && sha == null ? 'Add' : 'Update'} $name via TM-VIP', widget.branch, sha: sha);
      sha = await app.gh!.shaOf(widget.owner, widget.repo, widget.path, widget.branch);
      if (mounted) snack(context, 'تم الحفظ');
    } catch (e) {
      if (mounted) snack(context, 'تعذّر الحفظ: $e');
    }
    if (mounted) setState(() => saving = false);
  }

  Future<void> _find() async {
    final q = await askText(context, 'بحث في الملف');
    if (q == null || q.isEmpty) return;
    final t = ctrl.text;
    final from = ctrl.selection.isValid ? ctrl.selection.end : 0;
    var i = t.indexOf(q, from);
    if (i < 0) i = t.indexOf(q);
    if (i < 0) {
      if (mounted) snack(context, 'لا توجد نتائج');
      return;
    }
    focus.requestFocus();
    ctrl.selection = TextSelection(baseOffset: i, extentOffset: i + q.length);
  }

  @override
  Widget build(BuildContext context) {
    final lines = ctrl.text.split('\n');
    final longest = lines.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    final w = math.max(MediaQuery.of(context).size.width - 110, longest * 8.6 + 40);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconBtn(Icons.arrow_back, 'رجوع', () => Navigator.pop(context)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(name, textDirection: TextDirection.ltr, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  const SizedBox(width: 8),
                  IconBtn(Icons.search, 'بحث', err == null ? _find : null),
                  const SizedBox(width: 6),
                  IconBtn(Icons.redo, 'إعادة', err == null ? () => undo.redo() : null),
                  const SizedBox(width: 6),
                  IconBtn(Icons.undo, 'تراجع', err == null ? () => undo.undo() : null),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
                  child: loading
                      ? const Center(child: CircularProgressIndicator(color: C.accent))
                      : err != null
                          ? Center(child: Text(err!, style: const TextStyle(color: C.bad)))
                          : Directionality(
                              textDirection: TextDirection.ltr,
                              child: SingleChildScrollView(
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(width: 34, child: Text(List.generate(lines.length, (i) => '${i + 1}').join('\n'), textAlign: TextAlign.right, style: mono(C.dim))),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: SizedBox(
                                          width: w,
                                          child: TextField(
                                            controller: ctrl,
                                            focusNode: focus,
                                            undoController: undo,
                                            maxLines: null,
                                            autocorrect: false,
                                            enableSuggestions: false,
                                            keyboardType: TextInputType.multiline,
                                            cursorColor: C.accent,
                                            style: mono(C.text),
                                            decoration: const InputDecoration.collapsed(hintText: null),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: SizedBox(
                  width: 200,
                  child: Btn(saving ? 'جارٍ الحفظ…' : 'حفظ', icon: Icons.save_outlined, kind: 1, height: 56, onTap: (saving || err != null || loading) ? null : _save),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
