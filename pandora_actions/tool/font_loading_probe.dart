// Release-only acceptance entrypoint. Never imported by either product entrypoint.
import 'dart:js_interop';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';

@JS('window.setFontProbeText')
external set _setProbeText(JSFunction value);

@JS('window.fontProbeReady')
external set _probeReady(JSBoolean value);

void main() => runApp(const FontLoadingProbe());

class FontLoadingProbe extends StatefulWidget {
  const FontLoadingProbe({super.key});

  @override
  State<FontLoadingProbe> createState() => _FontLoadingProbeState();
}

class _FontLoadingProbeState extends State<FontLoadingProbe> {
  String _text = 'Pandora 中文';

  @override
  void initState() {
    super.initState();
    _setProbeText = ((JSString value) {
      setState(() => _text = value.toDart);
    }).toJS;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _probeReady = true.toJS;
    });
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              height: 36,
              child: Text(
                'Pandora Web font acceptance',
                style: TextStyle(fontSize: 24),
              ),
            ),
            const SizedBox(height: 32),
            for (final weight in [
              FontWeight.w100,
              FontWeight.w400,
              FontWeight.w700,
              FontWeight.w900,
            ])
              Row(
                children: [
                  SizedBox(
                    width: 90,
                    height: 72,
                    child: Text(
                      '${weight.value}:',
                      style: TextStyle(
                        fontSize: 32,
                        height: 1.5,
                        fontWeight: weight,
                      ),
                    ),
                  ),
                  for (final rune in _text.runes)
                    SizedBox(
                      width: 44,
                      height: 72,
                      child: Text(
                        String.fromCharCode(rune),
                        style: TextStyle(
                          fontSize: 32,
                          height: 1.5,
                          fontWeight: weight,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}
