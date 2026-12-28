# SIG — API 명세서 v0.2

- 상태: 도엽 결정 반영, 연령·이용 목적 정책 확인 중. 확정 GraphQL 스키마나 배포된 API가 아님.
- 대응: SIG_기능명세_v0.2.md
- 기술 방향: Flutter + Amplify Auth(Cognito), AppSync(GraphQL), Lambda, DynamoDB. 인증 API는 Cognito SDK를 사용하고 아래 인증 이름은 Flutter 서비스 인터페이스의 논리 명칭이다. Q/M/S 이름은 제안 GraphQL operation/구독 이름이다.
- 목적: 프론트는 같은 계약의 Mock Service로 개발하고, 백엔드는 같은 입력·출력·오류 규격을 실제로 구현한다. DB 내부 구조·해시·인덱스·Lambda 코드와 프론트 DTO를 동일하게 만들 필요는 없다.

> v0.2 정책 개정 · M04는 매칭 전까지만 허용한다. 매칭 이후의 취소 거절에는 기존 CONFLICT 코드를 적용하는 안을 기준으로 Mock을 구현한다.

## 1. 공통 규약

- 요청/응답 형식: JSON 표현으로 예시, 실제 전송은 GraphQL 변수 및 selection set.
- ID: 불투명한 문자열(ID), 시간: UTC ISO 8601 문자열. 프론트에서 현지 시간 변환.
- 타입: ! 필수/비null, ? 선택/nullable, [T] 배열, Int 정수, Boolean 불리언, String 문자열.
- 인증: 별도 표시가 없으면 유효하게 인증된 본인만 호출. 가입 미완성/적격성 미확인 계정은 Q01/M01/탈퇴 등 제한된 작업만 가능. 나머지는 ACTIVE 계정만 이용. 이전 성적 만남 목적과 성인 전용 해제 요청이 충돌하는 상태이므로 연령 정책 확정 전에는 실제 매칭·채팅을 성인 적격성이 확인된 계정에 한정하거나 Mock 환경에서만 개발한다. 적격성은 전화번호 소유 인증과 별도이고, 구체적 검증 수단은 공동 결정한다.
- 본인 ID는 인증 토큰에서 서버가 확인한다. 앱에서 ownerUserId, senderId, ownerPhoneHash 등 권한의 근거를 넘기지 않는다.
- 기본 페이지 규격: 요청 limit:Int? (기본 20, 최대 50 제안), cursor:String?; 응답 {items:[T], nextCursor:String?}. cursor는 불투명, 마지막 페이지 null.
- 쓰기 요청은 requestId:ID를 받는 항목에서 사용자의 재시도에도 중복 부작용을 방지한다. 동일 키/다른 내용은 CONFLICT.
- 성공 응답은 GraphQL data 아래 지정 필드, 실패는 errors의 extensions.code로 표준화하는 방안을 제안(실제 SDK 오류 변환은 공동 확인). 등록 일부 실패는 항목별 result로 제공. 오류 메시지에 타인 가입 여부·등록 여부를 노출하지 않는다.
- 서버에서 입력 검증 및 인증/참여자 권한 확인. 프론트 검증은 UX용. 연락처 원문·인증코드·해시·메시지 본문을 불필요하게 로그에 남기지 않는다.

## 2. 공통 DTO (프론트 표시 계약)

| 타입 | 필드 |
|---|---|
| Profile | userId:ID!, displayName:String?, maskedPhone:String!, createdAt:String!, pushMatch:Boolean!, pushMessage:Boolean! |
| ProfileState | state:INCOMPLETE/ACTIVE/DELETE_PENDING!, eligibilityState:PENDING/VERIFIED/INELIGIBLE!, profile:Profile? |
| HomeSummary | registeredCount:Int!, matchCount:Int!, unreadNotificationCount:Int!, recentNotifications:[NotificationItem]! |
| RegistrationItem | registrationId:ID!, contactLabel:String!, maskedPhone:String!, createdAt:String! (본인 목록의 표시 정보만) |
| MatchCard | matchId:ID!, state:HIDDEN/REVEALED/RESTRICTED!, partnerContactLabel:String?, matchedAt:String?, canChat:Boolean!, roomId:ID? |
| NotificationItem | notificationId:ID!, type:MATCH_CREATED/CHAT_READY/NEW_MESSAGE!, title:String!, body:String!, matchId:ID?, roomId:ID?, createdAt:String!, isRead:Boolean! |
| ChatRoom | roomId:ID!, matchId:ID!, partnerContactLabel:String!, lastMessage:String?, lastMessageAt:String?, unreadCount:Int!, state:ACTIVE/CLOSED! |
| MessageItem | messageId:ID!, roomId:ID!, isMine:Boolean!, content:String!, createdAt:String!, readByOther:Boolean! |
| RegistrationResult | clientItemId:ID!, outcome:ACCEPTED/DUPLICATE/INVALID_PHONE/SELF_REGISTRATION/NOT_ALLOWED!, registrationId:ID? |
| BlockItem | blockId:ID!, label:String!, createdAt:String! |

HIDDEN MatchCard: partnerContactLabel, matchedAt, roomId는 null, canChat=false. RESTRICTED MatchCard는 연락 중단 후 기록 보존용이며 canChat=false, roomId=null. 공개 경험이 없는 사용자는 기존에 숨긴 식별정보를 계속 반환하지 않는다. partnerContactLabel은 본인이 등록 시 저장한 연락처 이름 또는 직접 입력한 별칭이다. 상대방의 자기소개용 이름/사진/전화번호는 제공하지 않는다. HIDDEN 상태에서는 상대 식별자, 연결된 registrationId, 실제 매칭 시각(또는 불필요한 정밀 정보)을 반환하지 않는다. matchedAt는 공개 후에만 반환. 공개 전 대기 목록은 개별 매칭 상태를 숨김. registeredCount는 Q03의 전체 페이지 대상 건수, matchCount는 Q04의 전체 페이지 대상 건수로 정의하며 차단/숨김 정책 적용. 매칭된 등록은 공개 여부와 관계없이 취소할 수 없다. 매칭 사실 자체는 타이밍/등록 수로 추론될 수 있으므로 완전한 상대 익명성을 보장하지 않는다.

## 3. 인증 — AuthService (실제 Cognito 인증과 별도 계약)

| ID | Flutter 논리 함수 | 입력 | 반환/동작 |
|---|---|---|---|
| AUTH01 | requestPhoneCode | phone:String! | challengeId:String!, resendAfterSeconds:Int!; 실제 인증 세션 매핑은 상우와 합의 |
| AUTH02 | verifyPhoneCode | challengeId:String!, code:String! | 인증 성공/실패 상태, 필요한 다음 단계. 성공 시 SDK 세션 확보 후 Q01 호출 |
| AUTH03 | restoreSession | 없음 | signedIn:Boolean!, 만료 시 재인증 |
| AUTH04 | signOut | 없음 | 인증 세션·캐시 정리 |

전화번호 + SMS 인증코드로 가입·로그인한다. 이메일·비밀번호·소셜 로그인은 초기 제외. 신규 및 기존 사용자의 세부 Cognito 플로우는 백엔드 개발자가 지원 방식에 맞추되 전화번호 소유 검증은 실제로 수행한다. Mock에서는 가짜 코드와 가상 번호를 사용하며 운영용 인증 우회 없음. 앱에 AWS 관리자 자격증명·서버 비밀키를 두지 않는다.

## 4. Query (조회)

| ID | Operation | 입력 | 반환 | 호출 화면/조건 |
|---|---|---|---|---|
| Q01 | getMyProfile | 없음 | ProfileState | 앱 시작, 가입 분기, 마이페이지 |
| Q02 | getHomeSummary | 없음 | HomeSummary | 홈, 마이페이지 요약 |
| Q03 | listMyRegistrations | limit?, cursor? | Page<RegistrationItem> | 내 대기/등록 명단. 상대 정보 공개 전까지 개별 매칭 여부 표시하지 않으며 본인이 공개한 뒤 해당 등록 항목 제외 |
| Q04 | listMyMatches | limit?, cursor? | Page<MatchCard> | 매칭성공 목록, 화면 갱신 |
| Q05 | listMyNotifications | limit?, cursor?, unreadOnly:Boolean? | Page<NotificationItem> | 알림 목록 |
| Q06 | listMyChatRooms | limit?, cursor? | Page<ChatRoom> | 채팅 목록. 참여자만 |
| Q07 | listMessages | roomId:ID!, limit?, cursor? | Page<MessageItem> | 대화 최신부터 페이지 조회. 활성/종료방 조회 정책 적용 |
| Q08 | listMyBlocks | limit?, cursor? | Page<BlockItem> | 차단 관리. 대상 가입 여부 미노출 |

모든 Query에서 본인 데이터만 조회한다. Q04의 HIDDEN 응답은 서버가 제한한다. UI에서만 숨기는 것은 금지.

## 5. Mutation (변경)

| ID | Operation | 입력 (모든 필수값 ! 표기) | 반환 | 서버 처리 |
|---|---|---|---|---|
| M01 | createMyProfile | displayName:String?, termsVersion:String!, privacyVersion:String!, requestId:ID! | Profile | 인증 번호와 계정 연결, 동의 시각 서버 기록, 선택 본인 이름 저장(상대 공개에 사용하지 않음). 적격성 검증은 별도 정책/서버 상태 처리 |
| M02 | updateMyProfile | displayName:String?, pushMatch:Boolean?, pushMessage:Boolean? | Profile | 본인 수정 허용 필드만 반영 |
| M03 | registerContacts | requestId:ID!, contacts:[{clientItemId:ID!, contactLabel:String!, phone:String!}]! | {results:[RegistrationResult]!} | 전화번호부 선택 및 직접 입력의 공통 API. 선택 번호만 처리. 누적 등록 상한·자동 만료 없음. 상호 유효 등록 및 이용 적격성 충족 시 최초 매칭 원자적 생성 |
| M04 | cancelRegistration | registrationId:ID!, requestId:ID! | {success:Boolean!} | 본인 WAITING 등록만 취소 가능. MATCHED는 본인의 공개 여부와 무관하게 CONFLICT로 거절하고 상태를 유지한다. |
| M05 | revealMatch | matchId:ID!, requestId:ID! | MatchCard | 본인이 등록한 상대 연락처 별칭 및 매칭 날짜를 공개, 본인 대기 목록에서 항목 제외. 양측 공개 및 권한 충족 시 채팅방 1개 생성, 양측 CHAT_READY 알림 각 1회 |
| M06 | leaveChatRoom | roomId:ID!, requestId:ID! | {success:Boolean!} | 어느 한쪽 나가기 시 채팅 종료 및 신규 송신 차단. 매칭 기록 유지, 새 채팅/재매칭 자동 생성 없음 |
| M07 | markNotificationsRead | notificationIds:[ID!]! | {updatedCount:Int!} | 본인 알림 읽음 처리 |
| M08 | upsertPushDevice | deviceId:ID!, token:String!, platform:ANDROID/IOS! | {success:Boolean!} | 인증 사용자 장치 토큰 연결 |
| M09 | removePushDevice | deviceId:ID! | {success:Boolean!} | 해당 장치 토큰 해제(로그아웃 전) |
| M10 | sendMessage | roomId:ID!, clientMessageId:ID!, content:String! | MessageItem | 활성 참여자·차단 상태 확인, 메시지 저장, 중복 전송 방지 및 알림 |
| M11 | markRoomRead | roomId:ID!, throughMessageId:ID! | {success:Boolean!, unreadCount:Int!} | 본인 읽음 위치를 단조 증가, 상대 메시지 권한 확인 |
| M12 | blockContact | phone:String!, requestId:ID! | {blockId:ID!} | 번호 기준 차단. 가입 여부 반환 금지 |
| M13 | blockMatch | matchId:ID!, requestId:ID! | {blockId:ID!} | 매칭 접근 및 신규 메시지 중단, 기존 매칭 기록 유지(삭제 정책 예외), 재매칭 방지 |
| M14 | reportMatch | matchId:ID!, reasonCode:String!, details:String?, messageIds:[ID]?, requestId:ID! | {reportId:ID!} | 참여자·증거 메시지 권한 확인, 신고 접수 |
| M15 | requestAccountDeletion | requestId:ID! | {status:ACCEPTED!} | 재인증 확인, 이용 중단·개인 데이터 삭제 절차 시작 |
| M16 | unblockContact | blockId:ID!, requestId:ID! | {success:Boolean!} | 본인 차단 해제; 이전 매칭/채팅 자동 복구 및 동일 계정 쌍 재매칭 없음 |

M02는 필드가 없으면 변경하지 않는다. 등록 인원 누적 상한 및 자동 유효기간은 두지 않는다. M03 요청당 배열은 1~50개(제안, 필요 시 여러 묶음 호출), 번호는 국가코드 포함 표준화 가능한 값, 별칭은 1~50자(제안, 연락처 이름 또는 직접 입력 이름), 텍스트 메시지는 1~2000자(제안). 서버가 악용 방지용 요청 빈도·크기 제한과 입력값을 검증한다. 정상 누적 등록 개수 제한과 별개다. 사진/첨부 및 메시지 삭제 API는 제공하지 않는다. 일반 매칭 해제(endMatch) API 및 재매칭 API는 폐기한다. 오류 규칙과 세부 제한은 공동 확정.

## 6. 핵심 요청/응답 예시

예시는 GraphQL operation의 논리적 변수 및 payload이다. 전화번호는 설명용 마스킹/가상 값이며 실번호 테스트용이 아니다.

### M03: 연락처 등록

요청 변수:
```json
{
  "requestId": "req_001",
  "contacts": [
    {"clientItemId": "local_01", "contactLabel": "테스트 B", "phone": "+82 10-XXXX-XXXX"}
  ]
}
```

정상 처리 결과 예시:
```json
{
  "results": [
    {"clientItemId": "local_01", "outcome": "ACCEPTED", "registrationId": "reg_001"}
  ]
}
```

- ACCEPTED는 대상의 가입 여부·일방 등록 여부·특정 대상과의 매칭 여부를 나타내지 않는다.
- 여러 사람을 등록하는 경우에도 응답으로 대상별 matched 값이나 상대 사용자 ID를 주지 않는다. 매칭 발생은 매칭 목록/본인 이벤트로 통지.
- DUPLICATE는 본인 중복 등록만 나타낸다. NOT_ALLOWED에는 타인의 차단 여부/가입 여부 등 식별 가능한 이유를 제공하지 않는다.

### M04: 등록 취소

본인 소유의 유효한 등록을 조회하고 M03과 같은 원자적 처리 범위에서 상태를 검사한다. 취소가 먼저 확정되면 WAITING → CANCELLED로 전환하며 이후 반대 등록만으로는 매칭이 생기지 않는다. 같은 requestId로 성공한 취소를 재시도하면 같은 성공을 반환한다. 새 키로 이미 취소되었거나 존재하지 않는 등록을 요청하면 NOT_FOUND를 반환한다. 매칭이 먼저 확정되면 양측 모두 취소할 수 없다. M04 거절은 등록·매칭·공개 상태·채팅 권한을 변경하지 않으며 상대에게 알리지 않는다. 기존 차단·신고·나가기·탈퇴는 각 전용 작업으로 처리한다.

- 입력은 registrationId, requestId를 유지한다. 성공 시 `{success:true}`를 반환한다. Flutter 어댑터는 성공을 확인하고 `Future<void>`를 완료한다.
- 이미 매칭된 본인 등록은 공개 후에도 `errors[].extensions.code=CONFLICT`로 거절한다. 소유하지 않은 ID는 NOT_FOUND로 처리한다. 응답에 matchId, 이름, 매칭 시각을 넣지 않는다.
- Q03은 미매칭 등록과 미공개 매칭 등록에 동일한 필드를 반환한다. 개별 상태나 취소 가능 여부를 내려주지 않는다. 취소 거절 시 Q02·Q03·Q04를 재조회한다. 취소 결과로 매칭 상대를 추론할 가능성은 남는다.

### Q04: 매칭 목록

공개 전:
```json
{
  "items": [
    {"matchId":"mat_001","state":"HIDDEN","partnerContactLabel":null,"matchedAt":null,"canChat":false,"roomId":null}
  ],
  "nextCursor":null
}
```

### M05: 상대 확인

요청:
```json
{"matchId":"mat_001","requestId":"req_002"}
```

상대 확인 후 양측 확인 완료된 예시:
```json
{"matchId":"mat_001","state":"REVEALED","partnerContactLabel":"테스트 B","matchedAt":"2026-12-19T05:00:00Z","canChat":true,"roomId":"room_001"}
```

상대도 아직 확인하지 않았다면 canChat=false, roomId=null. 양측 공개가 끝나야 채팅방 한 개를 생성한다. 반환 이름은 요청자 본인의 등록 별칭이며 상대 가입 이름·전화번호·다른 등록 목록은 반환하지 않는다. 공개 시 원본 등록과 매칭을 보존하고 Q03과 Q02의 등록 수에서 본인 항목만 제외한다. 상대의 카드와 대기 목록은 상대가 직접 공개할 때까지 유지한다. 최초 매칭 시 양측에 MATCH_CREATED를 한 건씩 기록한다. 양측 공개 시 매칭 ID별 방 생성과 양측 CHAT_READY 기록을 원자적으로 처리한다. 같은 키 재시도와 다른 키 중복 공개 모두 기존 카드의 최신 상태를 반환하고 알림과 방을 중복 생성하지 않는다.

### Q05: 앱 내 알림

```json
{
  "items":[{"notificationId":"noti_001","type":"MATCH_CREATED","title":"새로운 시그널","body":"새로운 시그널이 도착했어요.","matchId":"mat_001","roomId":null,"createdAt":"2026-12-19T05:00:00Z","isRead":false}],
  "nextCursor":null
}
```

### M10: 메시지 전송

요청:
```json
{"roomId":"room_001","clientMessageId":"msg_local_001","content":"안녕하세요!"}
```

응답:
```json
{"messageId":"msg_001","roomId":"room_001","isMine":true,"content":"안녕하세요!","createdAt":"2026-12-19T05:10:00Z","readByOther":false}
```

senderId는 서버에서 인증 정보로 확인. 상대방 수신 시 isMine=false. clientMessageId는 재시도 중복 방지에 사용.

## 7. 실시간 및 푸시

| ID | 논리 구독 | 이벤트 | 권한 |
|---|---|---|---|
| S01 | onMyStateChanged | MATCH_CREATED, MATCH_UPDATED, CHAT_READY, NOTIFICATION_CREATED, REGISTRATION_CHANGED 등의 상태 변경 힌트 | 연결된 인증 사용자만. 매칭 전 타인의 등록 이벤트 통지 금지 |
| S02 | onRoomStateChanged(roomId) | MESSAGE_CREATED, READ_UPDATED, ROOM_CLOSED 등의 변경 힌트 | 허용된 대화방 참여자만. 나가기/차단/탈퇴 시 권한 재검사 및 구독 종료 |

- 구독 payload는 {eventId:ID!, type:String!, resourceId:ID?} 최소 정보. 매칭 미공개 상태 식별정보 없음. 프론트는 관련 Query 재조회하여 데이터 확정.
- 이벤트 중복/순서 뒤바뀜 처리, 앱 재연결·포그라운드 전환 시 조회로 복구.
- 실제 AppSync 구독 발행 방법(인증된 mutation 또는 별도 이벤트 발행 처리)은 백엔드 설계 시 검증. DB에 직접 쓰기만 하면 실시간 구독까지 자동으로 전파된다고 가정하지 않는다.
- 푸시는 보조 전달 경로. 서버는 앱 내 알림 기록을 우선 생성하고 장치 토큰·사용자 설정에 따라 발송 재시도. 푸시 수신 여부는 매칭 진실값이 아니다.

## 8. 오류 코드

| code | 의미 | 프론트 처리 |
|---|---|---|
| UNAUTHENTICATED | 인증/세션 만료 | 재로그인 |
| PROFILE_REQUIRED | 가입 미완 | 가입 화면 |
| INELIGIBLE | 이용 적격성 미충족 또는 미확인 | 매칭·채팅 제한 안내 |
| INVALID_INPUT | 필수값/형식 오류 | 입력값 수정 |
| INVALID_CODE / CODE_EXPIRED | 인증코드 오류/만료 | 오류 표시/재요청 |
| RATE_LIMITED | 요청 제한 | 재시도 안내, retryAfterSeconds가 있으면 표시 |
| NOT_FOUND | 존재하지 않거나 접근 불가능한 데이터 | 목록 새로고침, 타인 존재 여부 추론 방지 |
| FORBIDDEN | 권한 부족 | 일반 권한 안내 |
| CONFLICT | 상태 충돌/요청 키 충돌 | 최신 목록 조회 및 안내 |
| CHAT_UNAVAILABLE | 채팅 잠금/종료 | 입력창 비활성화 |
| SERVICE_UNAVAILABLE / INTERNAL_ERROR | 일시적 장애 | 같은 요청 키로 재시도 |

예시:
```json
{"data":null,"errors":[{"message":"요청을 처리할 수 없습니다.","extensions":{"code":"CONFLICT"}}]}
```

## 9. 백엔드 설계 제안 (DB 내부, 프론트 응답 아님)

논리 데이터: UserProfile, PhoneIdentity, Registration, Match, Notification, ChatRoom, Message, Block, Report, PushDevice.

- UserProfile: 안정적인 계정 ID(Cognito 식별자 연계), 선택 본인 이름, 동의 및 계정 상태, 별도 적격성 검증 상태. 일반 프로필에 생년월일·성별·닉네임·사진은 저장하지 않는다.
- PhoneIdentity: 검증된 번호의 서버 전용 조회 키와 계정 ID, 검증/변경 이력. 국가코드 표준화 후 비밀키 기반 HMAC 같은 서버 전용 토큰을 검토한다. 단순 공개 SHA-256 번호 해시는 권장하지 않는다. 인증 시스템에 필요한 원본 번호 보관과 별도로 앱 DB는 원본 번호 최소화.
- Registration: 소유자 계정 ID, 소유자/대상 전화 식별 토큰, 내부 상태, 요청자 전용 연락처 별칭, 생성 시각. 선택된 번호만 처리한다. 누적 등록 인원 무제한, 자동 만료 없음. 삭제·번호 재할당 및 보존 정책 적용. 미가입 대상 및 번호 변경/재할당 안전 정책 필요.
- 매칭 조회: PK=ownerPhoneKey, SK=targetPhoneKey와 같은 복합키(제안)로 반대 방향 한 건을 조회. 본인 목록 조회용 별도 접근 패턴도 고려. 한 테이블 PK/SK를 두 조합으로 동시에 가정하지 않는다.
- Match: 정렬한 두 안정적인 계정 ID의 유일한 매칭 식별 규칙, 각 확인 상태 및 연락 제한 상태. 같은 두 안정적 계정 ID 조합에 최초 매칭 1개만 생성. 일반 해제/재매칭 금지. 탈퇴·삭제 권리 보장을 포함해 보관 정책을 확정.
- ChatRoom: 양쪽 공개 후 매칭당 채팅방 1개, 텍스트 메시지·읽음 위치. 한쪽이 나가거나 차단하면 새 메시지 금지 및 자동 재생성 없음.
- Notification: 수신 사용자와 이벤트 중복 방지 키. 매칭 생성/알림 기록의 일관성 및 발송 실패 복구.
- Block, Report, PushDevice: 차단 정책, 신고 접근권한 및 보존정책, 장치 토큰 연결/해제.

핵심 서버 처리: 인증 계정 소유 확인 → 번호 정규화/토큰화 → 중복·본인·차단 검사 → Registration 저장 → 반대 등록 조회 → 조건부/트랜잭션 등으로 두 유효 등록, 이용 적격성 및 최초 단일 Match의 일관성 확보 → 알림 이벤트 기록 → 발행. 두 요청이 동시에 들어오거나 실패 후 재시도되는 상황에서도 매칭 유실/중복이 없도록 테스트 및 복구 흐름 설계. 전화번호 변경·재활용 시 이전 등록을 신규 소유자에 무조건 연결하지 않는다.

직접 일반 사용자에게 민감한 Registration/Match 원본 모델의 자동 CRUD 권한을 주는 것은 금지. 안전한 projection/API를 사용한다. 가입 여부 조회, 나를 등록한 사용자 목록 조회 등 상대를 탐색하는 API는 제공하지 않는다.

## 10. 프론트 구현 가이드

```text
lib/services/
  auth_service.dart          # 추상 계약
  mock_auth_service.dart     # 가상 계정 및 코드 검증
  registration_service.dart
  match_service.dart
  notification_service.dart
  chat_service.dart
  mock/                      # 동일 인터페이스의 Mock 구현 및 테스트 저장소
lib/models/                  # 위 DTO
lib/screens/                 # 렌더링, 입력, UI 상태
amplify/                     # 상우 담당: 실제 백엔드
docs/                        # 공동 관리: 명세서
```

권장: 동일한 Service 인터페이스를 Mock/실제 구현에 적용하고 DI(의존성 주입)로 선택. 등록·대기·매칭·알림·채팅이 서로 다른 독립 더미 목록으로 꼬이지 않도록 하나의 테스트 상태 저장소를 공유한다. 백엔드 완료 후 서비스 구현체를 교체하고 오류·실시간 수신·인증 및 권한을 통합 테스트.

## 11. 협의 체크리스트

- [ ] 인증 플로우와 실제 Amplify 설정/개발 환경
- [x] 가입: 전화번호 인증 필수, 본인 이름 선택, 상대 표시명은 연락처 별칭
- [ ] 연령 및 서비스 목적 충돌 해소, 별도 이용 적격성 검증 방식, 동의 버전
- [ ] M03과 M04 동시 처리 시 조건부 갱신 방식, M04 거절 코드와 SDK 매핑, 반복 취소 시도 제한
- [ ] M05 양측 동시 공개 시 방·알림 유일성 및 재시도 응답 통합 검증
- [x] 공개 전 대기 목록 유지, 본인 공개 후 제외; 양쪽 공개 후 채팅 생성
- [ ] API operation명, 필드명, 타입, null 처리, 오류 규격
- [ ] 요청 제한, 페이지네이션, 중복 요청 처리
- [ ] 번호 변경·재할당·미가입자 데이터 보존·삭제 정책
- [x] 일반 매칭 해제/재매칭 없음; 채팅방 나가기·차단·신고·탈퇴 유지
- [ ] 기존 대화 및 차단 해제 후 연락 권한/삭제 정책 검토
- [x] 매칭 성공·채팅 활성화·새 메시지 알림만
- [ ] 실시간 전파 방식 및 푸시 구현
- [ ] 운영용과 테스트용 인증/DB 분리, 개인정보 검토
- [ ] A/B/C 가상 계정 통합 테스트 및 PR 기준

연령 및 적격성 정책을 해결하고 백엔드 개발자와 합의한 계약은 v1.0으로 변경하고, 이후 호환성을 깨뜨리는 수정은 양측 합의 및 명세 업데이트 후 적용한다.
