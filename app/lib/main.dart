import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const SadikDriveApp());
}

// ---------- File model + storage ----------

class AppFile {
  String id;
  String name;
  int size;
  String type;
  String path;
  int addedAt;
  bool vault;
  bool star;
  String tgFileId;

  AppFile({
    required this.id,
    required this.name,
    required this.size,
    required this.type,
    required this.path,
    required this.addedAt,
    this.vault = false,
    this.star = false,
    this.tgFileId = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'type': type,
        'path': path,
        'addedAt': addedAt,
        'vault': vault,
        'star': star,
        'tgFileId': tgFileId,
      };

  factory AppFile.fromJson(Map<String, dynamic> j) => AppFile(
        id: j['id'] as String? ?? '',
        name: j['name'] as String? ?? 'Unnamed',
        size: (j['size'] as num?)?.toInt() ?? 0,
        type: j['type'] as String? ?? '',
        path: j['path'] as String? ?? '',
        addedAt: (j['addedAt'] as num?)?.toInt() ?? 0,
        vault: j['vault'] as bool? ?? false,
        star: j['star'] as bool? ?? false,
        tgFileId: j['tgFileId'] as String? ?? '',
      );
}

class Store {
  static const String filesKey = 'sd_files';
  static const String pinKey = 'sd_pin_hash';
  static const String recoveryKey = 'sd_recovery_hash';
  static const String darkKey = 'sd_dark';
  static const String tgKey = 'sd_tg';
  static const String emailKey = 'sd_recovery_email';

  static Future<List<AppFile>> loadFiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(filesKey);
    if (raw == null || raw.isEmpty) return <AppFile>[];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => AppFile.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <AppFile>[];
    }
  }

  static Future<void> saveFiles(List<AppFile> files) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        filesKey, jsonEncode(files.map((f) => f.toJson()).toList()));
  }

  static String sha(String s) => sha256.convert(utf8.encode(s)).toString();

  static String fmtSize(int n) {
    if (n < 1024) return '$n B';
    if (n < 1048576) return '${(n / 1024).toStringAsFixed(0)} KB';
    if (n < 1073741824) return '${(n / 1048576).toStringAsFixed(1)} MB';
    return '${(n / 1073741824).toStringAsFixed(1)} GB';
  }

  static String fmtDate(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    const months = [
      'জানু', 'ফেব্রু', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
      'জুলাই', 'আগস্ট', 'সেপ্টে', 'অক্টো', 'নভে', 'ডিসে'
    ];
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    String b(int n) =>
        n.toString().split('').map((c) => bn[int.parse(c)]).join('');
    return '${b(d.day)} ${months[d.month - 1]} ${b(d.year)}';
  }

  static String newId(String p) =>
      p + DateTime.now().millisecondsSinceEpoch.toString() +
      Random().nextInt(9999).toString();

  static String recoveryCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random();
    String g() =>
        List.generate(4, (_) => chars[r.nextInt(chars.length)]).join('');
    return 'SD-${g()}-${g()}';
  }

  static String guessType(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.jpg') || n.endsWith('.jpeg') || n.endsWith('.png') ||
        n.endsWith('.gif') || n.endsWith('.webp') || n.endsWith('.heic')) {
      return 'image/jpeg';
    }
    if (n.endsWith('.mp4') || n.endsWith('.mov') || n.endsWith('.mkv') ||
        n.endsWith('.webm')) {
      return 'video/mp4';
    }
    if (n.endsWith('.mp3') || n.endsWith('.wav') || n.endsWith('.ogg') ||
        n.endsWith('.m4a')) {
      return 'audio/mpeg';
    }
    if (n.endsWith('.pdf')) return 'application/pdf';
    if (n.endsWith('.txt') || n.endsWith('.md') || n.endsWith('.csv')) {
      return 'text/plain';
    }
    if (n.endsWith('.doc') || n.endsWith('.docx')) {
      return 'application/msword';
    }
    return 'application/octet-stream';
  }
}

// ---------- App ----------

class SadikDriveApp extends StatefulWidget {
  const SadikDriveApp({super.key});

  @override
  State<SadikDriveApp> createState() => _SadikDriveAppState();
}

class _SadikDriveAppState extends State<SadikDriveApp> {
  bool _dark = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _dark = prefs.getBool(Store.darkKey) ?? true;
    });
  }

  Future<void> _toggleDark(bool v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(Store.darkKey, v);
    if (!mounted) return;
    setState(() {
      _dark = v;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SadikDrive',
      debugShowCheckedModeBanner: false,
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.black,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.black,
        brightness: Brightness.dark,
      ),
      home: HomeShell(dark: _dark, onToggleDark: _toggleDark),
    );
  }
}

class HomeShell extends StatefulWidget {
  final bool dark;
  final ValueChanged<bool> onToggleDark;

  const HomeShell({super.key, required this.dark, required this.onToggleDark});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  String _filter = 'all';

  void _goFiles(String filter) {
    setState(() {
      _filter = filter;
      _index = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(onOpenFiles: _goFiles),
      FilesPage(filter: _filter, key: ValueKey(_filter)),
      const CloudPage(),
      const SearchPage(),
      SettingsPage(dark: widget.dark, onToggleDark: widget.onToggleDark),
    ];
    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        type: BottomNavigationBarType.fixed,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.folder), label: 'Files'),
          BottomNavigationBarItem(icon: Icon(Icons.send), label: 'Cloud'),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: 'Search'),
          BottomNavigationBarItem(
              icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

// ---------- Home ----------

class HomePage extends StatelessWidget {
  final ValueChanged<String> onOpenFiles;

  const HomePage({super.key, required this.onOpenFiles});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _libRow(BuildContext context, String icon, String title, String sub,
      VoidCallback onTap) {
    return ListTile(
      leading: CircleAvatar(
          child: Text(icon, style: const TextStyle(fontSize: 20))),
      title: Text(title),
      subtitle: Text(sub),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        children: [
          Text(_greeting(), style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 4),
          const Text('𝚂𝚊𝚍𝚒𝚔 𝙳𝚛𝚒𝚟𝚎',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
          const Text('Android · Personal — শুধু তোমার ফোনের জন্য'),
          const SizedBox(height: 14),
          const Card(
            child: ListTile(
              leading: Icon(Icons.lock),
              title: Text('🔒 Safe & Private'),
              subtitle: Text(
                  'তোমার ফাইল শুধু এই ফোনের ভেতরে থাকে, কোথাও upload হয় না। Vault-এর ফাইল PIN ছাড়া খোলে না।'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock, size: 36),
              title: const Text('Private Vault'),
              subtitle: const Text('PIN দিয়ে লক করা'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const VaultPage()));
              },
            ),
          ),
          const SizedBox(height: 8),
          const Text('Library',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          Card(
            child: Column(
              children: [
                _libRow(context, '🖼️', 'Photos & videos', 'ছবি আর ভিডিও ফাইল',
                    () => onOpenFiles('media')),
                _libRow(context, '🎵', 'Music', 'Songs, albums, playlists',
                    () => onOpenFiles('audio')),
                _libRow(context, '📄', 'Documents', 'PDF, Word, text আরো অনেক',
                    () => onOpenFiles('docs')),
                _libRow(context, '☁️', 'Telegram Cloud', 'Telegram-এ পাঠানো ফাইল',
                    () => onOpenFiles('cloud')),
                _libRow(context, '🙂', 'People', 'Grouped by face — এই version-এ নেই',
                    () {
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('People'),
                      content: const Text(
                          'Face দিয়ে group করা এই version-এ নেই — এটার জন্য native ML (ML Kit) লাগবে, পরের ধাপে আসবে।'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('OK')),
                      ],
                    ),
                  );
                }),
                _libRow(context, '⭐', 'Starred', 'Cloud and device',
                    () => onOpenFiles('starred')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Files ----------

class FilesPage extends StatefulWidget {
  final String filter;

  const FilesPage({super.key, this.filter = 'all'});

  @override
  State<FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<FilesPage> {
  List<AppFile> _files = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await Store.loadFiles();
    if (!mounted) return;
    setState(() => _files = list);
  }

  List<AppFile> get _shown {
    var out = _files.where((f) => !f.vault).toList();
    switch (widget.filter) {
      case 'media':
        out = out
            .where((f) =>
                f.type.startsWith('image/') || f.type.startsWith('video/'))
            .toList();
        break;
      case 'audio':
        out = out.where((f) => f.type.startsWith('audio/')).toList();
        break;
      case 'docs':
        out = out
            .where((f) =>
                f.type == 'application/pdf' ||
                f.type.startsWith('text/') ||
                f.type.contains('msword') ||
                f.name.toLowerCase().endsWith('.docx'))
            .toList();
        break;
      case 'cloud':
        out = out.where((f) => f.tgFileId.isNotEmpty).toList();
        break;
      case 'starred':
        out = out.where((f) => f.star).toList();
        break;
    }
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      out = out.where((f) => f.name.toLowerCase().contains(q)).toList();
    }
    out.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    return out;
  }

  String _title() {
    switch (widget.filter) {
      case 'media':
        return 'Photos & videos';
      case 'audio':
        return 'Music';
      case 'docs':
        return 'Documents';
      case 'cloud':
        return '☁️ Telegram Cloud';
      case 'starred':
        return 'Starred';
      default:
        return 'সব ফাইল';
    }
  }

  void _msg(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _addFiles() async {
    final result = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (result == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final filesDir = Directory('${dir.path}/files');
    if (!await filesDir.exists()) await filesDir.create(recursive: true);
    var changed = false;
    for (final pf in result.files) {
      if (pf.path == null) continue;
      final src = File(pf.path!);
      final id = Store.newId('f');
      final dest = File('${filesDir.path}/${id}_${pf.name}');
      try {
        await src.copy(dest.path);
      } catch (_) {
        continue;
      }
      final stat = await dest.stat();
      _files.add(AppFile(
        id: id,
        name: pf.name,
        size: stat.size,
        type: Store.guessType(pf.name),
        path: dest.path,
        addedAt: DateTime.now().millisecondsSinceEpoch,
      ));
      changed = true;
    }
    if (changed) {
      await Store.saveFiles(_files);
      if (!mounted) return;
      setState(() {});
      _msg('ফাইল যোগ হয়েছে');
    }
  }

  Future<void> _delete(AppFile f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete করবে?'),
        content: Text(f.name),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('না')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await File(f.path).delete();
    } catch (_) {}
    _files.removeWhere((x) => x.id == f.id);
    await Store.saveFiles(_files);
    if (mounted) setState(() {});
  }

  Future<void> _toggleStar(AppFile f) async {
    f.star = !f.star;
    await Store.saveFiles(_files);
    if (mounted) setState(() {});
  }

  Future<void> _toggleVault(AppFile f) async {
    f.vault = !f.vault;
    await Store.saveFiles(_files);
    if (mounted) setState(() {});
    _msg(f.vault ? 'Vault-এ গেল' : 'Vault থেকে বের করা হয়েছে');
  }

  Future<void> _uploadToTelegram(AppFile f) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(Store.tgKey);
    Map<String, dynamic> tg = {};
    if (raw != null && raw.isNotEmpty) {
      try {
        tg = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    final token = (tg['bot_token'] as String? ?? '').trim();
    final chatId = (tg['chat_id'] as String? ?? '').trim();
    if (token.isEmpty || chatId.isEmpty) {
      _msg('আগে Cloud page-এ Bot token আর chat id বসিয়ে save করো।');
      return;
    }
    if (f.size > 50 * 1024 * 1024) {
      _msg('এই ফাইল 50 MB-এর বেশি — Bot দিয়ে পাঠানো যায় না।');
      return;
    }
    _msg('⏳ Telegram-এ পাঠানো হচ্ছে: ${f.name}');
    try {
      final req = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.telegram.org/bot$token/sendDocument'),
      );
      req.fields['chat_id'] = chatId;
      req.fields['caption'] = 'SadikDrive: ${f.name}';
      req.files.add(await http.MultipartFile.fromPath('document', f.path,
          filename: f.name));
      final res = await req.send();
      final body = await res.stream.bytesToString();
      final j = jsonDecode(body) as Map<String, dynamic>;
      if (j['ok'] == true &&
          j['result'] != null &&
          j['result']['document'] != null) {
        f.tgFileId = j['result']['document']['file_id'] as String? ?? '';
        await Store.saveFiles(_files);
        if (!mounted) return;
        setState(() {});
        _msg('✅ Telegram-এ গেছে: ${f.name}');
      } else {
        _msg('❌ Telegram বলেছে: ${j['description'] ?? 'অজানা error'}');
      }
    } catch (_) {
      _msg('❌ Internet বা Telegram-এ পৌঁছানো যায়নি।');
    }
  }

  void _details(AppFile f) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: Text(
          'Size: ${Store.fmtSize(f.size)}\n'
          'Type: ${f.type}\n'
          'যোগ করা: ${Store.fmtDate(f.addedAt)}\n'
          'Vault: ${f.vault ? 'হ্যাঁ' : 'না'}\n'
          'Starred: ${f.star ? 'হ্যাঁ' : 'না'}\n'
          'Telegram: ${f.tgFileId.isNotEmpty ? '☁️ পাঠানো হয়েছে' : 'যায়নি'}',
        ),
        actions: [
          TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _toggleVault(f);
              },
              child: Text(f.vault ? 'Vault থেকে বের করো' : 'Vault-এ পাঠাও')),
          TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _delete(f);
              },
              child: const Text('Delete')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('বন্ধ করো')),
        ],
      ),
    );
  }

  IconData _iconFor(AppFile f) {
    if (f.type.startsWith('image/')) return Icons.image;
    if (f.type.startsWith('video/')) return Icons.videocam;
    if (f.type.startsWith('audio/')) return Icons.music_note;
    if (f.type == 'application/pdf') return Icons.picture_as_pdf;
    return Icons.insert_drive_file;
  }

  @override
  Widget build(BuildContext context) {
    final list = _shown;
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(_title(),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: 'Add file',
                  onPressed: _addFiles,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search files',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: list.isEmpty
                ? const Center(child: Text('এখনো কোনো ফাইল নেই।'))
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final f = list[i];
                      return ListTile(
                        leading: Icon(_iconFor(f), size: 36),
                        title: Text(f.name,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                            '${Store.fmtSize(f.size)} · ${Store.fmtDate(f.addedAt)}${f.tgFileId.isNotEmpty ? ' · ☁️ Telegram' : ''}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(f.star
                                  ? Icons.star
                                  : Icons.star_border),
                              onPressed: () => _toggleStar(f),
                            ),
                            IconButton(
                              icon: const Icon(Icons.cloud_upload),
                              onPressed: () => _uploadToTelegram(f),
                            ),
                          ],
                        ),
                        onTap: () => _details(f),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------- Vault ----------

class VaultPage extends StatefulWidget {
  const VaultPage({super.key});

  @override
  State<VaultPage> createState() => _VaultPageState();
}

class _VaultPageState extends State<VaultPage> {
  bool _hasPin = false;
  bool _unlocked = false;
  bool _showRecovery = false;
  String _recoveryCode = '';
  List<AppFile> _vaultFiles = [];
  final _pinCtrl = TextEditingController();
  final _pin2Ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    _pin2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = await Store.loadFiles();
    if (!mounted) return;
    setState(() {
      _hasPin = (prefs.getString(Store.pinKey) ?? '').isNotEmpty;
      _vaultFiles = list.where((f) => f.vault).toList();
    });
  }

  void _msg(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _setupPin() async {
    final pin = _pinCtrl.text.trim();
    final pin2 = _pin2Ctrl.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      _msg('৪ সংখ্যার PIN দাও');
      return;
    }
    if (pin != pin2) {
      _msg('দুইবার একই PIN দাও');
      return;
    }
    final code = Store.recoveryCode();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(Store.pinKey, Store.sha(pin));
    await prefs.setString(Store.recoveryKey, Store.sha(code));
    if (!mounted) return;
    setState(() {
      _hasPin = true;
      _unlocked = true;
      _showRecovery = true;
      _recoveryCode = code;
    });
  }

  Future<void> _unlock() async {
    final pin = _pinCtrl.text.trim();
    if (pin.isEmpty) {
      _msg('PIN দাও');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(Store.pinKey) ?? '';
    if (Store.sha(pin) == saved) {
      if (!mounted) return;
      setState(() => _unlocked = true);
    } else {
      _msg('ভুল PIN');
    }
  }

  Future<void> _moveOut(AppFile f) async {
    final list = await Store.loadFiles();
    final x = list.firstWhere((e) => e.id == f.id, orElse: () => f);
    x.vault = false;
    await Store.saveFiles(list);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('🔒 Private Vault')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: !_hasPin
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                      'Vault-এর জন্য ৪ সংখ্যার PIN বসাও। PIN ভুলে গেলে recovery code দিয়ে ফেরানো যাবে।'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                        labelText: '৪ সংখ্যার PIN',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _pin2Ctrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                        labelText: 'PIN আবার দাও',
                        border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                      onPressed: _setupPin,
                      child: const Text('PIN সেট করো')),
                ],
              )
            : !_unlocked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                          'Vault লক করা আছে। খুলতে ৪ সংখ্যার PIN দাও।'),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pinCtrl,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        decoration: const InputDecoration(
                            labelText: '৪ সংখ্যার PIN',
                            border: OutlineInputBorder()),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                          onPressed: _unlock, child: const Text('খোলো')),
                    ],
                  )
                : _showRecovery
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PIN সেট হয়েছে! এই recovery code-টা লিখে রাখো, আর কাউকে দিও না। এটা আর দেখা যাবে না।',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          SelectableText(
                            _recoveryCode,
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () =>
                                setState(() => _showRecovery = false),
                            child: const Text('লিখে রেখেছি'),
                          ),
                        ],
                      )
                    : _vaultFiles.isEmpty
                        ? const Text(
                            'Vault-এ এখনো কোনো ফাইল নেই। Files-এ ফাইলের details থেকে "Vault-এ পাঠাও" চাপলেই এখানে আসবে।')
                        : ListView.builder(
                            itemCount: _vaultFiles.length,
                            itemBuilder: (_, i) {
                              final f = _vaultFiles[i];
                              return ListTile(
                                leading: const Icon(Icons.lock),
                                title: Text(f.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                                subtitle: Text(
                                    '${Store.fmtSize(f.size)} · ${Store.fmtDate(f.addedAt)}'),
                                trailing: TextButton(
                                  onPressed: () => _moveOut(f),
                                  child: const Text('বের করো'),
                                ),
                              );
                            },
                          ),
      ),
    );
  }
}

// ---------- Cloud ----------

class CloudPage extends StatefulWidget {
  const CloudPage({super.key});

  @override
  State<CloudPage> createState() => _CloudPageState();
}

class _CloudPageState extends State<CloudPage> {
  final _apiId = TextEditingController();
  final _apiHash = TextEditingController();
  final _phone = TextEditingController();
  final _token = TextEditingController();
  final _chatId = TextEditingController();
  String _status = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _apiId.dispose();
    _apiHash.dispose();
    _phone.dispose();
    _token.dispose();
    _chatId.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(Store.tgKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final tg = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _apiId.text = tg['api_id'] as String? ?? '';
        _apiHash.text = tg['api_hash'] as String? ?? '';
        _phone.text = tg['phone'] as String? ?? '';
        _token.text = tg['bot_token'] as String? ?? '';
        _chatId.text = tg['chat_id'] as String? ?? '';
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        Store.tgKey,
        jsonEncode({
          'api_id': _apiId.text.trim(),
          'api_hash': _apiHash.text.trim(),
          'phone': _phone.text.trim(),
          'bot_token': _token.text.trim(),
          'chat_id': _chatId.text.trim(),
        }));
    if (!mounted) return;
    setState(() => _status =
        '✅ Setup save হয়েছে — শুধু এই ফোনে আছে, কোথাও upload হয়নি।');
  }

  Future<void> _testBot() async {
    final token = _token.text.trim();
    if (token.isEmpty) {
      setState(
          () => _status = '❌ আগে Bot token দাও (@BotFather থেকে পাওয়া token)।');
      return;
    }
    setState(() => _status = '⏳ Bot test করা হচ্ছে…');
    try {
      final res = await http
          .get(Uri.parse('https://api.telegram.org/bot$token/getMe'));
      final j = jsonDecode(res.body) as Map<String, dynamic>;
      if (!mounted) return;
      if (j['ok'] == true && j['result'] != null) {
        final name =
            j['result']['first_name'] ?? j['result']['username'] ?? 'Bot';
        setState(() => _status =
            '✅ Bot connect হয়েছে — Bot: $name (@${j['result']['username'] ?? ''})। এটা শুধু Bot test, user login নয়।');
      } else {
        setState(() => _status =
            '❌ Bot connect হয়নি — token ঠিক আছে কিনা দেখো। Telegram বলেছে: ${j['description'] ?? 'অজানা error'}।');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = '❌ Internet বা Telegram-এ পৌঁছানো যায়নি।');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        children: [
          const Text(
            'Your Telegram, now a cloud drive.',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text('Files stay in your own account. Private and free.'),
          const SizedBox(height: 14),
          const Text(
            'Connect Telegram — প্রথম ধাপ (setup)',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
              'Bot দিয়ে 50 MB পর্যন্ত file Telegram-এ পাঠানো যায়। পুরো MTProto user login (TDLib) পরের ধাপে আসবে।'),
          const SizedBox(height: 12),
          TextField(
            controller: _apiId,
            decoration: const InputDecoration(
                labelText: 'api_id — my.telegram.org থেকে',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _apiHash,
            obscureText: true,
            decoration: const InputDecoration(
                labelText: 'api_hash — গোপন রাখো',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
                labelText: 'ফোন নম্বর, যেমন: +8801XXXXXXXXX',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _token,
            obscureText: true,
            decoration: const InputDecoration(
                labelText: 'Bot token — @BotFather থেকে',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _chatId,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Chat id', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton(
                  onPressed: _save, child: const Text('💾 Save করো')),
              const SizedBox(width: 8),
              ElevatedButton(
                  onPressed: _testBot, child: const Text('🤖 Bot test')),
            ],
          ),
          const SizedBox(height: 12),
          Text(_status),
        ],
      ),
    );
  }
}

// ---------- Search ----------

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  List<AppFile> _files = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await Store.loadFiles();
    if (!mounted) return;
    setState(() => _files = list);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final list = _query.isEmpty
        ? <AppFile>[]
        : _files.where((f) => f.name.toLowerCase().contains(q)).toList();
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search files, photos, people',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: _query.isEmpty
                ? const Center(
                    child: Text('নাম লিখলেই সব ফাইলের ভেতর থেকে খুঁজে দেবে।'))
                : list.isEmpty
                    ? const Center(child: Text('কিছু পাওয়া যায়নি।'))
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final f = list[i];
                          return ListTile(
                            leading:
                                const Icon(Icons.insert_drive_file),
                            title: Text(f.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                                '${Store.fmtSize(f.size)} · ${Store.fmtDate(f.addedAt)}'),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// ---------- Settings ----------

class SettingsPage extends StatefulWidget {
  final bool dark;
  final ValueChanged<bool> onToggleDark;

  const SettingsPage(
      {super.key, required this.dark, required this.onToggleDark});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _email = TextEditingController();
  final _token = TextEditingController();
  final _chatId = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _chatId.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(Store.tgKey);
    Map<String, dynamic> tg = {};
    if (raw != null && raw.isNotEmpty) {
      try {
        tg = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _email.text = prefs.getString(Store.emailKey) ?? '';
      _token.text = tg['bot_token'] as String? ?? '';
      _chatId.text = tg['chat_id'] as String? ?? '';
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(Store.emailKey, _email.text.trim());
    final raw = prefs.getString(Store.tgKey);
    Map<String, dynamic> tg = {};
    if (raw != null && raw.isNotEmpty) {
      try {
        tg = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    tg['bot_token'] = _token.text.trim();
    tg['chat_id'] = _chatId.text.trim();
    await prefs.setString(Store.tgKey, jsonEncode(tg));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Recovery setup save হয়েছে')));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        children: [
          const Text('Settings',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          SwitchListTile(
            title: const Text('Dark mode'),
            value: widget.dark,
            onChanged: widget.onToggleDark,
          ),
          const SizedBox(height: 12),
          const Text('🔑 Recovery — Gmail / Telegram',
              style: TextStyle(fontWeight: FontWeight.bold)),
          const Text(
              'PIN ভুলে গেলে recovery code যাবে এখানে। PIN ভুলে যাওয়ার আগেই বসিয়ে রাখতে হবে।'),
          const SizedBox(height: 8),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
                labelText: 'Recovery Gmail, যেমন: you@gmail.com',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _token,
            obscureText: true,
            decoration: const InputDecoration(
                labelText: 'Telegram Bot token',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _chatId,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Telegram Chat id',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
              onPressed: _save,
              child: const Text('Recovery setup save করো')),
          const SizedBox(height: 16),
          const Text('About', style: TextStyle(fontWeight: FontWeight.bold)),
          const Text(
              'SadikDrive · Version 0.1.0 (Flutter native) · Android personal version · Telefy-র clone নয়, screenshot দেখে বানানো local app। TDLib (পুরো Telegram login) পরের ধাপে আসবে। Vault-এর PIN শুধু hash হিসেবে থাকে, file encrypt করা হয় না।'),
        ],
      ),
    );
  }
}
