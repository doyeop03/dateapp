#!/bin/zsh
set -eu
setopt pipefail
cd "${0:A:h}"
export SIG_DEMO_PORT=${SIG_DEMO_PORT:-8083}
app="../dateapp/build/macos/Build/Products/Debug/my_test_app.app"
if [[ ! -d "$app" || "${1:-}" == --build ]]; then
  (cd ../dateapp && flutter build macos --debug --no-pub)
fi
launch_pair() {
  open -n --env SIG_DEMO_PORT="$SIG_DEMO_PORT" --env SIG_CHAT_DEMO=A "$app"
  open -n --env SIG_DEMO_PORT="$SIG_DEMO_PORT" --env SIG_CHAT_DEMO=B "$app"
}
if [[ "${1:-}" == --windows ]]; then
  launch_pair
  exit
fi
./gradlew --offline --console=plain chatDemo | while IFS= read -r line; do
  print -r -- "$line"
  if [[ "$line" == SIG_CHAT_READY ]]; then
    launch_pair
    print '채팅 탭 → 상대방 선택 → 메시지 전송. 반대 창에 자동 수신. 종료는 Ctrl+C'
  fi
done
