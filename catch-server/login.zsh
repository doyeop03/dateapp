# 프로젝트 루트에서 source ./login.zsh 실행. 이후 같은 터미널에서는 sig-login.
sig-login() {
  emulate -L zsh
  unsetopt xtrace
  local result
  result=$(command python3 - "${1:-01000000003}" 3<<<"${TOKEN:-}" <<'PY'
import http.client
import json
import sys

phone = sys.argv[1]
if phone not in {"01000000001", "01000000002", "01000000003"}:
    sys.exit("테스트 번호 01000000001~01000000003만 사용할 수 있어.")

def request(path, data=None, token=None, check=False):
    conn = http.client.HTTPConnection("127.0.0.1", 8081, timeout=5)
    try:
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        conn.request("POST" if data else "GET", "/api/" + path,
                     json.dumps(data) if data else None, headers)
        response = conn.getresponse()
        if check and response.status in (401, 404):
            return None
        if response.status == 429:
            sys.exit("인증번호 재발급 제한 중이야. 30초 후 다시 실행해 줘.")
        if response.status == 404:
            sys.exit("API를 찾지 못했어. mock 프로필과 회원 정보를 확인해 줘.")
        if response.status != 200:
            sys.exit(f"{path} 요청 실패 (HTTP {response.status})")
        return json.load(response)
    finally:
        conn.close()

try:
    with open(3) as current:
        existing = current.read().strip()
    if existing:
        me = request("users/me", token=existing, check=True)
        if me and me["phoneNumber"] == phone:
            print(f'기존 로그인 유지 (회원 ID {me["id"]})', file=sys.stderr)
            print(existing)
            sys.exit(0)
    issued = request("auth/phone/request", {"phone": phone})
    login = request("auth/phone/verify", {"challengeId": issued["challengeId"], "code": "123456"})
    if login["nextStep"] == "SIGNUP_REQUIRED":
        sys.exit("가입 또는 약관 동의가 필요한 계정이야. 자동 가입은 하지 않았어.")
    token = login["accessToken"]
    if login["nextStep"] != "SIGNED_IN" or not token:
        sys.exit("인증에 실패했어.")
    me = request("users/me", token=token)
    if me["id"] != login["userId"] or me["phoneNumber"] != phone:
        sys.exit("요청한 계정과 응답이 달라서 중단했어.")
    print(f'로그인 성공 (회원 ID {me["id"]})', file=sys.stderr)
    print(token)
except (OSError, http.client.HTTPException):
    sys.exit("127.0.0.1:8081 연결 실패. mock 서버가 실행 중인지 확인해 줘.")
except (ValueError, KeyError, TypeError):
    sys.exit("서버 응답 형식을 확인해 줘.")
PY
  ) || {
    [[ -n ${TOKEN:-} ]] && print -u2 "로그인 실패. 기존 TOKEN은 변경하지 않았어."
    return 1
  }
  typeset -g TOKEN="$result"
}
sig-login "$@"
