import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String defaultWorkspace = 'tarus-workspace-5j2rj';
const String defaultWorkflowId =
    'fabric-detection-rklv3-2-resnet18-t1-vfabric-detection-rklv3-2-resnet18-t1-logic';
const String workflowHost = 'https://serverless.roboflow.com';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FabricRecognitionApp());
}

class FabricRecognitionApp extends StatelessWidget {
  const FabricRecognitionApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF765548);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tex Lens',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme:
            ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
        scaffoldBackgroundColor: const Color(0xFFFAF7F2),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFFAF7F2)),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
      ),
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
  final ImagePicker _picker = ImagePicker();
  File? _image;
  bool _loading = false;
  String? _error;
  dynamic _result;

  Future<void> _chooseImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 1600,
      );
      if (picked == null) return;
      setState(() {
        _image = File(picked.path);
        _result = null;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = 'Could not open image: $e');
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsPage()),
    );
    setState(() {});
  }

  Future<void> _analyze() async {
    if (_image == null) {
      setState(() => _error = 'Please take or choose a fabric photo first.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final apiKey = prefs.getString('apiKey') ?? '';
      final workspace = prefs.getString('workspace') ?? defaultWorkspace;
      final workflowId = prefs.getString('workflowId') ?? defaultWorkflowId;

      if (apiKey.trim().isEmpty) {
        throw Exception('Add your Roboflow API key in Settings first.');
      }
      if (workspace.trim().isEmpty || workflowId.trim().isEmpty) {
        throw Exception('Add your Roboflow workspace and workflow ID in Settings.');
      }

      final bytes = await _image!.readAsBytes();
      final encoded = base64Encode(bytes);
      final uri = Uri.parse('$workflowHost/$workspace/workflows/$workflowId');

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'inputs': {
                'image': {
                  'type': 'base64',
                  'value': encoded,
                }
              }
            }),
          )
          .timeout(const Duration(seconds: 90));

      final decoded = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
            'Roboflow returned ${response.statusCode}: ${response.body}');
      }

      setState(() => _result = decoded);
    } on SocketException {
      setState(() => _error =
          'No internet connection. Connect to the internet and try again.');
    } on FormatException {
      setState(() => _error = 'The API response was not valid JSON.');
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tex Lens',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFFEDE4D9),
                borderRadius: BorderRadius.circular(26),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Know your fabric.',
                      style: TextStyle(
                          fontSize: 27,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF3E3029))),
                  SizedBox(height: 8),
                  Text(
                    'Take a photo or upload a fabric image to discover its predicted material category and care instructions.',
                    style: TextStyle(
                        fontSize: 15, height: 1.4, color: Color(0xFF5D5048)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: AspectRatio(
                        aspectRatio: 4 / 3,
                        child: _image == null
                            ? Container(
                                color: const Color(0xFFF1EEE9),
                                child: const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.texture,
                                        size: 58, color: Color(0xFF927E70)),
                                    SizedBox(height: 10),
                                    Text('Your fabric image will appear here',
                                        style: TextStyle(
                                            color: Color(0xFF75685F))),
                                  ],
                                ),
                              )
                            : Image.file(_image!, fit: BoxFit.cover),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _loading
                                ? null
                                : () => _chooseImage(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('Camera'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _loading
                                ? null
                                : () => _chooseImage(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Gallery'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _analyze,
                        icon: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                            _loading ? 'Analysing fabric...' : 'Analyse Fabric'),
                        style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              _MessageBox(message: _error!, isError: true),
            ],
            if (_result != null) ...[
              const SizedBox(height: 18),
              _ResultCard(result: _result),
            ],
            const SizedBox(height: 16),
            const Text(
              'Note: This app predicts visual fabric categories. It cannot confirm fibre composition or fabric blends from appearance alone.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, color: Color(0xFF81766E), height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _key = TextEditingController();
  final _workspace = TextEditingController();
  final _workflow = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _key.text = prefs.getString('apiKey') ?? '';
    _workspace.text = prefs.getString('workspace') ?? defaultWorkspace;
    _workflow.text = prefs.getString('workflowId') ?? defaultWorkflowId;
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('apiKey', _key.text.trim());
    await prefs.setString('workspace', _workspace.text.trim());
    await prefs.setString('workflowId', _workflow.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Settings saved on this device.')),
    );
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _key.dispose();
    _workspace.dispose();
    _workflow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Roboflow Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Connect your trained Roboflow workflow.',
              style: TextStyle(fontSize: 16)),
          const SizedBox(height: 18),
          TextField(
            controller: _workspace,
            decoration: const InputDecoration(
                labelText: 'Workspace name', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _workflow,
            decoration: const InputDecoration(
                labelText: 'Workflow ID', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _key,
            obscureText: true,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Roboflow API key',
              border: OutlineInputBorder(),
              helperText:
                  'Stored locally on this device only. Never hardcoded in source code.',
            ),
          ),
          const SizedBox(height: 22),
          FilledButton(onPressed: _save, child: const Text('Save settings')),
        ],
      ),
    );
  }
}

class _FabricGuide {
  final String summary;
  final List<String> careTips;
  const _FabricGuide({required this.summary, required this.careTips});
}

const Map<String, _FabricGuide> _fabricGuides = {
  'cotton': _FabricGuide(
    summary: 'Soft, breathable natural fibre ideal for everyday wear.',
    careTips: [
      'Machine wash cold or warm on a gentle cycle.',
      'Tumble dry low or line dry to reduce shrinkage.',
      'Iron on medium-high heat while slightly damp.',
    ],
  ),
  'denim': _FabricGuide(
    summary: 'Durable cotton twill weave known for strength and structure.',
    careTips: [
      'Wash inside out in cold water to preserve dye.',
      'Wash infrequently and avoid harsh bleach.',
      'Air dry flat or hang dry instead of high-heat drying.',
    ],
  ),
  'silk': _FabricGuide(
    summary: 'Smooth, lightweight natural protein fibre with a natural sheen.',
    careTips: [
      'Hand wash cold with mild silk detergent or dry clean.',
      'Do not wring; press gently in a clean towel.',
      'Air dry away from direct sunlight; steam or iron on lowest setting.',
    ],
  ),
  'wool': _FabricGuide(
    summary: 'Warm, insulating natural fibre with good elasticity.',
    careTips: [
      'Hand wash in cool water using wool-safe detergent.',
      'Never wring or tumble dry; reshape and dry flat.',
      'Store folded to prevent stretching.',
    ],
  ),
  'polyester': _FabricGuide(
    summary: 'Durable, wrinkle-resistant synthetic fabric that dries quickly.',
    careTips: [
      'Machine wash warm or cold on a normal cycle.',
      'Tumble dry low; avoid high heat which can melt fibres.',
      'Iron on low heat only if necessary.',
    ],
  ),
  'linen': _FabricGuide(
    summary: 'Cool, airy plant fibre with a crisp texture and natural drape.',
    careTips: [
      'Machine wash cold or lukewarm on a gentle cycle.',
      'Line dry or tumble dry low to soften fibres.',
      'Iron while damp on medium-high heat for a crisp finish.',
    ],
  ),
  'nylon': _FabricGuide(
    summary: 'Strong, lightweight synthetic fabric with good abrasion resistance.',
    careTips: [
      'Machine wash cold on a gentle cycle.',
      'Air dry or tumble dry on low heat.',
      'Avoid bleach and high-heat ironing.',
    ],
  ),
  'velvet': _FabricGuide(
    summary: 'Plush woven pile fabric with a soft feel and rich appearance.',
    careTips: [
      'Check label; dry cleaning is safest for silk or rayon velvet.',
      'Steam lightly from the reverse side—never press directly with an iron.',
      'Store hanging to avoid crushing the pile.',
    ],
  ),
  'leather': _FabricGuide(
    summary: 'Tough, flexible animal hide or coated alternative material.',
    careTips: [
      'Wipe clean with a soft, slightly damp cloth.',
      'Condition periodically with a leather-safe balm.',
      'Keep away from direct heat and never machine wash.',
    ],
  ),
  'rayon': _FabricGuide(
    summary: 'Soft, breathable semi-synthetic fibre with a fluid drape.',
    careTips: [
      'Hand wash cold or dry clean to prevent shrinking.',
      'Reshape while damp and lay flat to dry.',
      'Iron inside out on low heat.',
    ],
  ),
  'satin': _FabricGuide(
    summary: 'Glossy-surfaced weave with a smooth, lustrous finish.',
    careTips: [
      'Hand wash cold with gentle detergent.',
      'Do not wring; air dry away from direct sunlight.',
      'Iron on the reverse side at low temperature.',
    ],
  ),
  'fleece': _FabricGuide(
    summary: 'Soft, warm insulating knit fabric commonly made from polyester.',
    careTips: [
      'Machine wash cold with similar fabrics; avoid fabric softener.',
      'Air dry or tumble dry on very low heat.',
      'Do not iron.',
    ],
  ),
  'acrylic': _FabricGuide(
    summary: 'Lightweight, wool-like synthetic fibre that retains warmth.',
    careTips: [
      'Machine wash cold on a delicate cycle.',
      'Dry flat or tumble dry low to prevent stretching.',
      'Avoid high heat ironing.',
    ],
  ),
};

_FabricGuide _lookupFabricGuide(String fabricName) {
  final normalized = fabricName.toLowerCase().trim();
  for (final entry in _fabricGuides.entries) {
    if (normalized.contains(entry.key)) {
      return entry.value;
    }
  }
  return const _FabricGuide(
    summary: 'Predicted visual fabric category.',
    careTips: [
      'Always check the garment care label before washing.',
      'When unsure, wash cold on a gentle cycle with mild detergent.',
      'Air dry away from direct heat and test ironing on a hidden area.',
    ],
  );
}

class _ResultCard extends StatelessWidget {
  final dynamic result;
  const _ResultCard({required this.result});

  String? _findClass(dynamic value) {
    if (value is Map) {
      for (final key in [
        'predicted_class',
        'top',
        'class',
        'label',
        'predicted_label'
      ]) {
        final v = value[key];
        if (v is String && v.isNotEmpty) return v;
      }
      for (final v in value.values) {
        final found = _findClass(v);
        if (found != null) return found;
      }
    } else if (value is List) {
      for (final v in value) {
        final found = _findClass(v);
        if (found != null) return found;
      }
    }
    return null;
  }

  String? _findConfidence(dynamic value) {
    if (value is Map) {
      for (final key in ['confidence', 'confidence_score', 'score']) {
        final v = value[key];
        if (v is num) {
          return '${(v * (v <= 1 ? 100 : 1)).toStringAsFixed(1)}%';
        }
      }
      for (final v in value.values) {
        final found = _findConfidence(v);
        if (found != null) return found;
      }
    } else if (value is List) {
      for (final v in value) {
        final found = _findConfidence(v);
        if (found != null) return found;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final fabric = _findClass(result);
    final confidence = _findConfidence(result);
    final guide = fabric != null ? _lookupFabricGuide(fabric) : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.check_circle, color: Color(0xFF56856A)),
              SizedBox(width: 8),
              Text('Prediction result',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            ]),
            const SizedBox(height: 14),
            if (fabric != null) ...[
              Text(fabric,
                  style: const TextStyle(
                      fontSize: 26, fontWeight: FontWeight.w800)),
              if (confidence != null)
                Text('Confidence: $confidence',
                    style: const TextStyle(color: Color(0xFF6D625B))),
              const SizedBox(height: 14),
              if (guide != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F2EC),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Fabric info & care',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 14)),
                      const SizedBox(height: 6),
                      Text(guide.summary,
                          style: const TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: Color(0xFF4F433C))),
                      const SizedBox(height: 8),
                      ...guide.careTips.map(
                        (tip) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('• ',
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                              Expanded(
                                child: Text(tip,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        height: 1.35,
                                        color: Color(0xFF4F433C))),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ] else
              const Text(
                  'The workflow responded successfully. Review the response below to map its exact output fields.'),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Raw API response',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: const Color(0xFFF3F0EC),
                      borderRadius: BorderRadius.circular(12)),
                  child: SelectableText(
                    const JsonEncoder.withIndent('  ').convert(result),
                    style:
                        const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  final String message;
  final bool isError;
  const _MessageBox({required this.message, required this.isError});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFEDEA) : const Color(0xFFE8F3EA),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: TextStyle(
            color: isError ? const Color(0xFF9B3328) : const Color(0xFF315F3D)),
      ),
    );
  }
}
