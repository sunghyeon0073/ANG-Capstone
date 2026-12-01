# 문제 해결

[INSTALL.md](../INSTALL.md) 9단원의 전체판이다. **증상 → 확인할 것 → 해결** 순서로 찾는다.
그래도 안 되면 [INSTALL.md 0-7 AI에게 질문하는 법](../INSTALL.md) 의 틀로 질문한다.

---

## 0. 로그 보는 법

| 무엇 | [실행 위치] | 명령 |
|---|---|---|
| 로컬 컨테이너 상태 | Windows PowerShell · `C:\ANG\ANG-Capstone` | `docker compose -f docker-compose.yml -f docker-compose.local.yml ps` |
| 로컬 백엔드 로그 | Windows PowerShell · `C:\ANG\ANG-Capstone` | `docker compose -f docker-compose.yml -f docker-compose.local.yml logs --tail=100 backend` |
| EC2 컨테이너 상태·로그 | EC2 터미널 · `~/ANG-Capstone` | `docker compose ps` / `docker compose logs --tail=100 backend ai frontend` |
| EC2 socat | EC2 터미널 · `~` | `sudo systemctl status ang-ollama-proxy ang-hwp-proxy --no-pager` / `sudo journalctl -u ang-ollama-proxy -n 50` |
| 서버 PC 터널 | Windows PowerShell(서버 PC) · 아무 폴더 | `Get-Content C:\ANG\scripts\ang-tunnel.log -Tail 20` |
| 서버 PC 작업 | Windows PowerShell(서버 PC) · 아무 폴더 | `Get-ScheduledTask -TaskName 'ANG-*' \| Select-Object TaskName, State` |
| CD 배포 | 웹 브라우저 | GitHub 레포 → Actions → `CD Deploy` → 실패한 실행 → `deploy` |

백엔드 로그는 **처음 나오는 `ERROR` 줄과 그 아래 `Caused by:`** 가 원인이다. 맨 아래 줄만 보면 원인을 놓친다.

## 1. PowerShell / Windows

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| `npm.ps1 파일을 로드할 수 없습니다`, `Activate.ps1 ... 스크립트를 실행할 수 없으므로` | 실행 정책 | `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force` |
| `'git'(또는 node, py, ollama) 용어가 ... 인식되지 않습니다` | 설치 직후인가 | PowerShell 창을 닫고 새로 연다. 그래도 안 되면 PC 재로그인 |
| `&&` 을 쓰면 `토큰 '&&'은(는) 이 버전에서 올바른 문 구분 기호가 아닙니다` | Windows PowerShell 5.1 | 명령을 한 줄씩 나눠 실행하거나 `;` 를 쓴다 |
| `curl` 결과가 이상한 표로 나온다 | PowerShell 5.1의 `curl` 은 `Invoke-WebRequest` 별칭 | `curl.exe` 로 쓴다 |
| API 응답의 한글이 `ì°ë...` 처럼 깨진다 | PowerShell 5.1의 `Invoke-RestMethod` | INSTALL.md 4-4처럼 `Invoke-WebRequest` + `[System.Text.Encoding]::UTF8.GetString(...)` |
| SQL을 넣었더니 한글이 `?` 로 들어갔다 | `Get-Content ... \| docker exec -i ...` 로 넣었나 | INSTALL.md 3-3처럼 `docker cp` 로 파일을 넣고 컨테이너 안에서 실행 |
| `docker exec ... sh -c '... "..." ...'` 에서 `ERROR 1064` | 작은따옴표 안의 큰따옴표 | PowerShell 5.1이 큰따옴표를 망가뜨린다. `docker exec ang-db mariadb -u... -p... ang -e "SELECT ... 'ang' ..."` 처럼 큰따옴표 안에 작은따옴표를 쓴다 |
| `ssh` 에서 `UNPROTECTED PRIVATE KEY FILE` | `.pem` 권한 | `icacls <키경로> /inheritance:r` → `icacls <키경로> /grant:r "${env:USERNAME}:R"` |

## 2. Docker Desktop

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| `failed to connect to the docker API at npipe:...` | Docker Desktop 실행 여부 | Docker Desktop 실행 → Engine running 까지 대기 |
| `request returned 500 Internal Server Error for API route` | Docker Desktop이 켜지는 중 | 30초~1분 뒤 다시 실행 |
| 빌드 중 `exit code: 137` / `Killed` | WSL 메모리 | 아래 명령으로 WSL 메모리를 늘리고 Docker Desktop 재시작 |
| `port is already allocated` | 같은 포트를 쓰는 프로그램 | `Get-NetTCPConnection -LocalPort 3306 -State Listen` 으로 확인 후 그 프로그램 종료 (DB는 `.env` 에 `DB_PORT=3307` 도 가능) |
| `Conflict. The container name "/ang-db" is already in use` | 다른 폴더에서 띄운 같은 이름의 컨테이너 | `docker ps -a` 로 확인 → 필요 없으면 `docker rm -f ang-db` (그 컨테이너의 볼륨은 남는다) |
| 디스크 부족 | `docker system df` | `docker image prune -f`, `docker builder prune -f` |

**[실행 위치]** Windows PowerShell · 아무 폴더 (WSL 메모리 늘리기, 값은 PC 메모리에 맞게)

```powershell
"[wsl2]`nmemory=8GB" | Set-Content -Path "$env:USERPROFILE\.wslconfig" -Encoding ASCII
wsl --shutdown
```

## 3. DB

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| `required variable DB_PASSWORD is missing a value` | `.env` 위치·내용 | `.env` 는 `C:\ANG\ANG-Capstone` (EC2는 `~/ANG-Capstone`)에, 값이 비어 있지 않게 |
| `ang-db` 가 계속 `health: starting` / `unhealthy` | `docker logs ang-db` | `.env` 의 `MARIADB_ROOT_PASSWORD` 가 처음 만들 때와 다르면 healthcheck가 실패한다. 아래 "DB 비밀번호를 바꿨더니 접속 실패" |
| `ang_init.sql` 결과 `table_count` 가 32가 아니다 | 이미 다른 테이블이 있던 DB인가 | 백엔드(JPA)가 먼저 만든 테이블이 있어도 `IF NOT EXISTS` 라 그대로 둔다. 새로 시작하려면 [docker-guide.md](docker-guide.md) "로컬 DB를 처음부터 다시 만들기" |
| HeidiSQL `Access denied for user 'ang'@'172.x.x.x'` | 비밀번호 | `.env` 의 `DB_PASSWORD` (처음 만들 때 값) |
| HeidiSQL `Can't connect to server on '127.0.0.1'` | `ang-db` 실행, 포트 | `docker ps` 에서 `0.0.0.0:3306->3306` 확인 |
| EC2에서 RDS 접속이 멈춰 있다 | `ang-rds-sg` | 인바운드 3306 소스 = `ang-ec2-sg`, RDS VPC = `ang-vpc`, 상태 `사용 가능` |
| `Unknown database 'ang'` (RDS) | `ang_init.sql` 실행 여부 | INSTALL.md 7-5 |
| `mysqldump: command not found` | MariaDB 11.4 이미지 | `mariadb-dump` 를 쓴다 (옵션 같음) |

**DB 비밀번호를 바꿨더니 접속 실패** — MariaDB 컨테이너는 볼륨이 비어 있을 때만 `.env` 의 사용자·비밀번호로 계정을 만든다. 둘 중 하나를 한다.

- 방법 1 (데이터 유지): `.env` 를 **처음 비밀번호로 되돌린다.**
- 방법 2 (데이터 삭제 후 새로): 백업(INSTALL.md 3-7) 후 아래 실행, 그리고 INSTALL.md 3-3부터 다시.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml down -v
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d db
```

## 4. 백엔드

| 로그·증상 | 원인 (코드) | 해결 |
|---|---|---|
| `Access key ID cannot be blank` | `S3Config.java` 가 빈 키로 `AwsBasicCredentials.create()` | `.env` 에 `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` |
| `Could not resolve placeholder 'AWS_ACCESS_KEY_ID'` | `gradlew bootRun` 인데 `.env` 에 키가 없다 | `.env` 에 키 추가 (bootRun은 `../.env` 를 읽는다) |
| `WeakKeyException: The specified key byte array is ... bits` | `JwtTokenProvider.java` `Keys.hmacShaKeyFor()` 는 256비트(32바이트) 이상 필요 | `JWT_SECRET` 32자 이상 |
| `Communications link failure`, `Connection refused`, `UnknownHostException: db` | DB 주소 | 로컬 Docker: `jdbc:mariadb://db:3306/ang` + `ang-db` healthy / bootRun: `localhost` / EC2: RDS 엔드포인트 |
| `Access denied for user` | DB 계정 | `DB_USERNAME`, `DB_PASSWORD` (RDS는 마스터 사용자) |
| 로그인 401 | 계정 | `admin` / `qwer1234!`. `DataInitializer.java` 가 백엔드 시작 때마다 admin 비밀번호를 `qwer1234!` 로 되돌린다 |
| 로그인 403 / CORS 에러 (브라우저 콘솔 `blocked by CORS policy`) | `SecurityConfig.java` 의 `CORS_ALLOWED_ORIGIN_PATTERNS` | 브라우저 주소창의 주소(`http://<EC2공인IP>:5500`)를 쉼표로 추가 → `docker compose up -d` |
| `/api/health` 는 되는데 업로드가 `413` | 50MB 초과 | Nginx `client_max_body_size 50M`, Spring `max-file-size: 50MB`, `max-request-size: 100MB` |
| AI 문서 생성이 `AI 응답 실패` | `AI_BASE_URL` → ai 컨테이너 → Ollama | 7단원·8단원 확인 (아래 5장) |
| 문서 미리보기 PDF가 안 생긴다 (DOCX·HWP 외 Office 파일) | LibreOffice 변환 | `docker compose logs backend` 에서 `LibreOffice` 검색. 이미지가 옛날 것이면 `up -d --build backend` |
| 컨테이너 재시작 후 업로드 파일 404 | `/app/uploads` 가 컨테이너 안에만 있었다 | EC2는 INSTALL.md 7-6 `docker-compose.override.yml` |

## 5. AI / Ollama

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| EC2 `curl http://127.0.0.1:8888/health` 응답 없음 | `docker compose ps` 의 ai, `docker compose logs ai` | `docker compose up -d --build ai` |
| `/health` 가 `missing-pywin32` | 정상 | 리눅스 컨테이너에는 pywin32가 없다. `/chat` 과 무관 |
| `/chat` 502 `Ollama request failed: ... Connection refused` | EC2 `curl http://127.0.0.1:11434/api/tags` | 실패하면 터널 문제 (6장) |
| `/chat` 502 `model "ang-ai:latest" not found` | 서버 PC `ollama list` | INSTALL.md 6-3 `ollama create` |
| `.env` 에 `OLLAMA_BASE_URL` 을 적은 뒤 AI만 안 된다 | ai 컨테이너는 `host.docker.internal` 을 모른다(host 네트워크, `extra_hosts` 없음) | `.env` 에서 `OLLAMA_BASE_URL` 줄을 지우고 `docker compose up -d` |
| AI 비서만 실패 | 서버 PC `ang-secretary:latest`, EC2 `curl http://172.17.0.1:11434/api/tags` | `ollama create ang-secretary ...`, socat 재시작 |
| 답이 매우 느리다 | 서버 PC 작업 관리자 → GPU/메모리 | qwen3:14b는 메모리를 많이 쓴다. `ollama ps` 로 모델이 올라갔는지 확인. 다른 무거운 프로그램 종료 |
| Modelfile을 고쳤는데 답이 그대로 | `ollama create` 를 다시 했나 | [ai-server-pc.md](ai-server-pc.md) 2-2 |

## 6. SSH 역터널 / socat

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| 터널 로그에 `disconnected (exit 255)` 반복 | 서버 PC에서 `ssh -i C:\ANG\keys\ang-key.pem ubuntu@<EC2공인IP> "echo ok"` | 키 권한, EC2 IP, SG 22 |
| `Warning: remote port forwarding failed for listen port 11434` | EC2에 옛 터널이 포트를 잡고 있다 | EC2 `sudo ss -lntp \| grep -E '11434\|8877'` → `sshd` pid `sudo kill <pid>` |
| EC2 `127.0.0.1:11434` 는 되는데 `172.17.0.1:11434` 는 안 된다 | socat | `sudo systemctl restart ang-ollama-proxy ang-hwp-proxy` |
| socat 서비스가 `failed` (`Cannot assign requested address`) | docker0가 아직 없을 때 시작됨 | `sudo systemctl restart ang-ollama-proxy ang-hwp-proxy` (서비스는 `Restart=always` 라 Docker가 켜지면 다시 붙는다) |
| 게이트웨이가 `172.17.0.1` 이 아니다 | `docker network inspect bridge --format '{{(index .IPAM.Config 0).Gateway}}'` | 두 서비스 파일의 `bind=` 값을 그 IP로 바꾸고 `daemon-reload` → `restart` |
| backend 컨테이너에서 `fetch failed` | `docker compose exec backend node -e "fetch('http://host.docker.internal:11434/api/tags').then(r=>console.log(r.status))"` | socat → 터널 순서로 확인 |
| 서버 PC 재부팅 후 끊김 | 로그인했는가 | 작업 스케줄러는 로그온 시 실행. 서버 PC에 로그인해 둔다 |

## 7. HWP 브릿지

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| `/health` 가 `missing-pywin32` | 실행한 Python | `HwpBridge\.venv\Scripts\python.exe` 로 실행 (작업 스케줄러 경로 확인) |
| HWP 생성·치환·미리보기, DOCX 미리보기가 500. 브릿지 로그에 `RuntimeError: File at path ... does not exist.` | 서버 PC의 `HwpBridge/main.py` 가 예전 버전(`with tempfile.TemporaryDirectory` 안에서 `FileResponse` 반환)인가 | 서버 PC에서 `git pull` → `ANG-HwpBridge` 작업 다시 시작. 자세한 설명: [ai-server-pc.md](ai-server-pc.md) 4-5 |
| 500 `HWP automation failed` | 한글 설치·라이선스, 로그인 세션 | 서버 PC에서 한글을 한 번 직접 실행해 첫 실행 창을 닫는다. 작업은 로그온 세션(Interactive)에서 실행 |
| 500 `Word automation failed` | MS Word 설치 | Word를 한 번 직접 실행해 라이선스·첫 실행 창 처리 |
| 백엔드 로그 `HWP preview skipped because HWP_EDIT_BASE_URL is not configured` | `.env` | `HWP_EDIT_BASE_URL=http://host.docker.internal:8877` 후 `docker compose up -d` |
| 백엔드 로그 `HWP preview bridge failed` | EC2 `curl http://172.17.0.1:8877/health` | 6장 순서로 확인 |

## 8. S3

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| 업로드 시 `AccessDenied` (백엔드 로그 `S3Exception ... 403`) | IAM 정책의 버킷 이름, 리전 | `ang-s3-policy` 의 `<S3버킷이름>` 두 곳, `.env` `S3_BUCKET`, `AWS_REGION=ap-northeast-3` |
| `NoSuchBucket` | 버킷 이름 오타 | `.env` `S3_BUCKET` |
| `The AWS Access Key Id you provided does not exist` | 키 오타·삭제된 키 | IAM에서 키 상태 확인 → 새 키 |
| 전자결재 완료 문서의 **[PDF]** 버튼이 `AccessDenied` XML | `ESignature.jsx` 가 `finalPdfUrl`(S3 주소)을 브라우저에서 바로 연다. 버킷이 비공개라 막힌다 | 둘 중 하나: ① 코드에서 백엔드를 거쳐 내려받게 바꾼다(권장, 버킷 비공개 유지) ② 버킷 정책으로 `e-approval/pdf/*` 만 공개 읽기 허용 (퍼블릭 액세스 차단 설정 중 "버킷 정책" 항목을 풀어야 하며, 주소를 아는 누구나 PDF를 볼 수 있게 된다) |

## 9. 프론트엔드

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| `Port 5500 is already in use` | `ang-frontend` 컨테이너 | `docker stop ang-frontend` 또는 Vite 종료 |
| `npm install` / `npm run build` 에러 | `node -v`, `Frontend` 폴더에서 실행했는가 | Node 22 (`winget install --id OpenJS.NodeJS.22 -e`) |
| 새로고침하면 404 | Nginx `try_files` | 레포의 `nginx.conf` 그대로인지, `up -d --build frontend` |
| 화면 `502 Bad Gateway` | backend 컨테이너 | `docker compose ps`, backend 로그 |
| AI 생성 중 `504` | 240초 초과 | `nginx.conf` 의 `proxy_read_timeout 240s`. 모델 응답 속도 확인 |
| 채팅만 "실시간 채팅 서버에 연결하지 못했습니다" | `<접속주소>:9090/api/ws` 접근 | EC2 SG 9090 열기 (INSTALL.md 1-5), CORS 주소 |
| 코드를 고쳤는데 화면이 그대로 | 이미지 재빌드, 브라우저 캐시 | `up -d --build frontend`, 브라우저 Ctrl+Shift+R |

## 10. EC2 / CI·CD

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| `ssh: connect to host ... port 22: Connection timed out` | SG 22, 인스턴스 상태, IP | 1-5, 1-7 |
| `Permission denied (publickey)` | 사용자 이름·키 | `ubuntu@`, `ang-key.pem` |
| `permission denied while trying to connect to the Docker daemon socket` | `docker` 그룹 | `sudo usermod -aG docker $USER` 후 재접속 |
| 빌드 중 EC2가 멈춘다 / `Killed` | 메모리 | 인스턴스 유형을 키우거나 아래 스왑 추가 |
| `no space left on device` | `df -h`, `docker system df` | `docker image prune -af`, `docker builder prune -f`, EBS 볼륨 늘리기 |
| CD `ssh: handshake failed` / `i/o timeout` | Secrets, SG 22 | `DEPLOY_HOST`, `DEPLOY_USER=ubuntu`, `DEPLOY_KEY`(전체), 22 소스 `0.0.0.0/0` |
| CD `error: pathspec 'dev' did not match` | EC2 클론에 그 브랜치가 없다 | `--single-branch` 로 클론했으면 `git remote set-branches origin '*'` → `git fetch origin` |
| CD 후 `.env` 변경이 반영 안 됨 | `.env` 는 Git에 없다 | EC2에서 직접 수정 후 `docker compose up -d` |

**[실행 위치]** EC2 터미널 · `~` (스왑 4GB 추가)

```bash
sudo fallocate -l 4G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
free -h
```
