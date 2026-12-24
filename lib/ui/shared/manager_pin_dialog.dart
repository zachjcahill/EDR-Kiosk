import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/manager_pin_service.dart';

/// Returns true when manager access has been granted.
Future<bool> showManagerPinDialog(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const ManagerPinDialog(),
      ) ??
      false;
}

class ManagerPinDialog extends StatefulWidget {
  const ManagerPinDialog({super.key});

  @override
  State<ManagerPinDialog> createState() => _ManagerPinDialogState();
}

class _ManagerPinDialogState extends State<ManagerPinDialog> {
  final _service = ManagerPinService();
  final _controller = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _configured = false;
  String? _firstPin;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final configured = await _service.isConfigured();
      if (!mounted) return;

      setState(() {
        _configured = configured;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to access secure storage.';
        _loading = false;
        _busy = true;
      });
    }
  }

  Future<void> _submit() async {
    if (_busy) return;

    final pin = _controller.text;

    if (!RegExp(r'^[0-9]{4}$').hasMatch(pin)) {
      setState(() => _error = 'Enter exactly four digits.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      if (_configured) {
        final valid = await _service.verifyPin(pin);

        if (!mounted) return;

        if (valid) {
          Navigator.pop(context, true);
          return;
        }

        setState(() => _error = 'Incorrect manager PIN.');
      } else if (_firstPin == null) {
        setState(() => _firstPin = pin);
      } else if (_firstPin != pin) {
        setState(() {
          _firstPin = null;
          _error = 'PINs did not match. Start again.';
        });
      } else {
        await _service.setPin(pin);

        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Unable to save or verify PIN.');
    } finally {
      _controller.clear();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = _configured
        ? 'MANAGER ACCESS'
        : _firstPin == null
        ? 'CREATE MANAGER PIN'
        : 'CONFIRM MANAGER PIN';

    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 300,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Enter a four-digit PIN.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _controller,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 4,
                    enabled: !_busy,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      hintText: '••••',
                      counterText: '',
                    ),
                  ),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('CANCEL'),
        ),
        ElevatedButton(
          onPressed: _loading || _busy ? null : _submit,
          child: Text(
            _configured
                ? 'UNLOCK'
                : _firstPin == null
                ? 'NEXT'
                : 'SAVE PIN',
          ),
        ),
      ],
    );
  }
}
