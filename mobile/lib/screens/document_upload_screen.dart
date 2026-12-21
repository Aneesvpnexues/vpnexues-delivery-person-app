import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../state/app_state.dart';
import '../ui/design.dart';

const int maxDocumentUploadBytes = 10 * 1024 * 1024;

enum DocumentUploadStage { notSelected, selected, uploading, uploaded, failed }

/// Keeps the UI limit in sync with Spring multipart and backend upload checks.
String? documentImageError(int byteLength) {
  if (byteLength > maxDocumentUploadBytes) {
    return 'Choose an image of 10 MB or less';
  }
  return null;
}

String? documentContentTypeForName(String? name) {
  final lower = (name ?? '').toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  return null;
}

typedef DocumentImagePicker = Future<XFile?> Function(ImageSource source);

class DocumentUploadScreen extends StatefulWidget {
  const DocumentUploadScreen({
    super.key,
    required this.state,
    required this.type,
    this.existing,
    this.picker,
  });

  final AppState state;
  final String type;
  final Map<String, dynamic>? existing;
  final DocumentImagePicker? picker;

  @override
  State<DocumentUploadScreen> createState() => _DocumentUploadScreenState();
}

class _DocumentUploadScreenState extends State<DocumentUploadScreen> {
  final _number = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  DateTime? _validUntil;
  bool _consent = true;
  DocumentUploadStage _stage = DocumentUploadStage.notSelected;
  String? _error;
  Uint8List? _bytes;
  String? _contentType;

  bool get _busy => _stage == DocumentUploadStage.uploading;
  bool get _needsConsent => widget.type == 'aadhaar' || widget.type == 'pan';
  bool get _canUseCamera => !kIsWeb;

  String? get _existingFileUrl {
    for (final key in const [
      'fileUrl',
      'file_url',
      'url',
      'viewUrl',
      'downloadUrl',
      's3Key',
      'fileS3Key',
      'file_s3_key',
    ]) {
      final raw = asString(widget.existing?[key]);
      if (raw.isNotEmpty) return raw;
    }
    final keys = widget.existing?['s3Keys'];
    if (keys is List && keys.isNotEmpty) {
      final first = asString(keys.first);
      if (first.startsWith('http://') || first.startsWith('https://')) {
        return first;
      }
      if (first.startsWith('partners/')) {
        return '/v1/documents/file?key=${Uri.encodeQueryComponent(first)}';
      }
    }
    return null;
  }

  bool get _hasExistingUpload {
    final status = asString(widget.existing?['status']);
    return _existingFileUrl != null ||
        (widget.existing != null && status.isNotEmpty && status != 'missing' && status != 'pending_upload');
  }

  String? get _resolvedExistingUrl {
    final raw = _existingFileUrl;
    if (raw == null) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    if (uri.hasScheme) return uri.toString();
    final base = widget.state.api.effectiveBaseUrl;
    // raw may be like "/v1/documents/file?key=..." or "v1/..."
    final normalized = raw.startsWith('/') ? raw : '/$raw';
    return '$base$normalized';
  }

  @override
  void initState() {
    super.initState();
    _number.text = asString(widget.existing?['numberMasked']);
    final cachedBytes = widget.existing?['bytes'] ??
        widget.state.getLocalDocument(widget.type)?['bytes'];
    if (cachedBytes is Uint8List && cachedBytes.isNotEmpty) {
      _bytes = cachedBytes;
    }
    _recoverLostImage();
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _recoverLostImage() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final lost = await _imagePicker.retrieveLostData();
      final file = lost.file;
      if (file == null || lost.isEmpty) return;
      await _setSelectedFile(file, source: ImageSource.gallery);
    } catch (_) {
      // Lost-data recovery is best-effort; normal picking remains available.
    }
  }

  Future<XFile?> _pickFrom(ImageSource source) {
    final picker = widget.picker;
    if (picker != null) return picker(source);
    return _imagePicker.pickImage(
      source: source,
      preferredCameraDevice: widget.type == 'selfie'
          ? CameraDevice.front
          : CameraDevice.rear,
      maxWidth: 2200,
      imageQuality: 85,
    );
  }

  Future<void> _setSelectedFile(
    XFile file, {
    required ImageSource source,
  }) async {
    final bytes = await file.readAsBytes();
    final sizeError = documentImageError(bytes.length);
    if (sizeError != null) {
      if (!mounted) return;
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = sizeError;
      });
      return;
    }
    final contentType =
        documentContentTypeForName(file.name) ??
        (file.mimeType?.toLowerCase().contains('png') == true
            ? 'image/png'
            : 'image/jpeg');
    if (contentType != 'image/jpeg' && contentType != 'image/png') {
      if (!mounted) return;
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = 'Choose a JPG or PNG image';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _bytes = bytes;
      _contentType = contentType;
      _stage = DocumentUploadStage.selected;
      _error = null;
    });
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _pickFrom(source);
      if (!mounted || file == null) return; // cancellation preserves state
      await _setSelectedFile(file, source: source);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _bytes == null
            ? DocumentUploadStage.notSelected
            : DocumentUploadStage.selected;
        _error = source == ImageSource.camera
            ? 'Could not open the camera. Check camera permission and try again.'
            : 'Could not open the gallery. Please try again.';
      });
    }
  }

  Future<void> _chooseSource() async {
    if (_busy) return;
    if (!_canUseCamera) {
      await _pick(ImageSource.gallery);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: C.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Add document photo',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: C.ink,
                ),
              ),
              const SizedBox(height: 16),
              _SourceTile(
                icon: LucideIcons.image,
                label: 'Choose from Gallery',
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _pick(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 10),
              _SourceTile(
                icon: LucideIcons.camera,
                label: 'Take Photo',
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _pick(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _validUntil ?? DateTime(now.year + 1, now.month, now.day),
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null && mounted) setState(() => _validUntil = picked);
  }

  Future<void> _delete() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete document?'),
        content: const Text('This will remove the uploaded document. You can upload a new one later.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _stage = DocumentUploadStage.uploading;
      _error = null;
    });
    try {
      final docId = asString(widget.existing?['id']).trim();
      final deleteTarget = docId.isNotEmpty ? docId : widget.type;
      await widget.state.api.delete('/v1/documents/$deleteTarget');
      widget.state.clearLocalDocument(widget.type);
      if (!mounted) return;
      setState(() {
        _bytes = null;
        _contentType = null;
        _stage = DocumentUploadStage.notSelected;
        _error = null;
      });
      showToast(context, 'Document deleted');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = e is ApiException ? e.message : 'Could not delete the document. Please try again.';
      });
    }
  }

  Future<void> _openPreview() async {
    final bytes = _bytes;
    final url = _resolvedExistingUrl;
    if (bytes == null && url == null) {
      if (_hasExistingUpload) {
        showToast(context, 'Document uploaded. Preview is not available right now.');
      }
      return;
    }
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.black,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: Center(
                    child: bytes != null
                        ? Image.memory(
                            bytes,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Could not preview this image.',
                                style: TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : Image.network(
                            url!,
                            fit: BoxFit.contain,
                            headers: {
                              if (widget.state.api.accessToken != null)
                                'Authorization':
                                    'Bearer ${widget.state.api.accessToken}',
                            },
                            errorBuilder: (_, _, _) => const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Could not load the uploaded document.',
                                style: TextStyle(color: Colors.white),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return const Center(
                                child: CircularProgressIndicator(color: Colors.white),
                              );
                            },
                          ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black54,
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Text(
                  docLabel(widget.type),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_busy) return;
    final bytes = _bytes;
    final contentType = _contentType;
    if (bytes == null || contentType == null) {
      setState(() {
        _stage = DocumentUploadStage.notSelected;
        _error = 'Choose a photo of the document first';
      });
      return;
    }
    final sizeError = documentImageError(bytes.length);
    if (sizeError != null) {
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = sizeError;
      });
      return;
    }
    if (_needsConsent && !_consent) {
      setState(() => _error = 'Consent is required for e-KYC');
      return;
    }
    setState(() {
      _stage = DocumentUploadStage.uploading;
      _error = null;
    });
    try {
      final presign = await widget.state.api.post(
        '/v1/documents/${widget.type}/upload-url',
        body: {'contentType': contentType, 'side': 'single'},
      );
      final map = presign is Map ? Map<String, dynamic>.from(presign) : null;
      final uploadUrl = asString(map?['url']);
      final uploadKey = asString(map?['key']);
      if (uploadKey.isEmpty) {
        throw ApiException(500, 'UPLOAD', 'Upload failed. Please try again.');
      }
      if (uploadUrl.isNotEmpty) {
        await widget.state.api.upload(uploadUrl, bytes, contentType);
      }
      await widget.state.api.post(
        '/v1/documents/${widget.type}/submit',
        body: {
          's3Keys': [uploadKey],
          'number': _number.text.trim().isEmpty ? null : _number.text.trim(),
          'validUntil': _validUntil?.toIso8601String().substring(0, 10),
          'consent': _consent,
        },
      );
      widget.state.saveLocalDocument(
        type: widget.type,
        bytes: bytes,
        fileName: '${widget.type}.${contentType == 'image/png' ? 'png' : 'jpg'}',
        number: _number.text.trim(),
        validUntil: _validUntil,
        consent: _consent,
      );
      if (!mounted) return;
      setState(() => _stage = DocumentUploadStage.uploaded);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = e is ApiException
            ? e.message
            : 'Could not submit this document. Please try again.';
      });
    }
  }

  String get _statusLabel => switch (_stage) {
    DocumentUploadStage.notSelected =>
      _hasExistingUpload ? 'Uploaded' : 'Not selected',
    DocumentUploadStage.selected => 'Selected',
    DocumentUploadStage.uploading => 'Uploading',
    DocumentUploadStage.uploaded => 'Uploaded',
    DocumentUploadStage.failed => 'Failed',
  };

  Color get _statusColor => switch (_stage) {
    DocumentUploadStage.notSelected =>
      _hasExistingUpload ? C.green : C.muted,
    DocumentUploadStage.selected => const Color(0xFF2450A8),
    DocumentUploadStage.uploading => C.green,
    DocumentUploadStage.uploaded => C.green,
    DocumentUploadStage.failed => C.danger,
  };

  Widget _uploadedPlaceholder() => Container(
    color: const Color(0xFFF4F6EE),
    alignment: Alignment.center,
    child: const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(LucideIcons.fileImage, size: 30, color: C.muted),
        SizedBox(height: 8),
        Text(
          'Document uploaded',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: C.ink,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Tap to preview',
          style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: C.muted),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final hasLocalFile = _bytes != null;
    final existingUrl = _resolvedExistingUrl;
    final hasUploadedImage = !hasLocalFile && (existingUrl != null || _hasExistingUpload);
    final hasAnyImage = hasLocalFile || hasUploadedImage;
    return DesignCanvas(
      child: Stack(
        children: [
          const Backdrop(),
          BackBar(title: docLabel(widget.type)),
          DTxt(
            existing == null
                ? 'Upload a clear photo of the original.'
                : 'Status: ${statusLabel(asString(existing['status']))}.',
            x: 20,
            y: 104,
            w: 372,
            s: 13,
            wt: FontWeight.w500,
            lh: 19,
            c: C.muted,
          ),
          DBox(
            x: 20,
            y: 148,
            w: 372,
            h: 172,
            r: 22,
            bg: hasAnyImage ? const Color(0xFFF7FAF2) : const Color(0xFFF4F6EE),
            border: Border.all(
              color: hasAnyImage
                  ? const Color(0xFFDDEBC3)
                  : const Color(0xFFCFD8CB),
              width: 1.5,
            ),
            onTap: _busy
                ? null
                : hasAnyImage
                    ? _openPreview
                    : _chooseSource,
            child: hasAnyImage
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasLocalFile)
                          Image.memory(
                            _bytes!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => _uploadedPlaceholder(),
                          )
                        else if (existingUrl != null)
                          Image.network(
                            existingUrl,
                            fit: BoxFit.cover,
                            headers: {
                              if (widget.state.api.accessToken != null)
                                'Authorization':
                                    'Bearer ${widget.state.api.accessToken}',
                            },
                            errorBuilder: (_, _, _) => _uploadedPlaceholder(),
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return const Center(
                                child: CircularProgressIndicator(color: C.green),
                              );
                            },
                          )
                        else
                          // Uploaded, but the server did not provide a file URL.
                          _uploadedPlaceholder(),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(12, 28, 12, 10),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0xAA000000)],
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(LucideIcons.eye, size: 14, color: Colors.white),
                                const SizedBox(width: 6),
                                const Expanded(
                                  child: Text(
                                    'Tap to preview',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    _statusLabel,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          left: 10,
                          child: GestureDetector(
                            onTap: _busy ? null : _delete,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: C.line),
                                boxShadow: sh(0, 4, .08),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.trash2, size: 13, color: C.danger),
                                  SizedBox(width: 6),
                                  Text(
                                    'Delete',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: C.danger,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: GestureDetector(
                            onTap: _busy ? null : _chooseSource,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: C.line),
                                boxShadow: sh(0, 4, .08),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.refreshCw, size: 13, color: C.green),
                                  SizedBox(width: 6),
                                  Text(
                                    'Replace Photo',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: C.green,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(LucideIcons.upload, size: 30, color: C.muted),
                      const SizedBox(height: 8),
                      const Text(
                        'Choose photo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: C.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'JPG or PNG • up to 10 MB',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: C.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _statusColor.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _statusLabel,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          Field(
            y: 348,
            label: 'Document number (optional)',
            controller: _number,
            placeholder: 'Only the last 4 digits will be shown',
          ),
          const DTxt(
            'Expiry date (optional)',
            x: 20,
            y: 443,
            s: 13,
            wt: FontWeight.w600,
            lh: 18.2,
          ),
          DBox(
            x: 20,
            y: 468,
            w: 372,
            h: 55,
            r: 16,
            bg: Colors.white,
            border: Border.all(color: C.line),
            onTap: _busy ? null : _pickDate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _validUntil == null
                          ? 'Select date'
                          : dateOnly(_validUntil),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _validUntil == null ? C.muted : C.ink,
                      ),
                    ),
                  ),
                  const Icon(LucideIcons.calendar, size: 16, color: C.muted),
                ],
              ),
            ),
          ),
          if (_needsConsent)
            DBox(
              x: 20,
              y: 542,
              w: 372,
              h: 76,
              r: 20,
              bg: Colors.white,
              border: Border.all(color: C.line),
              onTap: _busy ? null : () => setState(() => _consent = !_consent),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: _consent ? C.green : Colors.white,
                        borderRadius: BorderRadius.circular(5),
                        border: _consent
                            ? null
                            : Border.all(color: C.line, width: 1.5),
                      ),
                      child: _consent
                          ? const Icon(
                              LucideIcons.check,
                              size: 15,
                              color: Colors.white,
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'I consent to e-KYC verification of this document',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: C.muted,
                          height: 18 / 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_error != null)
            DTxt(
              _error!,
              x: 20,
              y: 636,
              w: 372,
              s: 12.5,
              wt: FontWeight.w600,
              lh: 18,
              c: C.danger,
            ),
          Btn(
            y: 782,
            label: _busy ? 'UPLOADING?' : 'SUBMIT FOR REVIEW',
            onTap: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF7FBF3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: C.green),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: C.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
