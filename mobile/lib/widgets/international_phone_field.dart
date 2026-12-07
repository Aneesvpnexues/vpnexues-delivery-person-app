import 'package:country_picker/country_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart';

/// Country aware phone entry used by every authentication phone flow.
class InternationalPhoneField extends StatefulWidget {
  const InternationalPhoneField({
    super.key,
    required this.controller,
    this.initialCountryCode = 'IN',
    this.onChanged,
    this.onCountryChanged,
    this.enabled = true,
    this.hintText = 'Phone number',
    this.borderColor = const Color(0xFFE5EAE7),
    this.height = 55,
    this.focusNode,
  });

  final TextEditingController controller;
  final String initialCountryCode;
  final ValueChanged<InternationalPhoneValue>? onChanged;
  final ValueChanged<String>? onCountryChanged;
  final bool enabled;
  final String hintText;
  final Color borderColor;
  final double height;
  final FocusNode? focusNode;

  @override
  State<InternationalPhoneField> createState() =>
      _InternationalPhoneFieldState();

  static InternationalPhoneValue parse(String nationalNumber, String isoCode) {
    return parseWithConfiguration(
      nationalNumber,
      isoCode,
      debugBuild: kDebugMode,
      explicitlyEnabled: const bool.fromEnvironment(
        'ALLOW_FIREBASE_TEST_PHONE_NUMBERS',
      ),
      configuredNumbers: const String.fromEnvironment(
        'FIREBASE_TEST_PHONE_NUMBERS',
      ),
    );
  }

  @visibleForTesting
  static InternationalPhoneValue parseWithConfiguration(
    String nationalNumber,
    String isoCode, {
    required bool debugBuild,
    required bool explicitlyEnabled,
    required String configuredNumbers,
  }) {
    try {
      final country = IsoCode.values.byName(isoCode.toUpperCase());
      if (debugBuild && explicitlyEnabled) {
        final allowed = configuredNumbers
            .split(',')
            .map((value) => value.trim())
            .where((value) => RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value))
            .toSet();
        final candidate = _testNumberCandidate(nationalNumber, country);
        if (candidate != null && allowed.contains(candidate)) {
          return InternationalPhoneValue(e164: candidate, isValid: true);
        }
      }
      final number = PhoneNumber.parse(
        nationalNumber,
        destinationCountry: country,
      );
      final valid = number.isValid(type: PhoneNumberType.mobile);
      return InternationalPhoneValue(
        e164: valid ? number.format(format: PhoneNumberFormat.e164) : null,
        isValid: valid,
      );
    } on Object {
      return const InternationalPhoneValue(e164: null, isValid: false);
    }
  }

  static String? _testNumberCandidate(String input, IsoCode country) {
    final strictE164 = RegExp(r'^\+[1-9]\d{7,14}$');
    if (input.startsWith('+')) return strictE164.hasMatch(input) ? input : null;
    if (!RegExp(r'^\d+$').hasMatch(input)) return null;
    try {
      final parsed = PhoneNumber.parse(input, destinationCountry: country);
      final formatted = parsed.format(format: PhoneNumberFormat.e164);
      if (strictE164.hasMatch(formatted)) return formatted;
    } on Object {
      // A fictional test number may not parse as a valid national number.
    }
    final countryCode = Country.parse(country.name).phoneCode;
    final composed = '+$countryCode$input';
    return strictE164.hasMatch(composed) ? composed : null;
  }
}

class InternationalPhoneValue {
  const InternationalPhoneValue({required this.e164, required this.isValid});

  final String? e164;
  final bool isValid;
}

String mobileNumberValidationMessage(String isoCode) {
  if (isoCode.toUpperCase() == 'IN') {
    return 'Enter a valid Indian mobile number starting with 6, 7, 8 or 9';
  }
  return 'Enter a valid mobile number for the selected country';
}

class _InternationalPhoneFieldState extends State<InternationalPhoneField> {
  late Country _country;

  @override
  void initState() {
    super.initState();
    _country = Country.parse(widget.initialCountryCode);
  }

  void _notify(String _) => widget.onChanged?.call(
    InternationalPhoneField.parse(widget.controller.text, _country.countryCode),
  );

  void _chooseCountry() {
    showCountryPicker(
      context: context,
      showPhoneCode: true,
      favorite: const ['LK', 'IN', 'AE', 'GB', 'US'],
      countryListTheme: CountryListThemeData(
        bottomSheetHeight: 560,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        inputDecoration: InputDecoration(
          hintText: 'Search country or dial code',
          prefixIcon: const Icon(Icons.search),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      onSelect: (country) {
        setState(() => _country = country);
        widget.onCountryChanged?.call(country.countryCode.toUpperCase());
        _notify(widget.controller.text);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Container(
    height: widget.height,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: widget.focusNode?.hasFocus == true
            ? const Color(0xFF247947)
            : widget.borderColor,
        width: widget.focusNode?.hasFocus == true ? 1.5 : 1,
      ),
    ),
    child: Row(
      children: [
        InkWell(
          onTap: widget.enabled ? _chooseCountry : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.only(left: 14, right: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_country.flagEmoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 5),
                Text(
                  '+${_country.phoneCode}',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF17251D),
                    height: 1.2,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(Icons.keyboard_arrow_down, size: 18),
              ],
            ),
          ),
        ),
        Container(width: 1, height: 22, color: const Color(0xFFE5EAE7)),
        Expanded(
          child: TextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            enabled: widget.enabled,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            onChanged: _notify,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF17251D),
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Color(0xFF9AA69E),
              ),
              isDense: true,
              counterText: '',
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
    ),
  );
}
