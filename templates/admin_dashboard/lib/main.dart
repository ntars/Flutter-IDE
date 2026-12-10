// admin_dashboard 模板入口。
//
// 与 starter_app 同构：lib/generated/ 下的代码由 Fide 生成，删掉 IDE 或删掉
// 整个 design/ 目录，本项目照样构建——design/ 里的 intent / delta 是生成输入，
// 不是运行时依赖。这里只负责 App 壳与主题，直接消费 lib/generated。
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import 'generated/home.page.dart';

void main() => runApp(const AdminDashboardApp());

class AdminDashboardApp extends StatelessWidget {
  const AdminDashboardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'admin_dashboard',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1C1F28)),
      ),
      home: const Scaffold(body: Home()),
    );
  }
}
