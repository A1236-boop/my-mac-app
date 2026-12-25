import 'dart:async';
import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(const VideoApp());
}

class VideoApp extends StatelessWidget {
  const VideoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '视频播放器',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Player _player = Player();
  late final VideoController _controller = VideoController(_player);
  final List<String> _recent = [];

  String? _currentPath;
  bool _dragging = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  double _volume = 1.0;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<double>? _volumeSub;

  @override
  void initState() {
    super.initState();
    _playingSub = _player.stream.playing.listen((v) {
      if (mounted) setState(() => _playing = v);
    });
    _positionSub = _player.stream.position.listen((v) {
      if (mounted) setState(() => _position = v);
    });
    _durationSub = _player.stream.duration.listen((v) {
      if (mounted) setState(() => _duration = v);
    });
    _volumeSub = _player.stream.volume.listen((v) {
      if (mounted) setState(() => _volume = v);
    });
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('recent') ?? <String>[];
    final existing = saved.where((path) => File(path).existsSync()).toList();
    if (mounted) {
      setState(() {
        _recent
          ..clear()
          ..addAll(existing);
      });
    }
  }

  Future<void> _saveRecent(String path) async {
    _recent.remove(path);
    _recent.insert(0, path);
    while (_recent.length > 5) {
      _recent.removeLast();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('recent', _recent);
    if (mounted) setState(() {});
  }

  Future<void> _open(String path) async {
    if (!File(path).existsSync()) return;
    setState(() => _currentPath = path);
    await _player.open(Media(path), play: true);
    await _saveRecent(path);
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.video,
      withData: false,
    );
    final path = result?.files.single.path;
    if (path != null) {
      await _open(path);
    }
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _volumeSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = _currentPath == null ? _buildEmpty() : _buildPlayer();
    final isDesktop = !Platform.isAndroid && !Platform.isIOS;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentPath == null ? '视频播放器' : p.basename(_currentPath!),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          FilledButton.icon(
            onPressed: _pickFile,
            icon: const Icon(Icons.folder_open),
            label: const Text('打开视频'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: isDesktop
          ? DropTarget(
              onEnter: (_) => setState(() => _dragging = true),
              onLeave: () => setState(() => _dragging = false),
              onDrop: (details) async {
                setState(() => _dragging = false);
                for (final item in details.items) {
                  if (item is DropFileItem && item.localPath != null) {
                    await _open(item.localPath!);
                    break;
                  }
                }
              },
              child: Stack(
                children: [
                  body,
                  if (_dragging)
                    Positioned.fill(
                      child: Container(
                        color: Colors.blue.withValues(alpha: 0.12),
                        alignment: Alignment.center,
                        child: const Card(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              '松开鼠标即可播放视频',
                              style: TextStyle(fontSize: 20),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            )
          : body,
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.video_library_outlined, size: 72, color: Colors.grey),
          const SizedBox(height: 16),
          const Text(
            '把视频文件拖到这里，或点右上角「打开视频」',
            style: TextStyle(fontSize: 18),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            '支持 MP4 / MOV / MKV / AVI 等常见格式',
            style: TextStyle(color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          if (_recent.isNotEmpty) ...[
            const SizedBox(height: 24),
            const SizedBox(width: 320, child: Divider()),
            const Text('最近打开', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 8),
            SizedBox(
              width: 360,
              child: Column(
                children: _recent
                    .map(
                      (path) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.play_circle_outline),
                        title: Text(
                          p.basename(path),
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _open(path),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlayer() {
    final ratio = _duration.inMilliseconds > 0
        ? (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      children: [
        Expanded(
          child: Center(
            child: Video(
              controller: _controller,
              controls: (state) => const SizedBox.shrink(),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            children: [
              Slider(
                value: ratio.toDouble(),
                onChanged: (v) {
                  if (_duration.inMilliseconds > 0) {
                    _player.seek(
                      Duration(
                        milliseconds: (v * _duration.inMilliseconds).toInt(),
                      ),
                    );
                  }
                },
              ),
              Row(
                children: [
                  IconButton(
                    icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                    onPressed: () => _player.playOrPause(),
                  ),
                  Text('${_formatDuration(_position)} / ${_formatDuration(_duration)}'),
                  const Spacer(),
                  const Icon(Icons.volume_up),
                  SizedBox(
                    width: 100,
                    child: Slider(
                      value: _volume,
                      onChanged: (v) => _player.setVolume(v),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.fullscreen),
                    onPressed: () => enterFullscreen(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
