
import 'package:flutter/material.dart';

import '../core/firebase_phone_auth.dart';

class FirebasePhoneAuthScreen extends StatefulWidget {
  const FirebasePhoneAuthScreen({
    super.key,
    required this.service,
  });

  final PhoneOtpService service;

  @override
  State<FirebasePhoneAuthScreen> createState() =>
      _FirebasePhoneAuthScreenState();
}

class _FirebasePhoneAuthScreenState
    extends State<FirebasePhoneAuthScreen> {
  final _phoneController = TextEditingController();
  final _otpControllers =
      List.generate(6, (_) => TextEditingController());

  String? _verificationId;
  int? _resendToken;
  FirebasePhoneOtpResult? _result;

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();

    for (final controller in _otpControllers) {
      controller.dispose();
    }

    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });

    try {
      await widget.service.sendCode(
        phoneNumber: _phoneController.text.trim(),
        resendToken: _resendToken,
        onCodeSent: (verificationId, token) {
          if (!mounted) return;

          setState(() {
            _verificationId = verificationId;
            _resendToken = token;
          });
        },
        onError: (message) {
          if (!mounted) return;

          setState(() {
            _error = message;
          });
        },
        onAutoSignedIn: (result) {
          if (!mounted) return;

          setState(() {
            _result = result;
            _verificationId = null;
          });
        },
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = firebasePhoneOtpMessage(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _verifyCode() async {
    final verificationId = _verificationId;

    if (verificationId == null) {
      setState(() {
        _error = 'Please request a verification code first.';
      });
      return;
    }

    final code = _otpControllers.map((c) => c.text).join();

    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _error = 'Enter the 6-digit verification code.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await widget.service.verifyCode(
        verificationId,
        code,
      );

      if (!mounted) return;

      setState(() {
        _result = result;
        _verificationId = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = firebasePhoneOtpMessage(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _signOut() async {
    await widget.service.signOut();

    if (!mounted) return;

    setState(() {
      _result = null;
      _verificationId = null;
      _resendToken = null;
      _error = null;

      for (final controller in _otpControllers) {
        controller.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _result?.isComplete == true;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify with Firebase'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: signedIn
              ? _buildSuccess()
              : _buildVerificationForm(),
        ),
      ),
    );
  }

  Widget _buildVerificationForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Phone number',
            hintText: '+94771234567',
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _loading ? null : _sendCode,
          child: const Text('SEND FIREBASE CODE'),
        ),
        if (_verificationId != null) ...[
          const SizedBox(height: 24),
          const Text('Enter the 6-digit code'),
          const SizedBox(height: 12),
          Row(
            children: List.generate(
              6,
              (index) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: TextField(
                    controller: _otpControllers[index],
                    keyboardType: TextInputType.number,
                    maxLength: 1,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      counterText: '',
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loading ? null : _verifyCode,
            child: const Text('VERIFY & SIGN IN'),
          ),
        ],
        if (_loading) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ],
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(
            _error!,
            style: const TextStyle(color: Colors.red),
          ),
        ],
      ],
    );
  }

  Widget _buildSuccess() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Firebase sign-in complete',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        const Text('ID token obtained'),
        const SizedBox(height: 20),
        ElevatedButton(
          onPressed: _signOut,
          child: const Text('SIGN OUT OF FIREBASE'),
        ),
      ],
    );
  }
}
