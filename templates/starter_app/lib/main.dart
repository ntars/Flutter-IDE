// fide_starter 模板入口。
//
// 这个模板就是「删掉 IDE 之后还能 flutter run」的样板：lib/generated/ 下的
// 代码由 Fide 生成，删掉 IDE 或删掉整个 design/ 目录，本项目照样构建——
// design/ 里的 intent / delta 是生成输入，不是运行时依赖。
//
// 页面由 `design/intents` + `design/deltas` 生成；这里只负责 App 壳与主题。
// 在此手写页面 UI 会与生成物分叉，所以模板直接消费 lib/generated。
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import 'generated/home.page.dart';

void main() => runApp(const StarterApp());

class StarterApp extends StatelessWidget {
  const StarterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'fide_starter',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1C1F28)),
      ),
      home: const Scaffold(body: Home()),
    );
  }
}
