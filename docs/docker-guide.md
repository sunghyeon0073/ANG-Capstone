# Docker 가이드

[INSTALL.md](../INSTALL.md) 2단원의 상세판이다. 우리 compose 파일과 Dockerfile을 한 줄씩 설명하고, 운영하면서 자주 쓰는 명령을 모았다.

---

## 1. 개념 더 보기

```text
Dockerfile ──(docker build)──▶ 이미지 ──(docker run / compose up)──▶ 컨테이너
                                  ▲
                    레이어(층)로 쌓임. 바뀐 층부터 다시 만든다
```

| 개념 | 설명 |
|---|---|
| 레이어 캐시 | Dockerfile의 각 줄(`RUN`, `COPY`)이 층 하나다. 어떤 줄의 입력이 바뀌면 **그 줄과 그 아래 줄만** 다시 실행한다. 그래서 잘 안 바뀌는 것(의존성 설치)을 위에, 자주 바뀌는 것(소스 복사)을 아래에 둔다 |
| 빌드 컨텍스트 | `docker build ./Backend` 의 `./Backend` 폴더. 이 폴더 내용이 Docker로 전송되고, `COPY` 는 이 안에서만 복사할 수 있다 |
| `.dockerignore` | 빌드 컨텍스트에서 뺄 파일 목록. 전송 시간과 이미지 크기를 줄인다 |
| 멀티 스테이지 | `FROM` 이 여러 개인 Dockerfile. 앞 단계에서 빌드하고 마지막 단계에는 결과물만 복사한다 |
| BuildKit | Docker의 새 빌드 엔진. `RUN --mount=type=cache` 같은 기능을 쓴다. Docker Desktop과 `docker-buildx-plugin` 에 들어 있다 |
| restart 정책 | `unless-stopped`: Docker가 켜지면 컨테이너도 다시 켠다. 사람이 `stop`/`down` 한 것은 예외 |
| `host.docker.internal` | 컨테이너 안에서 "이 컴퓨터(호스트)"를 가리키는 이름. Docker Desktop은 기본으로 제공하고, 리눅스(EC2)는 compose의 `extra_hosts: host-gateway` 로 만든다 |

## 2. compose 파일 한 줄씩

### 2-1. docker-compose.yml

```yaml
services:
  backend:
    build:
      context: ./Backend          # Backend 폴더를 빌드 컨텍스트로
      dockerfile: Dockerfile
    restart: unless-stopped
    container_name: ang-backend   # 컨테이너 이름 고정 (docker logs ang-backend 등)
    env_file:
      - .env                      # .env 의 모든 값을 컨테이너 환경 변수로 (파일이 없으면 에러)
    ports:
      - "9090:9090"               # 호스트 9090 → 컨테이너 9090
    environment:
      DB_URL: ${DB_URL:?DB_URL is required}            # 값이 없으면 compose 실행 중단
      DB_USERNAME: ${DB_USERNAME:?DB_USERNAME is required}
      DB_PASSWORD: ${DB_PASSWORD:?DB_PASSWORD is required}
      JWT_SECRET: ${JWT_SECRET:?JWT_SECRET is required}
      ADMIN_INIT_PASSWORD: ${ADMIN_INIT_PASSWORD:?ADMIN_INIT_PASSWORD is required}
      CORS_ALLOWED_ORIGIN_PATTERNS: ${CORS_ALLOWED_ORIGIN_PATTERNS:-http://localhost:3000,...}  # 없으면 기본값
      AI_BASE_URL: ${AI_BASE_URL:-http://host.docker.internal:8888}
      HWP_EDIT_BASE_URL: ${HWP_EDIT_BASE_URL:-http://10.30.4.178:8877}
      OLLAMA_BASE_URL: ${OLLAMA_BASE_URL:-http://host.docker.internal:11434}
      OLLAMA_MODEL: ${OLLAMA_MODEL:-ang-ai:latest}
      AWS_ACCESS_KEY_ID: ${AWS_ACCESS_KEY_ID}           # 없으면 빈 값 → 백엔드 시작 실패
      AWS_SECRET_ACCESS_KEY: ${AWS_SECRET_ACCESS_KEY}
      AWS_REGION: ${AWS_REGION}
      S3_BUCKET: ${S3_BUCKET}
    extra_hosts:
      - "host.docker.internal:host-gateway"  # 리눅스에서도 host.docker.internal 사용
  frontend:
    build:
      context: ./Frontend
      dockerfile: Dockerfile
    restart: unless-stopped
    container_name: ang-frontend
    ports:
      - "5500:80"                 # 브라우저 5500 → Nginx 80
    depends_on:
      - backend                   # backend 컨테이너를 먼저 시작
  ai:
    build:
      context: ./AI
      dockerfile: Dockerfile
    restart: unless-stopped
    container_name: ang-ai
    network_mode: host            # 호스트 네트워크 그대로 사용 (ports 불필요)
    environment:
      OLLAMA_MODEL: ${OLLAMA_MODEL:-ang-ai:latest}
      OLLAMA_BASE_URL: ${OLLAMA_BASE_URL:-http://localhost:11434}
```

(위는 설명을 위해 주석을 붙이고 CORS 기본값을 줄인 것이다. 실제 파일은 레포의 `docker-compose.yml`.)

- `${변수:?메시지}` : `.env` 나 환경에 값이 없으면 `required variable 변수 is missing a value: 메시지` 로 멈춘다.
- `${변수:-기본값}` : 값이 없으면 기본값을 쓴다.
- `${변수}` : 값이 없으면 빈 문자열.
- `OLLAMA_BASE_URL` 은 backend와 ai가 **같은 변수 이름**을 쓴다. `.env` 에 적으면 두 컨테이너 모두 그 값이 된다. backend는 `host.docker.internal`, ai는 `localhost` 가 맞으므로 `.env` 에 적지 않는다.
- `env_file: .env` 때문에 `.env` 의 `OLLAMA_SECRETARY_MODEL`, `FILE_UPLOAD_DIR` 처럼 `environment:` 에 없는 값도 backend에 들어간다.

### 2-2. docker-compose.local.yml

```yaml
services:
  db:
    image: mariadb:11.4
    restart: unless-stopped
    container_name: ang-db
    environment:
      MARIADB_DATABASE: ${MARIADB_DATABASE:-ang}           # 처음 시작할 때 만들 DB
      MARIADB_USER: ${DB_USERNAME:-ang}                    # 처음 시작할 때 만들 사용자
      MARIADB_PASSWORD: ${DB_PASSWORD:-ang_local_password}
      MARIADB_ROOT_PASSWORD: ${MARIADB_ROOT_PASSWORD:-ang_root_password}
    ports:
      - "${DB_PORT:-3306}:3306"
    volumes:
      - ang-db-data:/var/lib/mysql                         # DB 파일을 볼륨에 보관
    healthcheck:                                           # 접속 가능해지면 healthy
      test: ["CMD", "mariadb-admin", "ping", "-h", "localhost", "-uroot", "-p${MARIADB_ROOT_PASSWORD:-ang_root_password}"]
      interval: 5s
      timeout: 5s
      retries: 20

  backend:
    depends_on:
      db:
        condition: service_healthy                         # db가 healthy 가 된 뒤 backend 시작

volumes:
  ang-db-data:
```

- 두 파일을 `-f` 로 함께 주면 같은 서비스(`backend`)의 설정이 **합쳐진다**. 로컬에서는 backend에 `depends_on: db` 가 더해진다.
- `MARIADB_*` 값은 **볼륨이 비어 있을 때(처음 시작할 때)만** 적용된다. 나중에 `.env` 의 비밀번호를 바꿔도 DB 안의 비밀번호는 그대로다. 바꾸려면 [troubleshooting.md](troubleshooting.md) "DB 비밀번호를 바꿨더니 접속 실패".
- 볼륨 실제 이름은 `<프로젝트폴더이름>_ang-db-data` 다. `C:\ANG\ANG-Capstone` 이면 `ang-capstone_ang-db-data`.

### 2-3. docker-compose.override.yml (EC2에서 직접 만드는 파일)

```yaml
services:
  backend:
    volumes:
      - ./uploads:/app/uploads    # EC2의 ~/ANG-Capstone/uploads ↔ 컨테이너 /app/uploads
```

- `docker compose` 를 `-f` 없이 실행하면 `docker-compose.yml` 과 `docker-compose.override.yml` 을 **자동으로** 함께 읽는다.
- 백엔드 이미지의 작업 폴더가 `/app` 이고(`WORKDIR /app`), `FileService.java` 의 기본 업로드 폴더가 `uploads` 이므로 실제 위치는 `/app/uploads` 다.

## 3. Dockerfile 한 줄씩

### 3-1. Backend/Dockerfile

| 줄 | 하는 일 |
|---|---|
| `FROM eclipse-temurin:21-jdk-jammy AS build` | 1단계: JDK 21(Ubuntu 22.04)로 빌드 환경 |
| `COPY gradlew`, `COPY gradle`, `COPY build.gradle.kts settings.gradle.kts` | 의존성 정의 파일만 먼저 복사 |
| `RUN chmod +x gradlew` | 실행 권한 (`.gitattributes` 가 `gradlew` 를 LF 줄바꿈으로 고정해서 리눅스에서 실행된다) |
| `RUN --mount=type=cache,target=/root/.gradle ./gradlew dependencies ... \|\| return 0` | 라이브러리를 미리 내려받아 캐시. 실패해도 빌드를 계속한다 |
| `COPY src src` | 소스 복사. 소스만 바뀌면 여기부터 다시 실행 |
| `RUN --mount=type=cache,... ./gradlew --no-daemon bootJar -x test` | 실행용 jar 생성 (Gradle 8.11.1, `gradle-wrapper.properties`) |
| `FROM eclipse-temurin:21-jre-jammy` | 2단계: 실행만 하는 JRE |
| `RUN apt-get ... nodejs libreoffice fonts-... && npm install -g kordoc pdfjs-dist && apt-get purge ...` | Node 22(nodesource), LibreOffice, 폰트, kordoc 설치 후 설치용 도구(curl, gnupg)와 apt 목록을 지워 크기를 줄인다 |
| `COPY --from=build /workspace/build/libs/*.jar app.jar` | 1단계의 jar만 가져온다 |
| `EXPOSE 9090` / `ENTRYPOINT ["java","-jar","/app/app.jar"]` | 9090 포트, 실행 명령 |

LibreOffice·폰트·kordoc·Node를 넣는 이유는 [INSTALL.md 2-5](../INSTALL.md) 표에 코드 위치와 함께 있다.

### 3-2. Frontend/Dockerfile

| 줄 | 하는 일 |
|---|---|
| `FROM node:22.19.0 AS builder` | 1단계: Node 22.19.0 |
| `COPY package*.json ./` → `RUN npm install` | 의존성 설치 (package.json이 안 바뀌면 캐시) |
| `COPY . .` → `RUN npm run build` | 소스 복사 후 `vite build` → `/app/dist` |
| `FROM nginx:stable-alpine` | 2단계: 가벼운 Nginx |
| `COPY --from=builder /app/dist /usr/share/nginx/html` | 빌드 결과를 Nginx 웹 폴더로 |
| `COPY nginx.conf /etc/nginx/conf.d/default.conf` | 우리 Nginx 설정 |

`Frontend/.dockerignore` (`node_modules`, `dist`) 덕분에 `COPY . .` 가 내 PC의 `node_modules` 를 덮어쓰지 않는다. 이 PC에서 확인한 빌드 컨텍스트 전송 크기는 약 8.5MB 다.

### 3-3. AI/Dockerfile

| 줄 | 하는 일 |
|---|---|
| `FROM nikolaik/python-nodejs:python3.12-nodejs22-slim` | Python 3.12 + Node 22 |
| `RUN npm install kordoc pdfjs-dist` | npm 패키지 설치 (`AI/main.py` 에서는 호출하지 않음) |
| `COPY requirements.txt ./` → `RUN pip install --no-cache-dir -r requirements.txt` | fastapi 0.115.12, uvicorn 0.34.3, ollama, python-dotenv, pydantic, python-multipart |
| `COPY . .` | `main.py`, `Modelfile` 등 (`.venv`, `__pycache__` 는 `.dockerignore` 로 제외) |
| `CMD ["uvicorn","main:app","--host","0.0.0.0","--port","8888"]` | 8888 포트로 실행 |

## 4. 운영 명령 모음

로컬은 `docker compose -f docker-compose.yml -f docker-compose.local.yml`, EC2는 `docker compose` 로 시작한다. 아래 예는 EC2 기준이다.

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
# 상태 / 자원 사용량
docker compose ps
docker stats --no-stream

# 로그
docker compose logs -f backend               # 실시간 (Ctrl+C)
docker compose logs --tail=200 backend ai    # 여러 개, 마지막 200줄
docker compose logs --since=10m backend      # 최근 10분

# 컨테이너 안에 들어가기
docker compose exec backend sh               # 나올 때 exit
docker compose exec backend ls -la /app/uploads

# 다시 시작 / 다시 만들기
docker compose restart backend               # 같은 컨테이너 재시작 (.env 변경은 반영 안 됨)
docker compose up -d backend                 # .env 변경 반영 (컨테이너 새로 만듦)
docker compose up -d --build backend         # 이미지 다시 빌드 + 새로 만듦
docker compose build --no-cache backend      # 캐시 없이 처음부터 빌드

# 디스크 정리
docker system df                             # 이미지·컨테이너·볼륨·빌드캐시 용량
docker image prune -f                        # 이름 없는(옛) 이미지 삭제
docker builder prune -f                      # 빌드 캐시 삭제 (다음 빌드가 느려짐)
```

**로컬 DB를 처음부터 다시 만들기** (모든 로컬 DB 데이터 삭제)

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml down -v
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d db
```

그다음 INSTALL.md 3-3 `ang_init.sql` 실행부터 다시 한다.

## 5. scripts/dev-up-with-hwp.ps1 (개발용)

HWP 브릿지와 compose를 한 번에 올리는 개발용 스크립트다. 하는 일(코드 그대로):

1. `HwpBridge\.venv` 가 없으면 `python -m venv .venv` 로 만들고 `requirements.txt` 설치
2. 8877 포트가 비어 있으면 `.venv\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8877` 을 숨김 창으로 실행
3. `$env:HWP_EDIT_BASE_URL = "http://host.docker.internal:8877"` 설정
4. `docker compose up -d --build` (**`docker-compose.local.yml` 없이** 실행하므로 `db` 서비스가 없다. `.env` 의 `DB_URL` 이 이미 떠 있는 DB를 가리켜야 한다)

한컴오피스 한글이 설치된 Windows PC에서만 HWP 기능이 동작한다.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
.\scripts\dev-up-with-hwp.ps1
```
