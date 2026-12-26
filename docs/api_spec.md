# SIG API v0.2

기능과 API는 아래 두 문서의 v0.2 개발 범위를 따릅니다. 기존 REST 초안은 v0.2의 논리 operation으로 대체합니다.

- [기능명세 v0.2](SIG_기능명세_v0.2.md)
- [API 명세 v0.2](SIG_API명세_v0.2.md)

| 범위 | Flutter 연동 지점 |
| --- | --- |
| AUTH01–04 · Q01 · M01–02 · M08–09 · M15 | [인증 및 프로필](../lib/services/auth_backend.dart) |
| Q02 · Q04 · Q08 · M05 · M12–14 · M16 · S01 | [매칭과 안전](../lib/services/match_service.dart) |
| Q03 · M03–04 | [등록](../lib/services/registration_service.dart) |
| Q05 · M07 | [앱 내 알림](../lib/services/notification_service.dart) |
| Q06–07 · M06 · M10–11 · S02 | [채팅](../lib/services/chat_service.dart) |

운영 계약의 필드명, 동의 버전, 신고 처리, 연령·적격성 검증과 데이터 보존 기준은 원문 협의 항목으로 남아 있습니다. 가상 계정의 확인 상태를 실제 이용 자격으로 사용하지 않습니다. 디버그 모드에서만 의존성을 주입하며 외부 SMS·푸시를 발송하지 않습니다. 읽음과 차단 등 상태는 같은 앱 실행에서 A·B·C로 계정을 전환해 확인할 수 있습니다. 세션만 로컬에서 복원하고 매칭 서버 데이터는 메모리에 둡니다.
