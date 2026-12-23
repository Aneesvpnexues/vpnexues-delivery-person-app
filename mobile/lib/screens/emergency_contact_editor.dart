import 'package:flutter/material.dart' hide Text;
import '../i18n/tr_text.dart';

import '../core/api_client.dart';
import '../core/emergency_contact_validation.dart';
import '../core/format.dart';
import '../state/app_state.dart';

class EmergencyContactEditor extends StatefulWidget {
  const EmergencyContactEditor({super.key, required this.state, this.contact});

  final AppState state;
  final Map<String, dynamic>? contact;

  @override
  State<EmergencyContactEditor> createState() => _EmergencyContactEditorState();
}

class _EmergencyContactEditorState extends State<EmergencyContactEditor> {
  static const relationships = EmergencyContactValidation.relationships;
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late String _relationship;
  bool _busy = false;
  String? _error;
  String? _nameError;
  String? _phoneError;
  late final int _session;
  bool _sessionChanged = false;

  bool get _editing => widget.contact != null;

  @override
  void initState() {
    super.initState();
    _session = widget.state.sessionRevision;
    widget.state.addListener(_onSessionChanged);
    _name = TextEditingController(text: asString(widget.contact?['name']));
    _phone = TextEditingController(text: asString(widget.contact?['phone']));
    final relationship = asString(widget.contact?['relationship'], 'parent');
    _relationship = relationship;
  }

  void _onSessionChanged() {
    if (!mounted ||
        _sessionChanged ||
        widget.state.sessionRevision == _session) {
      return;
    }
    setState(() {
      _sessionChanged = true;
      _name.clear();
      _phone.clear();
      _relationship = 'other';
      _error = 'Your session changed. Close this dialog and sign in again.';
    });
  }

  @override
  void dispose() {
    widget.state.removeListener(_onSessionChanged);
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy ||
        _sessionChanged ||
        widget.state.sessionRevision != _session) {
      return;
    }
    final phone = EmergencyContactValidation.normalizePhone(_phone.text);
    final nameError = EmergencyContactValidation.name(_name.text);
    if (nameError != null ||
        phone == null ||
        !relationships.contains(_relationship)) {
      setState(() {
        _nameError = nameError;
        _phoneError = phone == null
            ? 'Enter a valid phone number with country code.'
            : null;
        _error = relationships.contains(_relationship)
            ? null
            : 'Choose a relationship.';
      });
      return;
    }
    final session = widget.state.sessionRevision;
    setState(() {
      _busy = true;
      _error = null;
      _nameError = null;
      _phoneError = null;
    });
    try {
      final body = {
          'name': _name.text.trim(),
          'phone': phone,
          'relationship': _relationship,
      };
      final id = asString(widget.contact?['id']);
      if (_editing && id.isEmpty) {
        throw ApiException(0, 'MISSING_CONTACT_ID', 'Contact identity is unavailable.');
      }
      final result = _editing
          ? await widget.state.api.patch('/v1/emergency-contacts/${Uri.encodeComponent(id)}', body: body)
          : await widget.state.api.post('/v1/emergency-contacts', body: body);
      if (result is! Map || asString(result['id']).isEmpty ||
          (_editing && asString(result['id']) != id)) {
        throw ApiException(200, 'CONTACT_NOT_CONFIRMED', 'Contact save could not be confirmed.');
      }
      if (mounted && session == widget.state.sessionRevision) {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (mounted && !_sessionChanged) {
        setState(
          () => _error = e.code == 'CONTACT_NOT_CONFIRMED'
              ? 'Save could not be confirmed. Refresh contacts before retrying.'
              : e.status == 400
              ? 'Check the contact details.'
              : 'Could not save the contact. Please retry.',
        );
      }
    } catch (_) {
      if (mounted && !_sessionChanged) {
        setState(() => _error = 'Could not save the contact. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: Text(
        _editing ? 'Edit emergency contact' : 'Add emergency contact',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              readOnly: _sessionChanged || _busy,
              decoration: InputDecoration(
                labelText: tr(context, 'Name'),
                errorText: _nameError,
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            TextField(
              controller: _phone,
              readOnly: _sessionChanged || _busy,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: tr(context, 'Phone'),
                errorText: _phoneError,
              ),
              onChanged: (_) {
                if (_phoneError != null) setState(() => _phoneError = null);
              },
            ),
            DropdownButton<String>(
              value: _relationship,
              isExpanded: true,
              items: [
                for (final r in {...relationships, _relationship})
                  DropdownMenuItem(value: r, child: Text(r)),
              ],
              onChanged: _busy || _sessionChanged
                  ? null
                  : (v) {
                      if (v != null) setState(() => _relationship = v);
                    },
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Saving…' : 'Save'),
          ),
      ],
    ),
  );
}
