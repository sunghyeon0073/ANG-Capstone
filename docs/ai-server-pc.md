# AI 서버 PC 상세

[INSTALL.md](../INSTALL.md) 6단원(AI 서버 PC)과 8단원(SSH 역터널)의 상세판이다.

---

## 1. 서버 PC에서 돌아가는 것

| 프로그램 | 포트 | 자동 실행 방법 | 확인 명령 |
|---|---|---|---|
| Ollama (Qwen3 모델 `ang-ai`, `ang-secretary`) | 127.0.0.1:11434 | Windows용 Ollama 설치 시 로그인할 때 자동 실행 | `curl.exe http://127.0.0.1:11434/api/tags` |
| HWP 브릿지 (`HwpBridge/main.py`) | 127.0.0.1:8877 | 작업 스케줄러 `ANG-HwpBridge` (INSTALL.md 6-5) | `curl.exe http://127.0.0.1:8877/health` |
| SSH 역터널 (`C:\ANG\scripts\ang-tunnel.ps1`) | - | 작업 스케줄러 `ANG-SSH-Tunnel` (INSTALL.md 8-3) | `Get-Content C:\ANG\scripts\ang-tunnel.log -Tail 5` |

- 세 가지 모두 **사용자가 로그인해야** 실행된다. 서버 PC를 재부팅하면 로그인까지 해 둔다.
- AI 서버(FastAPI `AI/main.py`)는 서버 PC가 아니라 **EC2의 ai 컨테이너**가 운영한다. 서버 PC에서는 시험용으로만 켠다(INSTALL.md 6-4).

### 누가 누구를 부르나

| 요청 | 경로 | 코드 |
|---|---|---|
| AI 문서 생성 | backend → `AI_BASE_URL`/chat (EC2 ai 컨테이너 8888) → `OLLAMA_BASE_URL` (EC2 localhost:11434 = 터널) → 서버 PC Ollama `ang-ai` | `DocumentService.java`, `AI/main.py` |
| AI 비서 | backend → `ollama.base-url`/api/generate (`host.docker.internal:11434` = socat → 터널) → 서버 PC Ollama `ang-secretary` | `AiAssistantAskService.java`, `OllamaConfig.java` |
| HWP 치환·생성·미리보기, DOCX 미리보기 | backend → `HWP_EDIT_BASE_URL` (`host.docker.internal:8877` = socat → 터널) → 서버 PC HWP 브릿지 | `DocumentService.java` |

## 2. 모델 (Qwen3 + Ollama)

### 2-1. Modelfile 비교

| 항목 | `AI/Modelfile` → `ang-ai` | `AI/Modelfile_secretary` → `ang-secretary` |
|---|---|---|
| 바탕 모델 (`FROM`) | `qwen3:14b` | `qwen3:8b` |
| temperature | 0.35 | 0.4 |
| top_p / top_k | 0.9 / 40 | 0.9 / 40 |
| repeat_penalty | 1.05 | 1.1 |
| num_ctx (한 번에 보는 글자 양) | 16384 | 2048 |
| num_predict (최대 출력 토큰) | 8192 | 512 |
| SYSTEM 요약 | 한국어 업무 문서 작성. 첫 줄 `# 제목`, 표 규칙, 문서 유형별 구조, find/replace JSON 지시 우선 | 개인 업무 비서. 주어진 일정·메일·문서·결재 데이터 안에서만 답, 자연스러운 한국어, `<think>` 출력 금지 |

| 파라미터 | 뜻 |
|---|---|
| temperature | 낮을수록 같은 질문에 같은 답 (문서는 일관성이 중요해서 낮게) |
| top_p, top_k | 다음 단어 후보를 얼마나 넓게 볼지 |
| repeat_penalty | 같은 말 반복을 줄이는 정도 |
| num_ctx | 입력+출력을 합쳐 기억하는 길이(토큰). 클수록 메모리를 많이 쓴다 |
| num_predict | 답의 최대 길이(토큰) |

### 2-2. 모델을 고쳤을 때 반영하기

**[실행 위치]** Windows PowerShell(서버 PC) · `C:\ANG\ANG-Capstone`

```powershell
Set-Location C:\ANG\ANG-Capstone
git pull
ollama create ang-ai -f .\AI\Modelfile
ollama create ang-secretary -f .\AI\Modelfile_secretary
ollama list
```

- `ollama create` 는 같은 이름이면 덮어쓴다. EC2 쪽은 다시 배포할 필요가 없다(모델 이름이 같으므로).
- `ollama ps` 로 지금 메모리에 올라가 있는 모델을 볼 수 있다.

## 3. AI 서버 API (`AI/main.py`)

| API | 요청 | 응답 | 비고 |
|---|---|---|---|
| `GET /health` | - | `{"status":"ok" 또는 "missing-pywin32","message":"HWP bridge is running"}` | pywin32 유무만 본다. Ollama 연결은 확인하지 않는다 |
| `POST /chat` | `{"message":"..."}` | `{"reply":"..."}` | `OLLAMA_MODEL`(기본 `ang-ai:latest`)에 `think=False` 로 요청. 실패 시 502 `Ollama request failed: ...` |
| `POST /hwp/replace`, `/hwp/create`, `/hwp/preview-pdf` | HWP 브릿지와 같은 형식 | | pywin32가 필요해서 EC2(리눅스)에서는 동작하지 않는다. 백엔드는 이 API를 `HWP_EDIT_BASE_URL`(HWP 브릿지)로 부른다 |

환경 변수: `OLLAMA_MODEL`, `OLLAMA_BASE_URL`(기본 `http://localhost:11434`).

## 4. HWP 브릿지 상세 (`HwpBridge/main.py`)

### 4-1. 필요한 것

- Windows + **한컴오피스 한글** (`/hwp/*`) + **MS Word** (`/docx/preview-pdf`)
- Python 3.12, `HwpBridge/requirements.txt` (fastapi 0.115.6, python-multipart, uvicorn[standard] 0.34.0, pywin32 308)
- 한글·Word를 COM 자동화로 띄우므로 **로그인된 사용자 세션**에서 실행

### 4-2. API

| API | 폼/본문 | 결과 파일 |
|---|---|---|
| `GET /health` | - | JSON |
| `POST /hwp/replace` | multipart: `file`(.hwp), `replacements`(JSON 배열 문자열), `output_format`(`hwp` 기본 / `pdf` / `docx`) | `<원본이름>-edited.<형식>` |
| `POST /hwp/create` | JSON: `{"title":"제목","content":"본문"}` | `<제목>.hwp` |
| `POST /hwp/preview-pdf` | multipart: `file`(.hwp) | `<원본이름>-preview.pdf` |
| `POST /docx/preview-pdf` | multipart: `file`(.docx) | `<원본이름>-preview.pdf` (Word `ExportAsFixedFormat`) |

`replacements` 예:

```json
[
  { "find": "홍길동", "replace": "김철수" },
  { "find": "2026.05.27", "replace": "2026.06.01" }
]
```

### 4-3. 손으로 시험하기

PowerShell 5.1은 명령 인자 안의 큰따옴표를 망가뜨리므로, JSON은 파일로 만들어 `curl.exe` 에 `<파일` 로 넘긴다. 파일은 `WriteAllText` 로 만든다(`Set-Content -Encoding UTF8` 은 파일 앞에 BOM을 붙여서 브릿지의 `json.loads` 가 실패한다).

**[실행 위치]** Windows PowerShell(서버 PC) · `C:\ANG\test` (시험할 `sample.hwp` 를 넣어 둔 폴더)

```powershell
New-Item -ItemType Directory -Force C:\ANG\test | Out-Null
Set-Location C:\ANG\test
[System.IO.File]::WriteAllText('C:\ANG\test\repl.json', '[{"find":"홍길동","replace":"김철수"}]')
curl.exe -s -o sample-edited.hwp -w "%{http_code}`n" `
    -F "file=@sample.hwp" -F "replacements=<repl.json" -F "output_format=hwp" `
    http://127.0.0.1:8877/hwp/replace
curl.exe -s -o sample-preview.pdf -w "%{http_code}`n" `
    -F "file=@sample.hwp" http://127.0.0.1:8877/hwp/preview-pdf
Get-ChildItem
```

✅ 성공 확인: `200` 두 번, `sample-edited.hwp`, `sample-preview.pdf` 가 생긴다.

### 4-4. 환경 변수 (선택)

| 변수 | 기본값 | 뜻 |
|---|---|---|
| `HWP_SAVE_FORMAT_HWP` / `_PDF` / `_DOCX` | `HWP` / `PDF` / `OOXML` | 한글 `SaveAs` 형식 이름. 한컴 버전에 따라 DOCX 형식 이름이 다르면 바꾼다 |
| `HWP_MAX_ATTEMPTS` / `HWP_RETRY_DELAY_SECONDS` | 3 / 1 | 한글 자동화 실패 시 재시도 횟수·간격(초) |
| `WORD_MAX_ATTEMPTS` / `WORD_RETRY_DELAY_SECONDS` | HWP 값과 같음 | Word 재시도 |

### 4-5. 결과 파일 응답과 임시 폴더

API는 받은 파일과 결과 파일을 `tempfile.mkdtemp()` 로 만든 임시 폴더에 두고 `_temp_file_response()` 로 돌려준다. 이 함수는 `FileResponse(..., background=BackgroundTask(_cleanup_temp_dir, temp_dir))` 라서 **응답을 다 보낸 뒤** 임시 폴더를 지운다. 중간에 실패하면 `except` 에서 바로 지운다. (`AI/main.py` 와 같은 방식)

- 예전 코드는 `with tempfile.TemporaryDirectory(...)` 블록 안에서 `FileResponse` 를 반환해서, 파일을 보내기 전에 폴더가 지워져 4개 API가 모두 **500** (`RuntimeError: File at path ... does not exist.`)을 냈다.
- 서버 PC에서 이 에러가 보이면 서버 PC의 소스가 예전 것이다. 7장 업데이트 순서대로 `git pull` 후 `ANG-HwpBridge` 작업을 다시 시작한다.

## 5. 작업 스케줄러 관리

**[실행 위치]** Windows PowerShell(서버 PC, 관리자) · 아무 폴더

```powershell
# 상태
Get-ScheduledTask -TaskName 'ANG-*' | Select-Object TaskName, State
Get-ScheduledTaskInfo -TaskName 'ANG-SSH-Tunnel' | Select-Object LastRunTime, LastTaskResult

# 다시 시작
Stop-ScheduledTask -TaskName 'ANG-HwpBridge'
Start-ScheduledTask -TaskName 'ANG-HwpBridge'

# 잠시 끄기 / 다시 켜기
Disable-ScheduledTask -TaskName 'ANG-SSH-Tunnel'
Enable-ScheduledTask -TaskName 'ANG-SSH-Tunnel'

# 삭제
Unregister-ScheduledTask -TaskName 'ANG-SSH-Tunnel' -Confirm:$false
```

- GUI로 보려면 `taskschd.msc` → **작업 스케줄러 라이브러리** 에서 `ANG-HwpBridge`, `ANG-SSH-Tunnel`.
- `Stop-ScheduledTask` 로 터널 작업을 멈춰도 `ssh.exe` 가 남아 있을 수 있다. `Get-Process ssh -ErrorAction SilentlyContinue | Stop-Process` 로 정리한다.

## 6. 역터널 상세

### 6-1. ssh 옵션 뜻 (`ang-tunnel.ps1`)

| 옵션 | 뜻 |
|---|---|
| `-N` | 원격 명령을 실행하지 않고 터널만 유지 |
| `-T` | 터미널(화면) 할당 안 함 |
| `-o ServerAliveInterval=30 -o ServerAliveCountMax=3` | 30초마다 살아 있는지 확인, 3번 응답 없으면 끊고 종료 → 스크립트가 10초 뒤 다시 연결 |
| `-o ExitOnForwardFailure=yes` | EC2에서 포트를 못 열면(이미 사용 중) 바로 종료 |
| `-o StrictHostKeyChecking=accept-new` | 처음 보는 서버 키는 자동 저장, 바뀐 키는 거부 |
| `-R 127.0.0.1:11434:127.0.0.1:11434` | EC2의 127.0.0.1:11434 → 서버 PC의 127.0.0.1:11434 |
| `-R 127.0.0.1:8877:127.0.0.1:8877` | EC2의 127.0.0.1:8877 → 서버 PC의 127.0.0.1:8877 |

### 6-2. socat이 필요한 이유

- sshd는 `-R` 포트를 기본적으로 EC2의 **127.0.0.1** 에만 연다.
- backend 컨테이너는 브리지 네트워크에 있어서, 컨테이너의 127.0.0.1은 컨테이너 자신이다. 호스트는 `host.docker.internal`(= `host-gateway` = docker0 `172.17.0.1`)로 부른다.
- socat이 `172.17.0.1:11434` 에서 받아 `127.0.0.1:11434` 로 넘겨 준다(8877도 같음). systemd 서비스(`ang-ollama-proxy`, `ang-hwp-proxy`)로 등록해 EC2 재부팅 후에도 자동 실행된다.
- ai 컨테이너는 host 네트워크라서 socat 없이 `localhost:11434` 로 바로 닿는다.

### 6-3. EC2 IP가 바뀌었을 때

**[실행 위치]** Windows PowerShell(서버 PC) · 아무 폴더

```powershell
$NewIp = '<EC2공인IP>'
(Get-Content C:\ANG\scripts\ang-tunnel.ps1) -replace "ubuntu@[0-9.]+", "ubuntu@$NewIp" |
    Set-Content C:\ANG\scripts\ang-tunnel.ps1 -Encoding UTF8
Stop-ScheduledTask -TaskName 'ANG-SSH-Tunnel'
Get-Process ssh -ErrorAction SilentlyContinue | Stop-Process
Start-ScheduledTask -TaskName 'ANG-SSH-Tunnel'
```

## 7. 서버 PC 업데이트 순서

1. `git pull` (`C:\ANG\ANG-Capstone`)
2. Modelfile이 바뀌었으면 `ollama create` 두 개 (2-2)
3. HwpBridge가 바뀌었으면 `.\HwpBridge\.venv\Scripts\python.exe -m pip install -r .\HwpBridge\requirements.txt` 후 `ANG-HwpBridge` 작업 다시 시작 (5)
