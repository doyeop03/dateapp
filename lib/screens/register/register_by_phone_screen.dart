import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import '../../services/match_controller.dart';
import '../../services/match_service.dart';
import '../friend/match_feedback.dart';

class RegisterByPhoneScreen extends StatefulWidget {
  const RegisterByPhoneScreen({super.key});

  @override
  State<RegisterByPhoneScreen> createState() => _RegisterByPhoneScreenState();
}

class _RegisterByPhoneScreenState extends State<RegisterByPhoneScreen> {
  static const _channel = MethodChannel('sig/contacts');
  final _selectedIndices = <int>{};
  List<Map<String, String>> _contacts = [];
  late final AppLifecycleListener _listener;
  bool _loading = false;
  bool _submitting = false;
  bool _limited = false;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading || _submitting) return;
    if (kIsWeb ||
        !{
          TargetPlatform.iOS,
          TargetPlatform.android,
        }.contains(defaultTargetPlatform)) {
      _error = 'unsupported';
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _limited = false;
      _contacts = [];
      _selectedIndices.clear();
      _query = '';
    });
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>('load');
      if (!mounted) return;
      _limited = data!['limited'] == true;
      _contacts = (data['contacts'] as List)
          .map((row) => Map<String, String>.from(row as Map))
          .toList();
    } on PlatformException catch (e) {
      _error = e.code;
    } on MissingPluginException {
      _error = 'unsupported';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _settingsButton() => TextButton(
    onPressed: () => _channel.invokeMethod<bool>('settings'),
    child: const Text('연락처 권한 설정'),
  );

  Widget _status() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final message = switch (_error) {
      'denied' => '연락처를 불러오려면 설정에서 접근을 허용해 주세요.',
      'restricted' => '이 기기에서는 연락처 접근이 제한되어 있어요.',
      'unsupported' => 'Android 또는 iPhone에서 연락처를 불러올 수 있어요.',
      null => _limited ? '허용한 연락처에 전화번호가 없어요.' : '전화번호가 있는 연락처가 없어요.',
      _ => '연락처를 불러오지 못했어요.',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('돌아가서 직접 입력'),
            ),
            if (_error == 'denied' || _limited)
              _settingsButton()
            else if (_error != 'unsupported' && _error != 'restricted')
              TextButton(onPressed: _load, child: const Text('다시 불러오기')),
          ],
        ),
      ),
    );
  }

  Future<void> _submitSelectedContacts() async {
    if (_submitting) return;
    final selected = [for (final i in _selectedIndices) _contacts[i]];
    if (selected.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('선택한 가상 번호 ${selected.length}개를 등록할까요?'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final row in selected)
              Text("${row['name']} · ${row['phone']}"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('등록 확인'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _submitting) return;
    setState(() => _submitting = true);
    try {
      final outcomes = await MatchController.instance.register([
        for (final row in selected)
          RegistrationInput(
            row['phone']!,
            label: row['name']!.trim().isEmpty
                ? '이름 없음'
                : row['name']!.characters.take(50).toString(),
          ),
      ]);
      if (!mounted) return;
      final count = outcomes
          .where((item) => item == RegistrationOutcome.registered)
          .length;
      final excluded = outcomes
          .where((item) => item != RegistrationOutcome.registered)
          .toSet();
      final details = excluded.map(registrationMessage).join(' ');
      final feedback = count == 0 ? details : '번호 $count개를 등록했어요. $details';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(feedback.trim())));
      if (count > 0 && excluded.isEmpty) {
        Navigator.pop(context, true);
      } else if (excluded.isNotEmpty) {
        final skipped = [
          for (final (index, result) in outcomes.indexed)
            if (result != RegistrationOutcome.registered)
              "${selected[index]['name']} · ${registrationMessage(result)}",
        ];
        if (count > 0) {
          setState(() {
            for (final (i, result) in outcomes.indexed) {
              if (result == RegistrationOutcome.registered) {
                _selectedIndices.remove(_contacts.indexOf(selected[i]));
              }
            }
          });
        }
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('등록 $count개 · 제외 ${skipped.length}개'),
            scrollable: true,
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final detail in skipped) Text(detail)],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('확인'),
              ),
            ],
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(matchErrorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String digits(String text) => text.replaceAll(RegExp(r'\D'), '');
    final number = digits(_query);
    final visible = [
      for (final entry in _contacts.asMap().entries)
        if (entry.value['name']!.toLowerCase().contains(_query) ||
            (number.isNotEmpty &&
                digits(entry.value['phone']!).contains(number)))
          entry.key,
    ];
    final allSelected =
        visible.isNotEmpty && _selectedIndices.containsAll(visible);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC), // 연한 회색 배경
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: Color(0xFF333333),
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '전화번호부에서 불러오기',
          style: TextStyle(
            color: Color(0xFF1F2937),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: false,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: _contacts.isEmpty
          ? _status()
          : Column(
              children: [
                // 1. 상단 정보 및 검색바 영역
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_limited ? '허용한 연락처' : '연락처'} ${_contacts.length}개',
                        style: const TextStyle(
                          color: Color(0xFFD45D65),
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 15),
                      if (_limited) _settingsButton(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F1F1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextField(
                          key: ValueKey(_contacts),
                          onChanged: (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
                          decoration: const InputDecoration(
                            icon: Icon(
                              Icons.search,
                              color: Color(0xFF9CA3AF),
                              size: 20,
                            ),
                            hintText: '이름 또는 전화번호 검색',
                            hintStyle: TextStyle(
                              color: Color(0xFF9CA3AF),
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 15),
                      // 전체 선택 체크박스
                      GestureDetector(
                        onTap: () => setState(() {
                          if (allSelected) {
                            _selectedIndices.removeAll(visible);
                          } else {
                            _selectedIndices.addAll(visible);
                          }
                        }),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              _query.isEmpty ? '전체 선택' : '검색 결과 전체 선택',
                              style: TextStyle(
                                color: Color(0xFF9CA3AF),
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              allSelected
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              color: allSelected
                                  ? const Color(0xFFD45D65)
                                  : const Color(0xFFD1D5DB),
                              size: 24,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. 연락처 리스트 영역
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(8),
                            blurRadius: 10,
                            offset: const Offset(0, -5),
                          ),
                        ],
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          itemCount: visible.length,
                          separatorBuilder: (context, index) => const Divider(
                            height: 1,
                            color: Color(0xFFF3F4F6),
                          ),
                          itemBuilder: (context, position) {
                            final index = visible[position];
                            final isSelected = _selectedIndices.contains(index);
                            return ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: Color(0xFFE5E7EB),
                                child: Icon(Icons.person, color: Colors.white),
                              ),
                              title: Text(
                                _contacts[index]['name']!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              subtitle: Text(
                                _contacts[index]['phone']!,
                                style: const TextStyle(
                                  color: Color(0xFF9CA3AF),
                                  fontSize: 13,
                                ),
                              ),
                              trailing: Icon(
                                isSelected
                                    ? Icons.check_circle
                                    : Icons.radio_button_unchecked,
                                color: isSelected
                                    ? const Color(0xFFD45D65)
                                    : const Color(0xFFE5E7EB),
                                size: 26,
                              ),
                              onTap: () {
                                setState(() {
                                  if (isSelected) {
                                    _selectedIndices.remove(index);
                                  } else {
                                    _selectedIndices.add(index);
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                // 3. 하단 선택완료 버튼
                Container(
                  padding: const EdgeInsets.all(20),
                  color: Colors.white,
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _submitting || _selectedIndices.isEmpty
                          ? null
                          : _submitSelectedContacts,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD45D65),
                        disabledBackgroundColor: const Color(0xFFE5E7EB),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        _submitting ? '등록 중…' : '선택완료',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
