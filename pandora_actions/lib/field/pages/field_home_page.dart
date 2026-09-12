import 'package:flutter/material.dart';

/// 员工端首页 —— 占位页。
///
/// 需求文档尚在分析中，此处刻意不引入任何业务假设。
/// 待需求返回后，本页将替换为员工端的真实入口。
class FieldHomePage extends StatelessWidget {
  const FieldHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primaryContainer,
        title: const Text('Pandora Actions'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.smartphone, size: 64, color: scheme.primary),
              const SizedBox(height: 16),
              Text('员工端', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text(
                '脚手架占位页。业务功能待需求分析返回后填充。',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
