import 'package:flutter/material.dart';

class NoticePage extends StatelessWidget {
  const NoticePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FE),
      // 상단 앱바: 뒤로가기 버튼과 '알림' 타이틀
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FE),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.grey, size: 20),
          onPressed: () => Navigator.pop(context), // 이전 화면으로 돌아가기
        ),
        titleSpacing: 0,
        title: const Text(
          '알림',
          style: TextStyle(
            color: Color(0xFF2D3E50),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: const Center(child: Text('새 알림이 없어요.')),
    );
  }
}
