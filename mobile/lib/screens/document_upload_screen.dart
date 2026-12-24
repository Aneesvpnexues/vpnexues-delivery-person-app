import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api_client.dart';
import '../core/format.dart';
import '../i18n/tr_text.dart';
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
  final _imagePicker = ImagePicker();
  DateTime? _validUntil;
  bool _consent = true;
  DocumentUploadStage _stage = DocumentUploadStage.notSelected;
  String? _error;
  Uint8List? _bytes;
  String? _fileName;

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
    return null;
  }

  bool get _hasExistingUpload {
    final status = asString(widget.existing?['status']);
    return _existingFileUrl != null ||
        (widget.existing != null &&
            status.isNotEmpty &&
            status != 'missing' &&
            status != 'pending_upload');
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
    final saved = widget.state.getLocalDocument(widget.type) ?? widget.existing;
    final savedBytes = saved?['bytes'];
    if (savedBytes is Uint8List && savedBytes.isNotEmpty) {
      _bytes = savedBytes;
      _stage = DocumentUploadStage.selected;
    }
    _fileName = asString(saved?['fileName']).isEmpty
        ? null
        : asString(saved?['fileName']);
    final savedNumber = asString(saved?['numberMasked']);
    // Never submit a server-masked value back as the document number.
    if (savedNumber.isNotEmpty &&
        !savedNumber.contains('X') &&
        !savedNumber.contains('*')) {
      _number.text = savedNumber;
    }
    final date = saved?['validUntil'];
    if (date != null) _validUntil = DateTime.tryParse(asString(date));
    if (saved?['consent'] is bool) _consent = saved!['consent'] as bool;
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
      await _setSelectedFile(file);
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

  Future<void> _setSelectedFile(XFile file) async {
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.isEmpty) {
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = 'The selected image is empty. Please try again.';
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
    var contentType = documentContentTypeForName(file.name);
    if (contentType == null) {
      if (file.name.contains('.')) {
        setState(() {
          _stage = DocumentUploadStage.failed;
          _error = 'Choose a JPG or PNG image';
        });
        return;
      }
      contentType = file.mimeType?.toLowerCase().contains('png') == true
          ? 'image/png'
          : 'image/jpeg';
    }
    if (contentType != 'image/jpeg' && contentType != 'image/png') {
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = 'Choose a JPG or PNG image';
      });
      return;
    }
    setState(() {
      _bytes = bytes;
      _fileName = file.name.isEmpty ? 'document-image' : file.name;
      _stage = DocumentUploadStage.selected;
      _error = null;
    });
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _pickFrom(source);
      if (!mounted || file == null) return; // cancellation preserves state
      await _setSelectedFile(file);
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
    final first = DateTime(now.year - 5);
    final last = DateTime(now.year + 30);
    final initial = _validUntil ?? DateTime(now.year + 1, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial.isAfter(last) ? last : initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null && mounted) setState(() => _validUntil = picked);
  }

  void _removePhoto() {
    setState(() {
      _bytes = null;
      _fileName = null;
      _stage = DocumentUploadStage.notSelected;
      _error = null;
    });
  }

  Future<void> _openPreview() async {
    final bytes = _bytes ?? widget.state.documentPreviews[widget.type];
    if (bytes != null && bytes.isNotEmpty) {
      await _showPreview(
        Image.memory(
          bytes,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Could not preview the selected document.'),
          ),
        ),
      );
      return;
    }
    final url = _resolvedExistingUrl;
    if (url != null) {
      final token = widget.state.api.accessToken;
      await _showPreview(
        Image.network(
          url,
          fit: BoxFit.contain,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
          errorBuilder: (_, _, _) => const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Could not load the uploaded document.'),
          ),
        ),
      );
      return;
    }
    if (widget.existing != null) {
      showToast(context, 'The server does not provide a document preview.');
    }
  }

  Future<void> _showPreview(Widget image) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: InteractiveViewer(child: image)),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close preview'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeLocalDocument() async {
    if (_busy ||
        !widget.state.api.isLocalSession ||
        widget.state.getLocalDocument(widget.type) == null) {
      return;
    }
    final session = widget.state.sessionRevision;
    setState(() => _stage = DocumentUploadStage.uploading);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove local selection?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() {
      if (_stage == DocumentUploadStage.uploading) {
        _stage = DocumentUploadStage.notSelected;
      }
    });
    if (confirmed != true ||
        session != widget.state.sessionRevision ||
        !widget.state.api.isLocalSession) {
      return;
    }
    widget.state.clearLocalDocument(widget.type);
    Navigator.of(context).pop(true);
  }

  Future<void> _explainRemoval() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Document removal unavailable'),
        content: const Text(
          'Submitted documents cannot be removed in the app. Contact support for help.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_busy) return;
    final bytes = _bytes;
    if (bytes == null || bytes.isEmpty) {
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
    if (widget.type == 'driving_licence' && ['verified', 'expired'].contains(widget.existing?['status'])) {
      final today = DateTime.now();
      if (_validUntil == null || !_validUntil!.isAfter(DateTime(today.year, today.month, today.day))) {
        setState(() => _error = 'Enter a future licence expiry date.');
        return;
      }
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
      if (widget.state.api.isLocalSession) {
        widget.state.saveLocalDocument(
          type: widget.type,
          bytes: bytes,
          fileName: _fileName ?? 'document.jpg',
          number: _number.text.trim(),
          validUntil: _validUntil,
          consent: _consent,
        );
      } else {
        await widget.state.uploadDocument(
          type: widget.type,
          bytes: bytes,
          fileName: _fileName ?? 'document.jpg',
          number: _number.text.trim(),
          validUntil: _validUntil,
          consent: _consent,
        );
      }
      if (!mounted) return;
      setState(() => _stage = DocumentUploadStage.uploaded);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = DocumentUploadStage.failed;
        _error = 'Could not upload the document. Please try again.';
      });
    } finally {
      if (mounted && _stage == DocumentUploadStage.uploading) {
        setState(() => _stage = DocumentUploadStage.failed);
      }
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

  Widget _statusPill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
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
  );

  @override
  Widget build(BuildContext context) {
    final local = widget.state.api.isLocalSession
        ? widget.state.getLocalDocument(widget.type)
        : null;
    final existing = local ?? widget.existing;
    final hasImage = _bytes != null && _bytes!.isNotEmpty;
    final preview = _bytes ?? widget.state.documentPreviews[widget.type];
    final hasPreview = preview != null && preview.isNotEmpty;
    final isLocalSave =
        widget.state.api.isLocalSession ||
        widget.state.getLocalDocument(widget.type) != null;

    return KeyboardAwareScrollView(
      child: DesignCanvas(
        child: Stack(
          children: [
            const Backdrop(),
            BackBar(title: docLabel(widget.type)),
            DTxt(
              ['verified', 'expired'].contains(existing?['status'])
                  ? 'Upload the renewed licence and enter its expiry date.'
                  : existing == null
                  ? 'Upload a clear photo of the original.'
                  : 'Document selected. You can replace it with a new photo.',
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
              bg: hasPreview
                  ? const Color(0xFFEEF5DB)
                  : const Color(0xFFF4F6EE),
              border: Border.all(
                color: hasPreview
                    ? const Color(0xFFDDEBC3)
                    : const Color(0xFFCFD8CB),
                width: 1.5,
              ),
              onTap: _busy
                  ? null
                  : () {
                      if (hasPreview || existing != null) {
                        _openPreview();
                      } else {
                        _chooseSource();
                      }
                    },
              child: hasPreview
                  ? Stack(
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.memory(
                                      preview,
                                      width: double.infinity,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => const Center(
                                        child: Padding(
                                          padding: EdgeInsets.all(16),
                                          child: Text('Could not preview the selected document.'),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  _fileName ??
                                      (existing == null
                                          ? 'Selected document'
                                          : 'Submitted · ${asString(existing['status'], 'pending')}'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: C.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(top: 12, left: 12, child: _statusPill()),
                      ],
                    )
                  : existing != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Submitted · ${asString(existing['status'], 'pending')}',
                          ),
                          const SizedBox(height: 8),
                          _statusPill(),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.camera, size: 30, color: C.muted),
                        const SizedBox(height: 8),
                        const Text(
                          'Choose photo',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: C.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'JPG or PNG · up to 10 MB',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: C.muted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _statusPill(),
                      ],
                    ),
            ),
            Positioned(
              left: 20,
              top: 326,
              width: 372,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _chooseSource,
                      icon: const Icon(LucideIcons.image, size: 17),
                      label: Text(
                        hasImage || existing != null
                            ? 'Replace photo'
                            : 'Take photo / Gallery',
                      ),
                    ),
                  ),
                  if (local != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Remove local selection',
                      onPressed: _busy ? null : _removeLocalDocument,
                      icon: const Icon(LucideIcons.trash2, color: C.danger),
                    ),
                  ] else if (hasImage) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Remove selected photo',
                      onPressed: _busy ? null : _removePhoto,
                      icon: const Icon(LucideIcons.trash2, color: C.danger),
                    ),
                  ] else if (existing != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'About document removal',
                      onPressed: _busy ? null : _explainRemoval,
                      icon: const Icon(LucideIcons.info, color: C.muted),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              left: 20,
              top: 392,
              width: 372,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Document number (optional)',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: C.ink,
                    ),
                  ),
                  const SizedBox(height: 9),
                  TextField(
                    controller: _number,
                    textAlignVertical: TextAlignVertical.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      color: C.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: tr(
                        context,
                        'Only the last 4 digits will be shown',
                      ),
                      hintStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: C.muted,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 17,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: C.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: C.green),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            DTxt(
              widget.type == 'driving_licence' && ['verified', 'expired'].contains(existing?['status']) ? 'Renewed expiry date' : 'Expiry date (optional)',
              x: 20,
              y: 477,
              s: 13,
              wt: FontWeight.w600,
              lh: 18.2,
            ),
            DBox(
              x: 20,
              y: 502,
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
                y: 572,
                w: 372,
                h: 58,
                r: 18,
                bg: Colors.white,
                border: Border.all(color: C.line),
                onTap: () => setState(() => _consent = !_consent),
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
              Positioned(
                left: 20,
                top: _needsConsent ? 642 : 585,
                width: 372,
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 18 / 12.5,
                      color: C.danger,
                    ),
                  ),
                ),
              ),
            Btn(
              y: 782,
              label: _busy
                  ? (isLocalSave ? 'SAVING…' : 'UPLOADING…')
                  : isLocalSave
                  ? 'SAVE DOCUMENT'
                  : ['verified', 'expired'].contains(existing?['status'])
                  ? 'SUBMIT RENEWAL'
                  : 'SUBMIT FOR REVIEW',
              onTap: _busy || !hasImage ? null : _save,
            ),
          ],
        ),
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
