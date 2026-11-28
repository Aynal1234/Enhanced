import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

void main() {
  runApp(const PhotoEnhancerApp());
}

class PhotoEnhancerApp extends StatelessWidget {
  const PhotoEnhancerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Photo Enhancer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const EnhanceHomeScreen(),
    );
  }
}

class EnhanceHomeScreen extends StatefulWidget {
  const EnhanceHomeScreen({super.key});

  @override
  State<EnhanceHomeScreen> createState() => _EnhanceHomeScreenState();
}

class _EnhanceHomeScreenState extends State<EnhanceHomeScreen> {
  static const String _apiUrl =
      'https://blah-jelly-granite.ngrok-free.dev/enhance';

  final ImagePicker _picker = ImagePicker();

  Uint8List? _originalImageBytes;
  Uint8List? _enhancedImageBytes;
  bool _isEnhancing = false;
  String? _statusMessage;
  String? _errorMessage;

  Future<void> _selectAndEnhance(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 90,
      );

      if (pickedFile == null) return;

      final Uint8List imageBytes = await pickedFile.readAsBytes();

      setState(() {
        _originalImageBytes = imageBytes;
        _enhancedImageBytes = null;
        _errorMessage = null;
        _isEnhancing = true;
        _statusMessage = 'Uploading image to Colab GPU...';
      });

      final Uri uri = Uri.parse(_apiUrl);
      final http.MultipartRequest request = http.MultipartRequest('POST', uri);

      request.headers.addAll({
        'ngrok-skip-browser-warning': 'true',
        'Accept': 'image/*',
      });

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          imageBytes,
          filename: pickedFile.name.isNotEmpty ? pickedFile.name : 'input.jpg',
        ),
      );

      setState(() {
        _statusMessage = 'Enhancing with Real-ESRGAN & GFPGAN...';
      });

      final http.StreamedResponse streamedResponse = await request
          .send()
          .timeout(const Duration(seconds: 120));

      final http.Response response =
          await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
        setState(() {
          _enhancedImageBytes = response.bodyBytes;
          _statusMessage = 'Enhancement complete!';
        });
      } else {
        setState(() {
          _errorMessage =
              'Server returned ${response.statusCode}: ${response.body.isNotEmpty ? response.body : 'Empty response'}';
          _statusMessage = null;
        });
      }
    } on TimeoutException {
      setState(() {
        _errorMessage =
            'Request timed out. Make sure the Colab server cell is actively running.';
        _statusMessage = null;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to connect to server: $e';
        _statusMessage = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isEnhancing = false;
        });
      }
    }
  }

  void _clearImages() {
    setState(() {
      _originalImageBytes = null;
      _enhancedImageBytes = null;
      _errorMessage = null;
      _statusMessage = null;
    });
  }

  Widget _buildImageCard({
    required String title,
    required Uint8List? bytes,
    required String emptyText,
  }) {
    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: Colors.indigo.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
          SizedBox(
            height: 240,
            child: bytes != null
                ? Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                  )
                : Center(
                    child: Text(
                      emptyText,
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Photo Enhancer'),
        centerTitle: true,
        actions: [
          if (_originalImageBytes != null || _enhancedImageBytes != null)
            IconButton(
              onPressed: _isEnhancing ? null : _clearImages,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Clear',
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _isEnhancing
                        ? null
                        : () => _selectAndEnhance(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Gallery'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isEnhancing
                        ? null
                        : () => _selectAndEnhance(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Camera'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_isEnhancing) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                _statusMessage ?? 'Processing...',
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
            ] else if (_statusMessage != null && _errorMessage == null) ...[
              Text(
                _statusMessage!,
                style: TextStyle(
                  color: Colors.green.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_errorMessage != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: Colors.red.shade800),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Expanded(
              child: ListView(
                children: [
                  _buildImageCard(
                    title: 'Before (Original)',
                    bytes: _originalImageBytes,
                    emptyText: 'Pick a photo from Gallery or Camera to start',
                  ),
                  const SizedBox(height: 12),
                  _buildImageCard(
                    title: 'After (Enhanced)',
                    bytes: _enhancedImageBytes,
                    emptyText: 'Enhanced photo will appear here',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
