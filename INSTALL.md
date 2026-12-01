# ANG 설치 및 실행 매뉴얼

이 문서만 보고 **위에서부터 순서대로 명령을 복사해서 붙여넣으면** ANG가 실행되도록 만들었다.
기준 코드는 `dev-server` 브랜치다. 더 자세한 설명은 `docs/` 아래 문서에 있다.

| 문서 | 내용 |
|---|---|
| **INSTALL.md** (이 문서) | 0~9단원 + 부록. 처음부터 끝까지 따라 하는 순서 |
| [docs/aws-setup.md](docs/aws-setup.md) | AWS 화면별 상세 설명, 비용, 삭제 순서 |
| [docs/docker-guide.md](docs/docker-guide.md) | Docker 개념, compose 파일·Dockerfile 한 줄씩 설명, 정리 명령 |
| [docs/ai-server-pc.md](docs/ai-server-pc.md) | AI 서버 PC 상세 (모델, AI 서버 API, HWP 브릿지 API, 작업 스케줄러 관리) |
| [docs/troubleshooting.md](docs/troubleshooting.md) | 증상별 문제 해결 전체 표 |

---

## 0. 시작하기

### 이 단원에서 하는 것
ANG가 어떻게 생겼는지 보고, 전체 순서와 준비물을 확인한 뒤 소스를 내려받는다.

### 0-1. 시스템 구성도

![ANG 시스템 구성도](docs/images/architecture.svg)

| 구성 요소 | 어디서 실행 | 기술 | 포트 |
|---|---|---|---|
| 프론트엔드 | EC2 (Docker) | React 19 + Vite 8, Nginx | 5500 (컨테이너 안 80) |
| 백엔드 | EC2 (Docker) | Spring Boot 3.4, Java 21 | 9090 (`/api`) |
| AI 서버 | EC2 (Docker, host 네트워크) | Python 3.12, FastAPI | 8888 |
| LLM | 학교 AI 서버 PC | **Qwen3 + Ollama** (`ang-ai` = qwen3:14b, `ang-secretary` = qwen3:8b) | 11434 |
| HWP 브릿지 | 학교 AI 서버 PC | Python FastAPI + 한컴오피스 한글·MS Word 자동화(pywin32) | 8877 |
| DB | AWS RDS (로컬은 Docker) | MariaDB (로컬 이미지 11.4) | 3306 |
| 파일 저장소 | AWS S3 | 오사카 리전 `ap-northeast-3` | - |
| 자동 배포 | GitHub Actions | `ci.yml`, `cd.yml` | - |

- 브라우저는 `5500`(Nginx)으로 들어오고, Nginx가 `/api/` 요청을 백엔드(`backend:9090`)로 넘긴다.
- 채팅(SockJS)은 `Frontend/src/components/pages/Chat.jsx` 가 **`<접속주소>:9090/api/ws` 로 바로** 연결한다. 그래서 EC2에서 9090 포트도 열어야 한다.
- AI 서버 PC는 학교 안에 있어서 밖에서 들어올 수 없다. 그래서 서버 PC가 EC2로 **SSH 역터널**을 연다(8단원).

### 0-2. 전체 순서

| 단원 | 하는 일 | 작업하는 곳 |
|---|---|---|
| 0 | 준비물 확인, 소스 내려받기 | 내 Windows PC |
| 1 | AWS: S3, IAM, VPC, 보안 그룹, EC2, 탄력적 IP, RDS, 비용 알림 | 웹 브라우저(AWS 콘솔) |
| 2 | WSL + Docker Desktop 설치, Docker 이해 | 내 Windows PC |
| 3 | 로컬 DB(MariaDB) 실행, `db/ang_init.sql` 실행, 백업 | 내 Windows PC (+ EC2) |
| 4 | 백엔드 `.env` 작성, 실행, 로그인 API 확인 | 내 Windows PC |
| 5 | 프론트엔드 실행 (Vite → Nginx) | 내 Windows PC |
| 6 | AI 서버 PC: Ollama 모델 2개, AI 서버 시험, HWP 브릿지 | 학교 AI 서버 PC |
| 7 | EC2 배포, GitHub Actions 자동 배포 | EC2 |
| 8 | SSH 역터널 (서버 PC ↔ EC2) | 학교 AI 서버 PC + EC2 |
| 9 | 문제 해결 | - |

### 0-3. 준비물

| 준비물 | 설명 |
|---|---|
| AWS 계정 + 결제 카드 | 1단원. EC2, RDS, 탄력적 IP는 켜 두는 동안 요금이 나간다 |
| GitHub 계정 | 레포 `sunghyeon0073/ANG-Capstone` 읽기 권한. 7단원 자동 배포는 레포 Settings 권한이 필요 |
| 내 Windows PC | Windows 10/11 64비트, 개발·시험용 (2~5단원) |
| 학교 AI 서버 PC | Windows, **한컴오피스 한글**과 **MS Word** 설치, 모델 파일 qwen3:14b(약 9GB)·qwen3:8b(약 5GB)를 받을 저장 공간 |

### 0-4. 이 문서 읽는 법

- 모든 명령 블록 위에 **[실행 위치]** 가 있다. 그 프로그램, 그 폴더에서 실행한다.
  - `Windows PowerShell` : 시작 메뉴 → "PowerShell" 검색 → 실행. "관리자"라고 적혀 있으면 마우스 오른쪽 → **관리자 권한으로 실행**
  - `EC2 터미널` : 7단원에서 SSH로 접속한 Linux 화면
- `<EC2공인IP>`, `<DB비밀번호>` 처럼 **꺾쇠 안의 한글은 내 값으로 바꾼다.** 꺾쇠 `< >` 도 지운다.
- 설치 경로는 **`C:\ANG\ANG-Capstone`** 으로 통일한다.
- 각 단계 끝의 **✅ 성공 확인** 이 나오지 않으면 다음으로 가지 말고 **❌ 안 되면** 을 본다.

### 0-5. PowerShell 기본 설정 (PC마다 한 번)

PowerShell은 처음에 스크립트 실행이 막혀 있다. 그러면 `npm`, Python 가상환경(`Activate.ps1`)이 실행되지 않는다.

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force
Get-ExecutionPolicy -Scope CurrentUser
```

✅ 성공 확인: `RemoteSigned` 가 출력된다.

### 0-6. Git 설치와 소스 내려받기(클론)

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
winget install --id Git.Git -e --accept-source-agreements --accept-package-agreements
```

설치가 끝나면 **PowerShell 창을 닫고 새로 연다.** (새 창이어야 `git` 명령을 찾는다)

**[실행 위치]** Windows PowerShell(새 창) · 아무 폴더

```powershell
git --version
New-Item -ItemType Directory -Force C:\ANG | Out-Null
Set-Location C:\ANG
git clone -b dev-server https://github.com/sunghyeon0073/ANG-Capstone.git
Set-Location C:\ANG\ANG-Capstone
git branch --show-current
Get-ChildItem -Name
```

✅ 성공 확인: `dev-server` 가 출력되고, 목록에 `AI`, `Backend`, `Frontend`, `HwpBridge`, `db`, `docker-compose.yml`, `docker-compose.local.yml`, `.env.example` 이 보인다.

❌ 안 되면

- `git : 'git' 용어가 ... 인식되지 않습니다` → PowerShell 창을 새로 연다.
- `destination path 'ANG-Capstone' already exists` → 이미 받아 둔 것이다. `Set-Location C:\ANG\ANG-Capstone` 후 `git pull` 한다.

### 0-7. AI에게 질문하는 법

막히면 ChatGPT·Claude 같은 AI에게 물어봐도 된다. 아래 틀을 복사해서 채우면 답이 정확해진다.

```text
[상황] ANG 프로젝트(Spring Boot + React + Docker Compose, AWS EC2/RDS/S3)를 설치하고 있다.
[단원] INSTALL.md 4단원 백엔드 실행
[실행 위치] Windows PowerShell · C:\ANG\ANG-Capstone
[실행한 명령]
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d --build db backend
[나온 결과(에러 전문)]
(여기에 에러 메시지를 처음부터 끝까지 붙여넣기)
[이미 해 본 것]
(예: Docker Desktop 재시작, .env 다시 확인)
[질문] 원인과 해결 방법을 PowerShell 명령으로 알려줘.
```

- 에러는 **잘라내지 말고 전부** 붙여넣는다. 로그는 `docker compose logs --tail=100 backend` 처럼 뽑는다.
- **비밀번호, AWS 키, `.env` 내용, `.pem` 키 파일은 절대 붙여넣지 않는다.** 필요하면 `<DB비밀번호>` 처럼 가린다.
- AI가 알려준 명령은 무엇을 하는지 설명을 듣고 실행한다. 특히 `down -v`, `rm`, `Remove-Item`, `git reset --hard` 는 데이터가 지워진다.

➡️ 다음: 1단원 AWS 세팅

---

## 1. AWS 세팅

### 이 단원에서 하는 것
AWS 콘솔에서 **리전 → S3 → IAM → VPC → 보안 그룹 2개 → EC2 → 탄력적 IP → RDS → 비용 알림** 순서로 만든다.
화면 하나하나의 설명은 [docs/aws-setup.md](docs/aws-setup.md) 에 있다.

### 준비물
- AWS 계정(루트 계정으로 로그인), 결제 카드 등록 완료
- 메모장: 만들면서 나오는 값(버킷 이름, 액세스 키, EC2 공인 IP, RDS 엔드포인트)을 적어 둔다

### 1-1. 리전 선택

1. https://console.aws.amazon.com 로그인
2. 화면 오른쪽 위 리전 메뉴 → **아시아 태평양(오사카) ap-northeast-3** 선택

✅ 성공 확인: 오른쪽 위에 `오사카` 가 보인다. **이후 모든 작업은 오사카에서 한다.** (코드 기본값: `application.yml` 의 `AWS_REGION:ap-northeast-3`)

### 1-2. S3 버킷

콘솔 위 검색창 → **S3** → **버킷 만들기**

| 항목 | 입력값 |
|---|---|
| AWS 리전 | 아시아 태평양(오사카) ap-northeast-3 |
| 버킷 유형 | 범용 |
| 버킷 이름 | `<S3버킷이름>` (전 세계에서 유일, 소문자·숫자·하이픈. 예: `ang-files-<학번>-2026`) |
| 객체 소유권 | ACL 비활성화됨(권장) |
| 이 버킷의 퍼블릭 액세스 차단 설정 | **모든 퍼블릭 액세스 차단** 체크 (기본값) |
| 버킷 버전 관리 | 비활성화 |
| 기본 암호화 | Amazon S3 관리형 키(SSE-S3) |

**버킷 만들기** 클릭.

✅ 성공 확인: S3 버킷 목록에 `<S3버킷이름>` 이 보이고 리전이 `ap-northeast-3` 이다.

### 1-3. IAM 정책 · 사용자 · 액세스 키

백엔드는 `S3Config.java` 에서 `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` 를 그대로 써서 S3에 접속한다(`StaticCredentialsProvider`). 그래서 **S3 전용 IAM 사용자의 액세스 키**가 필요하다.
코드가 쓰는 S3 동작은 `putObject`, `getObject`, `deleteObject` 이다.

**① 정책 만들기**: 콘솔 검색창 → **IAM** → 왼쪽 **정책** → **정책 생성** → **JSON** 탭 → 아래 내용으로 바꾼다. (`<S3버킷이름>` 두 곳을 바꾼다)

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:ListBucket"],
      "Resource": "arn:aws:s3:::<S3버킷이름>"
    },
    {
      "Effect": "Allow",
      "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"],
      "Resource": "arn:aws:s3:::<S3버킷이름>/*"
    }
  ]
}
```

| 항목 | 입력값 |
|---|---|
| 정책 이름 | `ang-s3-policy` |

**② 사용자 만들기**: IAM → **사용자** → **사용자 생성**

| 항목 | 입력값 |
|---|---|
| 사용자 이름 | `ang-s3-user` |
| AWS Management Console에 대한 사용자 액세스 권한 제공 | 체크하지 않음 |
| 권한 옵션 | **직접 정책 연결** → `ang-s3-policy` 체크 |

**③ 액세스 키 만들기**: 사용자 `ang-s3-user` 클릭 → **보안 자격 증명** 탭 → **액세스 키 만들기**

| 항목 | 입력값 |
|---|---|
| 사용 사례 | AWS 외부에서 실행되는 애플리케이션 |
| 설명 태그 | `ang-backend` |

**.csv 파일 다운로드** 를 눌러 저장한다. 비밀 액세스 키는 **이 화면에서만** 볼 수 있다.

✅ 성공 확인: `액세스 키 ID`(`AKIA...` 로 시작)와 `비밀 액세스 키` 를 메모했다. → 4단원 `.env` 의 `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`

❌ 안 되면: 비밀 키를 잃어버렸으면 그 키를 **비활성화 → 삭제** 하고 새로 만든다.

### 1-4. VPC

콘솔 검색창 → **VPC** → **VPC 생성** → **VPC 등** 선택

| 항목 | 입력값 |
|---|---|
| 이름 태그 자동 생성 | 자동 생성 체크, `ang` |
| IPv4 CIDR 블록 | `10.0.0.0/16` |
| IPv6 CIDR 블록 | 없음 |
| 테넌시 | 기본값 |
| 가용 영역(AZ) 수 | 2 |
| 퍼블릭 서브넷 수 | 2 |
| 프라이빗 서브넷 수 | 2 |
| NAT 게이트웨이 | 없음 |
| VPC 엔드포인트 | 없음 |
| DNS 호스트 이름 활성화 / DNS 확인 활성화 | 둘 다 체크 |

**VPC 생성** 클릭.

✅ 성공 확인: `ang-vpc` 와 서브넷 4개(`ang-subnet-public1-...`, `public2`, `private1`, `private2`)가 만들어진다. EC2는 퍼블릭, RDS는 프라이빗 서브넷에 둔다.

### 1-5. 보안 그룹 2개

VPC 화면 왼쪽 **보안 그룹** → **보안 그룹 생성**. 두 번 만든다. **VPC는 둘 다 `ang-vpc`** 를 고른다.

**① `ang-ec2-sg` (EC2용)**

| 유형 | 포트 | 소스 | 이유 |
|---|---|---|---|
| SSH | 22 | 0.0.0.0/0 | SSH 접속, 서버 PC 역터널, GitHub Actions 배포(`cd.yml` 은 GitHub 서버에서 SSH로 접속) |
| 사용자 지정 TCP | 5500 | 0.0.0.0/0 | 웹 화면 (Nginx) |
| 사용자 지정 TCP | 9090 | 0.0.0.0/0 | 채팅 SockJS 직접 연결 (`Chat.jsx`) |

- 자동 배포(7-8)를 쓰지 않으면 22번 소스를 **내 IP** 와 **학교 IP** 로 좁혀도 된다.
- 8888, 8877, 11434, 3306 은 **열지 않는다.**

**② `ang-rds-sg` (RDS용)**

| 유형 | 포트 | 소스 |
|---|---|---|
| MYSQL/Aurora | 3306 | 사용자 지정 → `ang-ec2-sg` 선택 |

✅ 성공 확인: 보안 그룹 목록에 `ang-ec2-sg`, `ang-rds-sg` 가 있고 VPC가 `ang-vpc` 이다.

### 1-6. EC2

콘솔 검색창 → **EC2** → **인스턴스 시작**

| 항목 | 입력값 |
|---|---|
| 이름 | `ang-ec2` |
| AMI | **Ubuntu Server 24.04 LTS**, 64비트(x86) |
| 인스턴스 유형 | `t3.large` (2 vCPU, 8GiB) 권장. EC2 안에서 백엔드·AI 이미지를 빌드한다 |
| 키 페어 | **새 키 페어 생성** → 이름 `ang-key`, RSA, `.pem` → 다운로드 |
| 네트워크 설정 → 편집 | VPC `ang-vpc`, 서브넷 **public1**, 퍼블릭 IP 자동 할당 **활성화** |
| 방화벽(보안 그룹) | 기존 보안 그룹 선택 → `ang-ec2-sg` |
| 스토리지 | 50 GiB, gp3 (이미지 크기: backend 약 3.4GB, ai 약 2.5GB + 빌드 캐시) |

**인스턴스 시작** 클릭. 받은 `ang-key.pem` 은 내 PC의 `C:\ANG\keys\` 폴더로 옮긴다.

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
New-Item -ItemType Directory -Force C:\ANG\keys | Out-Null
Move-Item "$env:USERPROFILE\Downloads\ang-key.pem" C:\ANG\keys\ang-key.pem
icacls C:\ANG\keys\ang-key.pem /inheritance:r
icacls C:\ANG\keys\ang-key.pem /grant:r "${env:USERNAME}:R"
icacls C:\ANG\keys\ang-key.pem
```

✅ 성공 확인: 인스턴스 상태가 `실행 중`, 상태 검사 `2/2 검사 통과`. `icacls` 결과에 내 사용자 이름만 `(R)` 로 보인다.

❌ 안 되면: `.pem` 이 다운로드 폴더에 없으면 브라우저 다운로드 목록에서 위치를 확인해 `Move-Item` 의 앞 경로를 바꾼다.

### 1-7. 탄력적 IP

EC2를 껐다 켜면 공인 IP가 바뀐다. 고정 IP를 붙인다.

EC2 왼쪽 **탄력적 IP** → **탄력적 IP 주소 할당** → **할당** → 만들어진 IP 선택 → **작업 → 탄력적 IP 주소 연결** → 인스턴스 `ang-ec2` → **연결**

✅ 성공 확인: `ang-ec2` 의 **퍼블릭 IPv4 주소**가 탄력적 IP와 같다. 이 값이 앞으로의 **`<EC2공인IP>`** 다.

### 1-8. RDS (MariaDB)

**① DB 서브넷 그룹**: 콘솔 검색창 → **RDS** → 왼쪽 **서브넷 그룹** → **DB 서브넷 그룹 생성**

| 항목 | 입력값 |
|---|---|
| 이름 / 설명 | `ang-db-subnet-group` / `ang private subnets` |
| VPC | `ang-vpc` |
| 가용 영역 | 오사카 AZ 2개 모두 |
| 서브넷 | 두 AZ의 **private** 서브넷 2개 (`10.0.128.0/20`, `10.0.144.0/20` 처럼 VPC 화면에서 이름이 private 인 것) |

**② 데이터베이스 생성**: RDS → **데이터베이스** → **데이터베이스 생성**

| 항목 | 입력값 |
|---|---|
| 생성 방식 | 표준 생성 |
| 엔진 | **MariaDB**, 버전 11.4.x (로컬 Docker 이미지 `mariadb:11.4` 와 맞춤) |
| 템플릿 | 프리 티어 (없으면 개발/테스트) |
| DB 인스턴스 식별자 | `ang-rds` |
| 마스터 사용자 이름 | `angadmin` |
| 자격 증명 관리 | 자체 관리 |
| 마스터 암호 | `<DB비밀번호>` (영문+숫자만 쓰면 명령에 넣을 때 편하다) |
| 인스턴스 구성 | 버스터블 클래스 `db.t3.micro` 또는 `db.t4g.micro` |
| 스토리지 | gp3, 20 GiB |
| 컴퓨팅 리소스 | EC2 컴퓨팅 리소스에 연결 안 함 |
| VPC / DB 서브넷 그룹 | `ang-vpc` / `ang-db-subnet-group` |
| 퍼블릭 액세스 | **아니요** |
| VPC 보안 그룹 | 기존 항목 선택 → `ang-rds-sg` (`default` 는 X로 뺀다) |
| 데이터베이스 포트 | 3306 |
| 추가 구성 → 초기 데이터베이스 이름 | **비워 둔다** (`db/ang_init.sql` 이 `ang` DB를 utf8mb4로 만든다) |
| 자동 백업 | 활성화 (보존 기간 기본값) |

**데이터베이스 생성** 클릭. 만들어지는 데 몇 분 걸린다.

✅ 성공 확인: 상태가 `사용 가능`. `ang-rds` 클릭 → **연결 및 보안** 의 **엔드포인트**(`ang-rds.xxxxxxxx.ap-northeast-3.rds.amazonaws.com`)를 메모한다. → **`<RDS엔드포인트>`**

DB 안에 테이블을 만드는 일(`ang_init.sql` 실행)은 EC2에서 한다(3-6, 7-5). RDS는 퍼블릭 액세스를 껐기 때문에 내 PC에서는 바로 접속할 수 없다.

### 1-9. 비용 알림

오른쪽 위 계정 이름 → **결제 및 비용 관리** → 왼쪽 **예산(Budgets)** → **예산 생성**

| 항목 | 입력값 |
|---|---|
| 예산 설정 | 템플릿 사용(단순) |
| 템플릿 | 월별 비용 예산 |
| 예산 이름 | `ang-monthly` |
| 예산 금액 | 팀이 정한 금액 (예: 30 USD) |
| 이메일 수신자 | 팀 대표 이메일 |

✅ 성공 확인: 예산 목록에 `ang-monthly` 가 보인다.

- 탄력적 IP를 포함한 **퍼블릭 IPv4 주소**는 시간당 요금이 붙는다. 프로젝트가 끝나면 [docs/aws-setup.md](docs/aws-setup.md) 의 **삭제 순서**대로 지운다.

### 1-10. 우리 프로젝트 실제 설정값

코드에 적혀 있는 값만 적었다. 코드에 없는 값은 **확인 필요** 로 두었고, AWS 콘솔이나 팀원에게 확인해서 채운다.

| 항목 | 값 | 근거 |
|---|---|---|
| 리전 | `ap-northeast-3` (오사카) | `Backend/src/main/resources/application.yml` (`AWS_REGION` 기본값), `S3Config.java` 기본값 |
| S3 버킷 이름 | `ang-s3-bucket-418295679042-ap-northeast-3-an` | `application.yml` (`S3_BUCKET` 기본값) |
| DB 이름 | `ang` | `db/ang_init.sql`, `docker-compose.local.yml` |
| 로컬 DB 사용자 기본값 | `ang` | `docker-compose.local.yml` (`DB_USERNAME:-ang`) |
| CORS 기본값에 들어 있는 EC2 주소 | `http://56.155.135.33:5500`, `http://15.168.156.224:5500` | `docker-compose.yml` (`CORS_ALLOWED_ORIGIN_PATTERNS` 기본값) |
| HWP 브릿지 기본 주소 | `http://10.30.4.178:8877` | `docker-compose.yml` (`HWP_EDIT_BASE_URL` 기본값) |
| Ollama 모델 | `ang-ai:latest`, `ang-secretary:latest` | `docker-compose.yml`, `application.yml` |
| 자동 배포 브랜치 | `dev`, `dev-server` | `.github/workflows/cd.yml` |
| 현재 탄력적 IP | 확인 필요 | 위 CORS 주소 중 무엇인지 콘솔에서 확인 |
| RDS 엔드포인트 / 마스터 사용자 | 확인 필요 | 코드에 없음 (`.env` 로만 들어감) |
| EC2 인스턴스 유형 / 디스크 | 확인 필요 | 코드에 없음 |
| GitHub Secrets 값 (`DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_KEY`, `DEPLOY_PATH`) | 확인 필요 | 이름만 `cd.yml` 에 있음 |

❌ 안 되면 (1단원 전체)

- 만든 자원이 안 보인다 → 오른쪽 위 리전이 **오사카**인지 본다.
- RDS 생성 화면에서 서브넷 그룹이 안 보인다 → VPC를 `ang-vpc` 로 먼저 고른다.

➡️ 다음: 2단원 Docker

---

## 2. Docker

### 이 단원에서 하는 것
내 PC에 WSL과 Docker Desktop을 설치하고, 우리 compose 파일 3종과 Docker 이미지 3개가 어떻게 만들어지는지 이해한다.
더 자세한 설명은 [docs/docker-guide.md](docs/docker-guide.md) 에 있다.

### 준비물
- 0단원에서 받은 소스 `C:\ANG\ANG-Capstone`
- 관리자 권한 PowerShell

### 2-1. WSL 설치

**[실행 위치]** Windows PowerShell (관리자) · 아무 폴더

```powershell
wsl --install
```

설치가 끝나면 **PC를 재부팅**한다. 재부팅 후 Ubuntu 창이 뜨면 사용자 이름·비밀번호를 정한다(아무거나 기억할 수 있는 값).

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
wsl --status
wsl --update
```

✅ 성공 확인: `wsl --status` 에 `기본 버전: 2` 가 보인다.

### 2-2. Docker Desktop 설치

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
winget install --id Docker.DockerDesktop -e --accept-source-agreements --accept-package-agreements
```

1. 설치 후 시작 메뉴에서 **Docker Desktop** 실행 → 약관 동의(Accept)
2. 톱니바퀴(Settings) → **General**
    - **Use the WSL 2 based engine** 체크
    - **Start Docker Desktop when you sign in to your computer** 체크 (재부팅해도 자동 실행)
3. 왼쪽 아래가 초록색 **Engine running** 이 될 때까지 기다린다.

**[실행 위치]** Windows PowerShell(새 창) · 아무 폴더

```powershell
docker version
docker compose version
docker run --rm hello-world
```

✅ 성공 확인: `docker version` 에 `Client` 와 `Server` 가 둘 다 나오고, 마지막에 `Hello from Docker!` 가 보인다.

❌ 안 되면

- `failed to connect to the docker API` → Docker Desktop이 아직 켜지는 중이다. Engine running 이 될 때까지 기다린다.
- `WSL 2 installation is incomplete` → 2-1의 `wsl --update` 를 다시 하고 재부팅한다.
- BIOS 가상화가 꺼져 있다는 메시지 → 작업 관리자 → 성능 → CPU → `가상화: 사용` 인지 확인한다. 꺼져 있으면 BIOS에서 켠다.

### 2-3. Docker 기본 개념

| 말 | 뜻 | 우리 프로젝트 예 |
|---|---|---|
| 이미지(image) | 프로그램과 실행 환경을 통째로 묶은 **설치 파일** | `ang-capstone-backend` |
| 컨테이너(container) | 이미지를 **실행한 것** | `ang-backend` |
| Dockerfile | 이미지를 만드는 **조리법** | `Backend/Dockerfile` |
| Docker Compose | 컨테이너 여러 개를 한 번에 켜고 끄는 **설정 파일** | `docker-compose.yml` |
| 포트 연결 `A:B` | 내 PC의 A번 포트 → 컨테이너의 B번 포트 | `5500:80` |
| 볼륨(volume) | 컨테이너를 지워도 남는 **저장 공간** | `ang-db-data` (DB 데이터) |
| 네트워크 | 같은 compose 안의 컨테이너는 **서비스 이름**으로 서로 부른다 | Nginx → `http://backend:9090` |

### 2-4. 우리 compose 파일 3종

| 파일 | 어디서 | 들어 있는 것 |
|---|---|---|
| `docker-compose.yml` | 로컬·EC2 공통 (Git에 있음) | `backend`, `frontend`, `ai` 3개 |
| `docker-compose.local.yml` | 로컬 PC만 (Git에 있음) | `db`(MariaDB 11.4) 추가, backend가 db가 준비된 뒤 켜지게 함 |
| `docker-compose.override.yml` | EC2만 (7-6에서 직접 만듦, Git에 없음) | backend의 `/app/uploads` 를 EC2 폴더에 연결 |

```text
로컬 PC  : docker compose -f docker-compose.yml -f docker-compose.local.yml ...
EC2     : docker compose ...      ← docker-compose.override.yml 이 있으면 자동으로 함께 읽는다
```

`docker-compose.yml` 의 중요한 부분:

| 설정 | 뜻 |
|---|---|
| `env_file: .env` | backend 컨테이너에 `.env` 의 모든 값을 넣는다. **`.env` 파일이 없으면 compose가 실행되지 않는다** |
| `DB_URL: ${DB_URL:?DB_URL is required}` | `.env` 에 값이 없으면 `required variable DB_URL is missing a value: DB_URL is required` 를 띄우고 멈춘다. `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET`, `ADMIN_INIT_PASSWORD` 도 같다 |
| `extra_hosts: host.docker.internal:host-gateway` | backend 컨테이너 안에서 `host.docker.internal` = 이 컴퓨터(호스트) |
| frontend `ports: "5500:80"` | 브라우저 5500 → Nginx 80 |
| ai `network_mode: host` | ai 컨테이너는 호스트의 네트워크를 그대로 쓴다 (2-5 ③) |

### 2-5. 우리 Docker 이미지 3개

#### ① Backend/Dockerfile

```dockerfile
FROM eclipse-temurin:21-jdk-jammy AS build

WORKDIR /workspace

# 1. 의존성 파일만 먼저 복사
COPY gradlew gradlew
COPY gradle gradle
COPY build.gradle.kts settings.gradle.kts ./

# 2. gradlew 실행 권한 부여 및 의존성 다운로드 (캐싱됨)
RUN chmod +x gradlew
RUN --mount=type=cache,target=/root/.gradle ./gradlew dependencies --no-daemon || return 0

# 3. 실제 소스 코드 복사
COPY src src

# 4. 애플리케이션 빌드
RUN --mount=type=cache,target=/root/.gradle ./gradlew --no-daemon bootJar -x test

FROM eclipse-temurin:21-jre-jammy

WORKDIR /app

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl gnupg \
    && mkdir -p /etc/apt/keyrings \
    && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
        | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_22.x nodistro main" \
        > /etc/apt/sources.list.d/nodesource.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        nodejs \
        libreoffice \
        fonts-noto-cjk \
        fonts-nanum \
        fonts-liberation \
        fonts-crosextra-carlito \
        fonts-crosextra-caladea \
    && npm install -g kordoc pdfjs-dist \
    && apt-get purge -y --auto-remove curl gnupg \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

COPY --from=build /workspace/build/libs/*.jar app.jar

EXPOSE 9090
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
```

- **멀티 스테이지**: 1단계(`build`, JDK)에서 jar를 만들고, 2단계(JRE)에는 **jar만 복사**한다. 빌드 도구(Gradle, 소스)가 최종 이미지에 남지 않는다.
- **의존성 먼저 복사**: `build.gradle.kts` 가 안 바뀌면 `gradlew dependencies` 단계는 캐시를 그대로 쓰고, 소스만 바뀐 경우 빌드가 빨라진다.
- **Gradle 캐시 마운트** `--mount=type=cache,target=/root/.gradle`: 내려받은 라이브러리를 빌드 사이에 보관한다. 이미지에는 들어가지 않는다. BuildKit이 필요하다(Docker Desktop, 7-2에서 설치하는 `docker-buildx-plugin` 에 포함).
- `bootJar -x test`: 테스트를 건너뛰고 실행용 jar만 만든다.

백엔드 이미지에 LibreOffice·한글 폰트·kordoc·Node가 들어가는 이유(코드 근거):

| 설치하는 것 | 코드에서 쓰는 곳 | 하는 일 |
|---|---|---|
| `libreoffice` | `DocumentService.java` `runLibreOffice()` → `libreoffice`(없으면 `soffice`) `--headless --convert-to pdf` | 업로드한 문서의 **미리보기 PDF**, AI가 만든 글을 HTML → **PDF** 로 변환 |
| `fonts-noto-cjk`, `fonts-nanum` | LibreOffice가 PDF를 만들 때 사용 | PDF 안의 한글이 네모 상자로 깨지지 않게 하는 폰트 |
| `fonts-liberation`, `fonts-crosextra-carlito`, `fonts-crosextra-caladea` | LibreOffice가 PDF를 만들 때 사용 | Arial·Times New Roman·Calibri·Cambria 와 글자 폭이 같은 대체 폰트 |
| `nodejs` (22) | `kordoc` 실행에 필요 | kordoc은 npm 패키지라 Node가 있어야 돈다 |
| `kordoc` (npm 전역) | `DocumentParser.java` `runKordocParsing()` → `kordoc <파일>` (없으면 `npx --no-install kordoc`) | TXT·CSV·XLSX·DOCX·PDF·HWPX 가 아닌 파일(예: HWP)에서 **본문 텍스트 추출** |
| `pdfjs-dist` (npm 전역) | Java 코드에서 직접 부르지 않음 | kordoc과 함께 설치 |

#### ② Frontend/Dockerfile

```dockerfile
FROM node:22.19.0 AS builder

WORKDIR /app

COPY package*.json ./
RUN npm install

COPY . .
RUN npm run build

FROM nginx:stable-alpine
COPY --from=builder /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
```

- 1단계(Node 22.19.0)에서 `npm run build` 로 `dist/` (HTML·JS·CSS)를 만든다.
- 2단계(Nginx)에는 `dist/` 와 `nginx.conf` 만 넣는다. 최종 이미지 크기는 약 120MB.
- `Frontend/.dockerignore` 에 `node_modules`, `dist` 가 있어서 내 PC의 `node_modules` 가 이미지로 복사되지 않는다.

#### ③ AI/Dockerfile

```dockerfile
FROM nikolaik/python-nodejs:python3.12-nodejs22-slim

WORKDIR /app

RUN npm install kordoc pdfjs-dist

COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

EXPOSE 8888
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8888"]
```

- Python 3.12 + Node 22 가 함께 든 이미지에서 `requirements.txt`(FastAPI, uvicorn, ollama 등)를 설치하고 `uvicorn main:app` 을 8888 포트로 실행한다.
- `kordoc`, `pdfjs-dist` 를 설치하지만 `AI/main.py` 는 이것을 직접 부르지 않는다.
- `AI/.dockerignore` 에 `.venv`, `__pycache__` 가 있어서 6단원에서 만든 가상환경이 이미지로 복사되지 않는다.

**ai 컨테이너가 `network_mode: host` 인 이유**

- `AI/main.py` 의 `/chat` 은 `OLLAMA_BASE_URL`(compose 기본값 `http://localhost:11434`)로 Ollama를 부른다.
- EC2에서 Ollama는 서버 PC가 연 **SSH 역터널** 끝(`EC2의 127.0.0.1:11434`)에 있다(8단원).
- 일반 컨테이너의 `localhost` 는 컨테이너 자신이라서 EC2의 `127.0.0.1` 에 닿지 못한다. **host 네트워크**를 쓰면 컨테이너의 `localhost` 가 곧 EC2이므로 터널에 바로 닿는다.
- 그래서 ai 서비스에는 `ports:` 가 없다(주석 처리). 8888 포트가 EC2에 그대로 열리고, 백엔드는 `AI_BASE_URL=http://host.docker.internal:8888` 로 부른다.

### 2-6. 이미지를 다시 빌드해야 하는 경우

| 바꾼 것 | 해야 할 일 |
|---|---|
| `Backend/src`, `build.gradle.kts` | `up -d --build backend` |
| `Frontend/src`, `package.json`, **`Frontend/nginx.conf`** | `up -d --build frontend` (nginx.conf는 이미지 안에 복사되므로 다시 빌드해야 반영) |
| `AI/main.py`, `AI/requirements.txt` | `up -d --build ai` |
| `.env` 만 | 빌드 불필요. `up -d` 로 컨테이너만 다시 만든다 |
| `AI/Modelfile`, `AI/Modelfile_secretary` | Docker와 무관. **AI 서버 PC에서 `ollama create` 다시 실행** (6-3) |
| `docker-compose*.yml` | `up -d` (빌드 설정이 바뀌었으면 `--build`) |

### 2-7. 자주 쓰는 명령

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
# 상태 보기
docker compose -f docker-compose.yml -f docker-compose.local.yml ps
# 로그 보기 (Ctrl+C 로 빠져나옴)
docker compose -f docker-compose.yml -f docker-compose.local.yml logs -f backend
# 마지막 100줄만
docker compose -f docker-compose.yml -f docker-compose.local.yml logs --tail=100 backend
# 하나만 다시 시작
docker compose -f docker-compose.yml -f docker-compose.local.yml restart backend
# 하나만 다시 빌드해서 켜기
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d --build backend
# 전부 끄기 (DB 데이터는 남음)
docker compose -f docker-compose.yml -f docker-compose.local.yml down
# 안 쓰는 이미지 정리
docker image prune -f
```

`down -v` 는 **DB 데이터 볼륨까지 지운다.** DB를 처음부터 다시 만들 때만 쓴다.

### 2-8. 다시 켜기 (PC를 재부팅한 뒤)

1. Docker Desktop이 자동으로 켜질 때까지 기다린다(2-2에서 자동 실행 체크). 안 켜지면 시작 메뉴에서 실행한다.
2. compose의 모든 서비스는 `restart: unless-stopped` 이라서 **Docker가 켜지면 컨테이너도 다시 켜진다.** (`down` 으로 끈 것은 예외)
3. 꺼져 있으면 다시 올린다.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d db backend frontend
docker compose -f docker-compose.yml -f docker-compose.local.yml ps
```

✅ 성공 확인: `STATUS` 가 `Up` (db는 `Up ... (healthy)`).

➡️ 다음: 3단원 DB 세팅

---

## 3. DB 세팅

### 이 단원에서 하는 것
로컬 PC에서 MariaDB 컨테이너를 켜고 `db/ang_init.sql` 로 테이블 32개와 관리자 계정을 만든다. 같은 SQL을 RDS에도 실행하고, 백업하는 법을 익힌다.

### 준비물
- 2단원 완료 (Docker Desktop Engine running)
- `C:\ANG\ANG-Capstone\db\ang_init.sql`

### `db/ang_init.sql` 이 만드는 것

| 구분 | 내용 |
|---|---|
| 데이터베이스 | `ang` (utf8mb4) |
| 테이블 32개 | 사용자·권한 7, 조직 2, 문서·파일 4, 전자결재 7, 메일·채팅·게시판 8, 일정·예약작업·알림·메모 4 |
| 권한(roles) 3개 | 일반(1), 관리자(50), 최고관리자(100) |
| 조직(scopes) 8개 | 영진전문대학교 → 평생교육원 → 팀 6개 |
| 계정 1개 | **`admin` / `qwer1234!`** (최고관리자, 평생교육원 소속) |

- `CREATE TABLE IF NOT EXISTS`, `INSERT IGNORE` 로 되어 있어서 **여러 번 실행해도 중복으로 생기지 않는다.**
- 백엔드도 켜질 때 같은 권한·조직·admin 계정을 없으면 만든다(`DataInitializer.java`). 테이블은 JPA(`ddl-auto: update`)가 맞춘다.

### 3-1. `.env` 만들기 (DB 부분)

`docker compose` 는 `.env` 가 있어야 실행된다. 먼저 DB 값만 채우고, 나머지는 4단원에서 채운다.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
Set-Location C:\ANG\ANG-Capstone
Copy-Item .env.example .env
notepad .env
```

메모장에서 아래 두 줄만 바꾸고 저장(Ctrl+S)한다. 영문+숫자로 정한다.

```text
DB_PASSWORD=<DB비밀번호>
MARIADB_ROOT_PASSWORD=<DB루트비밀번호>
```

- `DB_URL=jdbc:mariadb://db:3306/ang`, `DB_USERNAME=ang` 은 그대로 둔다. (`db` = compose 안의 MariaDB 서비스 이름)

✅ 성공 확인: `Get-Content .env | Select-String DB_` 로 바꾼 값이 보인다.

### 3-2. 로컬 MariaDB 실행

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d db
docker compose -f docker-compose.yml -f docker-compose.local.yml ps
```

✅ 성공 확인: `ang-db` 의 STATUS가 `Up ... (healthy)`. (처음엔 `health: starting` → 10~30초 뒤 다시 `ps`)

❌ 안 되면

- `required variable DB_PASSWORD is missing a value` 같은 메시지 → `.env` 가 `C:\ANG\ANG-Capstone` 에 없거나 그 값이 비어 있다. 3-1을 다시 한다.
- `port is already allocated` / `3306` → 내 PC에 MySQL·MariaDB가 이미 켜져 있다. 그 프로그램을 끄거나 `.env` 에 `DB_PORT=3307` 을 넣는다(이후 HeidiSQL 포트도 3307).

### 3-3. `ang_init.sql` 실행

Windows PowerShell 5.1은 파일을 `docker exec` 로 흘려보낼 때 한글이 깨진다. 그래서 **파일을 컨테이너 안으로 복사한 뒤** 컨테이너 안에서 실행한다.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
docker cp db\ang_init.sql ang-db:/tmp/ang_init.sql
docker exec ang-db sh -c 'mariadb -uroot -p$MARIADB_ROOT_PASSWORD < /tmp/ang_init.sql'
```

✅ 성공 확인: 마지막에 아래가 출력된다.

```text
table_count
32
emp_no  name        position      role        role_level  scope
admin   최고관리자  시스템운영자  최고관리자  100         평생교육원
```

### 3-4. 결과 확인

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
docker exec ang-db mariadb -uang -p<DB비밀번호> ang -e "SHOW TABLES;"
docker exec ang-db mariadb -uang -p<DB비밀번호> ang `
    -e "SELECT COUNT(*) AS table_count FROM information_schema.tables WHERE table_schema='ang';"
docker exec ang-db mariadb -uang -p<DB비밀번호> ang -e "SELECT emp_no, name, status FROM users;"
docker exec ang-db mariadb -uang -p<DB비밀번호> ang -e "SELECT scope_code, name FROM scopes;"
```

✅ 성공 확인: 테이블 32개, `users` 는 `admin` 한 줄, `scopes` 는 8줄.

❌ 안 되면
- `Access denied for user 'ang'` → `-p` 바로 뒤에 띄어쓰기 없이 `.env` 의 `DB_PASSWORD` 를 넣었는지 확인한다.
- PowerShell 5.1에서는 `'...'` 안에 `"..."` 를 넣은 명령이 깨진다(`ERROR 1064`). 위처럼 `"..."` 안에 `'...'` 를 쓴다.

### 3-5. HeidiSQL로 보기

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
winget install --id HeidiSQL.HeidiSQL -e --accept-source-agreements --accept-package-agreements
```

HeidiSQL 실행 → 왼쪽 아래 **신규** → 세션 이름 `ang-local`

| 항목 | 입력값 |
|---|---|
| 네트워크 유형 | MariaDB or MySQL (TCP/IP) |
| 호스트명 / IP | `127.0.0.1` |
| 사용자 | `ang` |
| 암호 | `<DB비밀번호>` |
| 포트 | `3306` |
| 데이터베이스 | `ang` |

**열기** 클릭.

✅ 성공 확인: 왼쪽 트리에 `ang` 와 테이블 32개가 보이고, `users` → **데이터** 탭에 `admin` 이 보인다.

### 3-6. RDS에 실행

RDS는 퍼블릭 액세스가 꺼져 있어서 **EC2 안에서만** 접속된다. 7단원에서 EC2에 소스를 받은 뒤 실행한다(7-5에서 다시 안내한다).

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
sudo apt-get install -y mariadb-client
mariadb -h <RDS엔드포인트> -P 3306 -u angadmin -p -e "SELECT 1 AS connected;"
mariadb -h <RDS엔드포인트> -P 3306 -u angadmin -p < db/ang_init.sql
```

`Enter password:` 가 나오면 RDS 마스터 암호를 입력한다(화면에 안 보이는 게 정상).

✅ 성공 확인: `connected 1`, 그리고 `table_count 32` 와 `admin` 한 줄.

❌ 안 되면: 응답 없이 멈춰 있으면 `ang-rds-sg` 의 3306 소스가 `ang-ec2-sg` 인지, EC2와 RDS가 같은 `ang-vpc` 인지 확인한다.

### 3-7. 백업 (mariadb-dump)

MariaDB 11.4 이미지에는 `mysqldump` 대신 새 이름 **`mariadb-dump`** 가 들어 있다(옵션은 같다).

**로컬 DB 백업** — 컨테이너 안에서 파일로 만든 뒤 꺼내 온다(한글 깨짐 방지).

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
New-Item -ItemType Directory -Force C:\ANG\backup | Out-Null
$d = Get-Date -Format yyyyMMdd_HHmm
docker exec ang-db sh -c `
    'mariadb-dump -uroot -p$MARIADB_ROOT_PASSWORD --single-transaction ang > /tmp/ang_backup.sql'
docker cp ang-db:/tmp/ang_backup.sql "C:\ANG\backup\ang_local_$d.sql"
Get-ChildItem C:\ANG\backup
```

**로컬 DB 복원** (백업 파일 이름을 바꿔 넣는다)

```powershell
docker cp C:\ANG\backup\<백업파일이름>.sql ang-db:/tmp/restore.sql
docker exec ang-db sh -c 'mariadb -uroot -p$MARIADB_ROOT_PASSWORD ang < /tmp/restore.sql'
```

**RDS 백업** — EC2에서 만들고 내 PC로 내려받는다.

**[실행 위치]** EC2 터미널 · `~`

```bash
mkdir -p ~/backup
mariadb-dump -h <RDS엔드포인트> -u angadmin -p --single-transaction ang \
  > ~/backup/ang_rds_$(date +%Y%m%d_%H%M).sql
ls -lh ~/backup
```

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
scp -i C:\ANG\keys\ang-key.pem "ubuntu@<EC2공인IP>:~/backup/*.sql" C:\ANG\backup\
```

✅ 성공 확인: `C:\ANG\backup` 에 `.sql` 파일이 있고 크기가 0이 아니다.

➡️ 다음: 4단원 백엔드

---

## 4. 백엔드

### 이 단원에서 하는 것
`.env` 를 끝까지 채우고, Docker로 백엔드를 빌드·실행한 뒤 로그인 API가 되는지 확인한다.

### 준비물
- 3단원 완료 (`ang-db` healthy, `ang_init.sql` 실행)
- 1단원에서 메모한 S3 버킷 이름, IAM 액세스 키

### 4-1. `.env` 항목 설명

| 변수 | 필수 | 로컬 PC 값 | EC2 값 | 설명 (읽는 곳) |
|---|---|---|---|---|
| `DB_URL` | ✅ | `jdbc:mariadb://db:3306/ang` | `jdbc:mariadb://<RDS엔드포인트>:3306/ang` | 백엔드가 접속할 DB (`application.yml`) |
| `DB_USERNAME` | ✅ | `ang` | `angadmin` | DB 사용자. 로컬은 MariaDB 컨테이너도 이 값으로 사용자를 만든다 |
| `DB_PASSWORD` | ✅ | `<DB비밀번호>` | RDS 마스터 암호 | DB 비밀번호 |
| `MARIADB_ROOT_PASSWORD` | 로컬만 | `<DB루트비밀번호>` | 지워도 됨 | 로컬 MariaDB root 비밀번호 (`docker-compose.local.yml`) |
| `JWT_SECRET` | ✅ | 임의 문자열 32자 이상 | 임의 문자열 32자 이상 | 로그인 토큰 서명 키. `JwtTokenProvider.java` 가 `Keys.hmacShaKeyFor()` 로 쓰므로 **32바이트 미만이면 백엔드가 뜨지 않는다** |
| `ADMIN_INIT_PASSWORD` | ✅ | 아무 값 | 아무 값 | `docker-compose.yml` 이 비어 있으면 멈춘다. Java 코드에서는 읽지 않는다 |
| `CORS_ALLOWED_ORIGIN_PATTERNS` | | `http://localhost:5500,http://127.0.0.1:5500` | `http://<EC2공인IP>:5500` | 허용할 브라우저 주소 (`SecurityConfig.java`) |
| `AI_BASE_URL` | | `http://host.docker.internal:8888` | `http://host.docker.internal:8888` | 백엔드 → AI 서버 `/chat` (`DocumentService.java`) |
| `HWP_EDIT_BASE_URL` | | `http://host.docker.internal:8877` | `http://host.docker.internal:8877` | 백엔드 → HWP 브릿지 (`DocumentService.java`). 비어 있으면 HWP 기능을 건너뛴다 |
| `OLLAMA_MODEL` | | `ang-ai:latest` | `ang-ai:latest` | 문서 생성 모델 |
| `OLLAMA_SECRETARY_MODEL` | | `ang-secretary:latest` | `ang-secretary:latest` | AI 비서 모델 (`AiAssistantAskService.java`) |
| `OLLAMA_BASE_URL` | | **적지 않음** | **적지 않음** | 적으면 backend와 ai **둘 다** 같은 값이 된다. compose 기본값(backend `host.docker.internal:11434`, ai `localhost:11434`)을 쓴다 |
| `AWS_ACCESS_KEY_ID` | ✅ | IAM 액세스 키 ID | 같음 | S3 접속 (`S3Config.java`). **비어 있으면 백엔드가 뜨지 않는다** |
| `AWS_SECRET_ACCESS_KEY` | ✅ | IAM 비밀 액세스 키 | 같음 | 위와 같음 |
| `AWS_REGION` | | `ap-northeast-3` | `ap-northeast-3` | S3 리전 |
| `S3_BUCKET` | ✅ | `<S3버킷이름>` | 같음 | 파일을 올릴 버킷 |
| `DB_PORT` | | (필요할 때만) | - | 로컬 MariaDB를 내 PC의 다른 포트로 열 때 (`docker-compose.local.yml`) |
| `FILE_UPLOAD_DIR` | | (적지 않음) | (적지 않음) | 로컬 디스크 업로드 폴더. 기본값 `uploads` → 컨테이너 안 `/app/uploads` (`FileService.java`) |

### 4-2. `.env` 나머지 채우기

JWT 키를 만든다.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
-join ((48..57) + (65..90) + (97..122) | Get-Random -Count 48 | ForEach-Object { [char]$_ })
notepad .env
```

첫 줄이 출력한 48자를 복사해서 메모장의 `JWT_SECRET=` 뒤에 붙이고, 나머지 `<...>` 를 모두 바꾼 뒤 저장한다.

```text
JWT_SECRET=<방금만든48자>
ADMIN_INIT_PASSWORD=<아무값>
AWS_ACCESS_KEY_ID=<IAM액세스키ID>
AWS_SECRET_ACCESS_KEY=<IAM비밀액세스키>
S3_BUCKET=<S3버킷이름>
```

✅ 성공 확인: 아래 명령의 결과가 **아무것도 없다**(남은 `<` 가 없다는 뜻).

```powershell
Select-String -Path .env -Pattern '<' | Where-Object { $_.Line -notmatch '^\s*#' }
```

### 4-3. 백엔드 빌드·실행

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d --build db backend
docker compose -f docker-compose.yml -f docker-compose.local.yml logs -f backend
```

첫 빌드는 Gradle 라이브러리와 LibreOffice를 내려받아서 오래 걸린다. 로그에 아래 줄이 나오면 **Ctrl+C** 로 로그 보기를 빠져나온다(백엔드는 계속 켜져 있다).

```text
Started SpringBootDeveloperApplication in ... seconds
```

✅ 성공 확인

```powershell
docker compose -f docker-compose.yml -f docker-compose.local.yml ps
```

`ang-backend` 가 `Up`, `ang-db` 가 `Up (healthy)`.

❌ 안 되면

| 로그에 보이는 것 | 해결 |
|---|---|
| `Access key ID cannot be blank` | `.env` 의 `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` 를 채운다 |
| `WeakKeyException` / `The specified key byte array is ... bits` | `JWT_SECRET` 을 32자 이상으로 |
| `Access denied for user 'ang'` | `.env` 의 `DB_PASSWORD` 를 바꾼 경우. MariaDB는 **처음 만들 때의 비밀번호**를 유지한다 → [docs/troubleshooting.md](docs/troubleshooting.md) "DB 비밀번호를 바꿨더니 접속 실패" |
| `Could not resolve host: deb.nodesource.com` 등 빌드 중 네트워크 에러 | 인터넷 연결 확인 후 같은 명령을 다시 실행 |

**(선택) Docker 없이 직접 실행** — JDK 21이 있으면 `gradlew` 로도 켤 수 있다. `Backend/build.gradle.kts` 의 `bootRun` 이 **`../.env` 를 읽는다.** 이때는 `.env` 의 `DB_URL` 을 `jdbc:mariadb://localhost:3306/ang` 로, `AI_BASE_URL` 을 `http://localhost:8888` 로 바꾸고, Docker의 `ang-backend` 는 먼저 끈다(`docker stop ang-backend`).

```powershell
Set-Location C:\ANG\ANG-Capstone\Backend
.\gradlew.bat bootRun
```

### 4-4. 로그인 API 확인

PowerShell 5.1의 `Invoke-RestMethod` 는 응답의 한글을 깨뜨린다. 아래처럼 받은 그대로를 UTF-8로 풀어서 본다.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
$res = Invoke-WebRequest -Uri http://localhost:9090/api/health -UseBasicParsing
[System.Text.Encoding]::UTF8.GetString($res.RawContentStream.ToArray())

$body = [System.Text.Encoding]::UTF8.GetBytes('{"empNo":"admin","password":"qwer1234!"}')
$res = Invoke-WebRequest -Uri http://localhost:9090/api/auth/login -Method Post `
    -ContentType 'application/json; charset=utf-8' -Body $body -UseBasicParsing
[System.Text.Encoding]::UTF8.GetString($res.RawContentStream.ToArray())
```

✅ 성공 확인

- health: `{"status":"ok", "message":"연동 성공인가요?!", ...}`
- login: `{"success":true,"status":200, ... "data":{"accessToken":"eyJ...","refreshToken":"eyJ...","tokenType":"Bearer", ... "empNo":"admin" ...}}`

❌ 안 되면

- `원격 서버에서 (401) 권한 없음` / `(400)` → 사번·비밀번호 오타. `admin` / `qwer1234!`
- `원격 서버에 연결할 수 없습니다` → 백엔드가 아직 켜지는 중이거나 죽었다. `logs --tail=100 backend` 를 본다.

### 알아 둘 것: admin 비밀번호

`DataInitializer.java` 는 백엔드가 **켜질 때마다** `admin` 비밀번호를 `qwer1234!` 로 되돌린다(`cleanupOldData()`). 화면에서 비밀번호를 바꿔도 재시작하면 원래대로 돌아간다.

➡️ 다음: 5단원 프론트엔드

---

## 5. 프론트엔드

### 이 단원에서 하는 것
Node.js를 설치하고 Vite 개발 서버로 화면을 띄워 로그인한다. 그다음 실제 배포와 같은 Docker(Nginx) 방식으로 띄운다.

### 준비물
- 4단원 완료 (`ang-backend` 가 9090에서 실행 중)
- 0-5 PowerShell 설정 완료 (`npm` 실행에 필요)

### 5-1. Node.js 22 설치

Docker 이미지(`node:22.19.0`)와 CI(`node-version: 22`)에 맞춰 **Node 22** 를 설치한다.

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
winget install --id OpenJS.NodeJS.22 -e --accept-source-agreements --accept-package-agreements
```

PowerShell 창을 닫고 새로 연다.

**[실행 위치]** Windows PowerShell(새 창) · 아무 폴더

```powershell
node -v
npm -v
```

✅ 성공 확인: `v22.` 로 시작하는 버전과 npm 버전이 나온다.

❌ 안 되면: `npm.ps1 파일을 로드할 수 없습니다` → 0-5 `Set-ExecutionPolicy` 를 한다.

### 5-2. npm install · npm run dev

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone\Frontend`

```powershell
Set-Location C:\ANG\ANG-Capstone\Frontend
npm install
npm run dev
```

- `vite.config.js` 설정: 포트 **5500** 고정(`strictPort`), 브라우저 자동 열기, **`/api` 요청은 `http://127.0.0.1:9090` 으로 전달**(proxy).
- 그래서 개발 서버에서도 백엔드 주소를 따로 적을 필요가 없다. `Frontend/src/api/axios.js` 의 기본 주소는 `/api` 다.

✅ 성공 확인

1. 터미널에 `Local: http://localhost:5500/` 가 나오고 브라우저가 열린다.
2. 로그인 화면에서 **사번 `admin` / 비밀번호 `qwer1234!`** → 대시보드가 보인다.

끝나면 터미널에서 **Ctrl+C** 로 개발 서버를 끈다.

❌ 안 되면

- `Port 5500 is already in use` → `ang-frontend` 컨테이너가 켜져 있다. `docker stop ang-frontend` 후 다시 실행.
- 로그인 버튼을 눌러도 반응이 없거나 네트워크 에러 → 백엔드가 9090에서 켜져 있는지 4-4로 확인.

### 5-3. Docker(Nginx)로 띄우기

실제 EC2와 같은 방식이다. Vite 개발 서버를 껐는지(Ctrl+C) 먼저 확인한다.

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
Set-Location C:\ANG\ANG-Capstone
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d --build frontend
docker compose -f docker-compose.yml -f docker-compose.local.yml ps
Start-Process http://localhost:5500
```

✅ 성공 확인: `ang-frontend` 가 `Up`, 브라우저에서 `admin` / `qwer1234!` 로그인 성공.

❌ 안 되면: `502 Bad Gateway` → 백엔드가 꺼져 있다. `docker compose -f docker-compose.yml -f docker-compose.local.yml up -d backend`.

### 5-4. `Frontend/nginx.conf` 설명

```nginx
server {
    listen 80;
    server_name localhost;

    client_max_body_size 50M;

    location / {
        root /usr/share/nginx/html;
        try_files $uri $uri/ /index.html;
    }

    location /api/ {
        proxy_pass http://backend:9090/api/;
        proxy_set_header Host $host;
        proxy_set_header Origin "";
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_connect_timeout 30s;
        proxy_send_timeout 240s;
        proxy_read_timeout 240s;
    }

    location /ws/ {
        proxy_pass http://backend:9090/ws/;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "Upgrade";
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 86400;
    }
}
```

| 설정 | 뜻 |
|---|---|
| `listen 80` | 컨테이너 안 80번. compose가 밖의 5500과 연결한다 |
| `client_max_body_size 50M` | 업로드 최대 50MB. 백엔드 `max-file-size: 50MB` 와 같다 |
| `try_files $uri $uri/ /index.html` | `/dashboard` 같은 화면 주소에서 새로고침해도 404가 나지 않게 `index.html` 을 준다 (React Router) |
| `proxy_pass http://backend:9090/api/` | `/api/...` 를 백엔드로 넘긴다. `backend` 는 compose 서비스 이름 |
| `proxy_set_header Origin ""` | Origin 헤더를 비워 보낸다. 같은 주소에서 온 요청이 백엔드 CORS 검사에 걸리지 않는다 |
| `proxy_read_timeout 240s` | AI 문서 생성처럼 오래 걸리는 요청을 240초까지 기다린다 |
| `location /ws/` | WebSocket용 설정(Upgrade 헤더). 백엔드의 실제 WebSocket 경로는 `/api/ws` (context-path `/api` + `WebSocketConfig` 의 `/ws`)이고, 채팅은 `Chat.jsx` 가 `<접속주소>:9090/api/ws` 로 직접 연결하므로 지금 코드에서는 이 블록을 거치지 않는다 |

➡️ 다음: 6단원 AI 서버 PC

---

## 6. AI 서버 PC (학교 뒷자리 Windows 서버)

### 이 단원에서 하는 것
학교 AI 서버 PC에 Git·Python·Ollama를 설치하고, Qwen3로 우리 모델 2개를 만든다. AI 서버를 시험해 보고, HWP 브릿지를 설치해서 로그인하면 자동으로 켜지게 한다.
자세한 내용은 [docs/ai-server-pc.md](docs/ai-server-pc.md).

### 준비물
- 서버 PC에 **한컴오피스 한글**, **MS Word** 설치 (HWP 브릿지가 COM 자동화로 쓴다)
- 서버 PC에서 0-5 PowerShell 설정 완료
- 인터넷 (모델 다운로드 약 14GB)

### 6-1. Git · Python 3.12 · Ollama 설치

**[실행 위치]** Windows PowerShell(서버 PC) · 아무 폴더

```powershell
winget install --id Git.Git -e --accept-source-agreements --accept-package-agreements
winget install --id Python.Python.3.12 -e --accept-source-agreements --accept-package-agreements
winget install --id Ollama.Ollama -e --accept-source-agreements --accept-package-agreements
```

PowerShell 창을 닫고 새로 연다.

**[실행 위치]** Windows PowerShell(서버 PC, 새 창) · 아무 폴더

```powershell
git --version
py -3.12 --version
ollama --version
curl.exe http://127.0.0.1:11434/api/tags
```

✅ 성공 확인: 버전 3개가 나오고, 마지막 줄이 `{"models":[...]}` 를 출력한다(Ollama가 실행 중).

❌ 안 되면: 마지막 줄이 연결 실패 → 시작 메뉴에서 **Ollama** 를 한 번 실행한다(작업 표시줄 오른쪽에 라마 아이콘). Windows용 Ollama는 로그인할 때 자동으로 켜진다.

### 6-2. 소스 받기

**[실행 위치]** Windows PowerShell(서버 PC) · 아무 폴더

```powershell
New-Item -ItemType Directory -Force C:\ANG | Out-Null
Set-Location C:\ANG
git clone -b dev-server https://github.com/sunghyeon0073/ANG-Capstone.git
Set-Location C:\ANG\ANG-Capstone
```

✅ 성공 확인: `Get-ChildItem AI` 에 `Modelfile`, `Modelfile_secretary`, `main.py` 가 보인다.

### 6-3. 모델 2개 만들기

| 모델 이름 | 파일 | 바탕 모델 | 쓰는 곳 |
|---|---|---|---|
| `ang-ai` | `AI/Modelfile` | `qwen3:14b` | 문서 생성 (AI 서버 `/chat`) |
| `ang-secretary` | `AI/Modelfile_secretary` | `qwen3:8b` | AI 비서 (백엔드가 Ollama에 직접 요청) |

**[실행 위치]** Windows PowerShell(서버 PC) · `C:\ANG\ANG-Capstone`

```powershell
ollama pull qwen3:14b
ollama pull qwen3:8b
ollama create ang-ai -f .\AI\Modelfile
ollama create ang-secretary -f .\AI\Modelfile_secretary
ollama list
```

✅ 성공 확인: `ollama list` 에 `ang-ai:latest`, `ang-secretary:latest`, `qwen3:14b`, `qwen3:8b` 가 보인다.

**[실행 위치]** Windows PowerShell(서버 PC) · `C:\ANG\ANG-Capstone`

```powershell
ollama run ang-secretary:latest "오늘 할 일을 한 문장으로 정리해줘"
```

✅ 성공 확인: 한국어 답이 나온다. (첫 실행은 모델을 메모리에 올리느라 느리다)

- `AI/Modelfile` 을 고치면 **`ollama create` 를 다시 실행해야** 반영된다.

### 6-4. AI 서버 시험 (서버 PC에서 잠깐 실행)

실제 운영에서 AI 서버(FastAPI)는 **EC2의 ai 컨테이너**가 돌린다. 여기서는 Ollama와 모델이 제대로 답하는지 서버 PC에서 확인만 한다.

**[실행 위치]** Windows PowerShell(서버 PC) · `C:\ANG\ANG-Capstone\AI`

```powershell
Set-Location C:\ANG\ANG-Capstone\AI
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
$env:OLLAMA_BASE_URL = 'http://127.0.0.1:11434'
$env:OLLAMA_MODEL = 'ang-ai:latest'
python -m uvicorn main:app --host 127.0.0.1 --port 8888
```

`Uvicorn running on http://127.0.0.1:8888` 이 나오면 **PowerShell 창을 하나 더 열어서** 시험한다.

**[실행 위치]** Windows PowerShell(서버 PC, 두 번째 창) · 아무 폴더

```powershell
$res = Invoke-WebRequest -Uri http://127.0.0.1:8888/health -UseBasicParsing
[System.Text.Encoding]::UTF8.GetString($res.RawContentStream.ToArray())

$body = [System.Text.Encoding]::UTF8.GetBytes('{"message":"회의록 제목 3개만 추천해줘"}')
$res = Invoke-WebRequest -Uri http://127.0.0.1:8888/chat -Method Post -TimeoutSec 300 `
    -ContentType 'application/json; charset=utf-8' -Body $body -UseBasicParsing
[System.Text.Encoding]::UTF8.GetString($res.RawContentStream.ToArray())
```

✅ 성공 확인

- health: `{"status":"missing-pywin32", ...}` 또는 `{"status":"ok", ...}` — 둘 다 정상. (`AI/requirements.txt` 에는 pywin32가 없어서 `missing-pywin32` 가 나온다. `/chat` 과는 관계없다)
- chat: `{"reply":"# ..."}` 처럼 `reply` 에 한국어 문서가 들어 있다.

시험이 끝나면 첫 번째 창에서 **Ctrl+C** 로 끄고 `deactivate` 를 입력한다.

❌ 안 되면: `{"detail":"Ollama request failed: ..."}` (502) → `ollama list` 에 `ang-ai:latest` 가 있는지, Ollama가 켜져 있는지 확인.

### 6-5. HWP 브릿지

**무엇인가**: 리눅스 컨테이너(백엔드)는 한글(HWP) 파일을 직접 열 수 없다. 그래서 한컴오피스가 설치된 Windows에서 **한글·Word를 COM 자동화(pywin32)로 조종하는 작은 웹 서버**(`HwpBridge/main.py`, FastAPI, 8877)를 띄우고, 백엔드가 `HWP_EDIT_BASE_URL` 로 여기에 파일을 보낸다.

| API | 입력 | 하는 일 | 백엔드에서 부르는 곳 |
|---|---|---|---|
| `GET /health` | - | 실행 확인. pywin32가 있으면 `status: ok` | - |
| `POST /hwp/replace` | `file`(HWP), `replacements`(JSON 배열 `[{"find":"..","replace":".."}]`), `output_format`(`hwp`/`pdf`/`docx`) | HWP 안의 글자를 찾아 바꾸고 저장 | `DocumentService.java` (`/hwp/replace`) |
| `POST /hwp/create` | JSON `{"title":"..","content":".."}` | 새 HWP 문서 만들기 | `DocumentService.java` (`/hwp/create`) |
| `POST /hwp/preview-pdf` | `file`(HWP) | HWP → 미리보기 PDF | `DocumentService.java` (`/hwp/preview-pdf`) |
| `POST /docx/preview-pdf` | `file`(DOCX) | MS Word로 DOCX → 미리보기 PDF | `DocumentService.java` (`/docx/preview-pdf`) |

**설치**

**[실행 위치]** Windows PowerShell(서버 PC) · `C:\ANG\ANG-Capstone\HwpBridge`

```powershell
Set-Location C:\ANG\ANG-Capstone\HwpBridge
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m uvicorn main:app --host 127.0.0.1 --port 8877
```

**[실행 위치]** Windows PowerShell(서버 PC, 두 번째 창) · 아무 폴더

```powershell
curl.exe http://127.0.0.1:8877/health
Start-Process http://127.0.0.1:8877/docs
```

✅ 성공 확인: `{"status":"ok","message":"HWP bridge is running"}`. 브라우저에 API 5개가 있는 Swagger 화면이 열린다.

확인했으면 첫 번째 창에서 **Ctrl+C** 로 끈다. 이제 자동 실행으로 등록한다.

**자동 실행 (작업 스케줄러)** — 한글·Word 자동화는 **로그인한 사용자 화면**에서 돌아야 하므로 "로그온할 때" 실행으로 등록한다.

**[실행 위치]** Windows PowerShell(서버 PC, 관리자) · 아무 폴더

```powershell
$action = New-ScheduledTaskAction `
    -Execute 'C:\ANG\ANG-Capstone\HwpBridge\.venv\Scripts\python.exe' `
    -Argument '-m uvicorn main:app --host 127.0.0.1 --port 8877' `
    -WorkingDirectory 'C:\ANG\ANG-Capstone\HwpBridge'
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive
Register-ScheduledTask -TaskName 'ANG-HwpBridge' -Action $action -Trigger $trigger `
    -Settings $settings -Principal $principal -Force
Start-ScheduledTask -TaskName 'ANG-HwpBridge'
Get-ScheduledTask -TaskName 'ANG-HwpBridge' | Select-Object TaskName, State
```

✅ 성공 확인: `State` 가 `Running`, `curl.exe http://127.0.0.1:8877/health` 가 응답한다. 서버 PC를 재부팅하고 로그인한 뒤에도 응답한다.

❌ 안 되면

- `status: missing-pywin32` → `.venv` 가 아닌 다른 Python으로 실행됐다. 위 명령의 경로를 확인한다.
- HWP 생성·미리보기가 500 에러 → [docs/troubleshooting.md](docs/troubleshooting.md) "HWP 브릿지" 항목.

### 6-6. 서버 PC 절전 끄기

서버 PC가 잠들면 AI·HWP가 끊긴다.

**[실행 위치]** Windows PowerShell(서버 PC, 관리자) · 아무 폴더

```powershell
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
```

✅ 성공 확인: 설정 → 시스템 → 전원 → 절전 모드가 **안 함**.

➡️ 다음: 7단원 EC2 배포

---

## 7. EC2 배포

### 이 단원에서 하는 것
EC2에 SSH로 접속해 Docker를 설치하고, 소스·`.env` 를 준비한 뒤 RDS에 쿼리를 실행하고 `docker compose up` 으로 서비스를 올린다. 마지막으로 GitHub Actions 자동 배포를 연결한다.

### 준비물
- 1단원 완료 (`<EC2공인IP>`, `<RDS엔드포인트>`, `C:\ANG\keys\ang-key.pem`)
- 4단원에서 확인한 `.env` 값

### 7-1. SSH 접속

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
ssh -i C:\ANG\keys\ang-key.pem ubuntu@<EC2공인IP>
```

처음 접속하면 `Are you sure you want to continue connecting (yes/no/[fingerprint])?` → `yes` 입력.

✅ 성공 확인: 프롬프트가 `ubuntu@ip-10-0-...:~$` 로 바뀐다. **여기부터 [실행 위치] EC2 터미널** 이다.

❌ 안 되면

- `UNPROTECTED PRIVATE KEY FILE` / `bad permissions` → 1-6의 `icacls` 를 다시 한다.
- 응답 없이 멈춤(`Connection timed out`) → `ang-ec2-sg` 22번, 인스턴스 `실행 중`, IP 확인.

### 7-2. Docker 설치

**[실행 위치]** EC2 터미널 · `~`

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl git gnupg socat mariadb-client
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable" \
  | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io \
  docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker $USER
sudo timedatectl set-timezone Asia/Seoul
```

`docker` 그룹을 적용하려면 **접속을 끊고 다시 접속**한다.

**[실행 위치]** EC2 터미널 · `~`

```bash
exit
```

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
ssh -i C:\ANG\keys\ang-key.pem ubuntu@<EC2공인IP>
```

**[실행 위치]** EC2 터미널 · `~`

```bash
docker version
docker compose version
docker run --rm hello-world
```

✅ 성공 확인: `sudo` 없이 `Hello from Docker!` 가 나온다.

### 7-3. 소스 클론

`cd.yml` 은 push된 브랜치(`dev` 또는 `dev-server`)로 `git checkout` 한다. 두 브랜치가 다 있어야 하므로 `--single-branch` 를 쓰지 않는다.

**[실행 위치]** EC2 터미널 · `~`

```bash
cd ~
git clone -b dev-server https://github.com/sunghyeon0073/ANG-Capstone.git
cd ~/ANG-Capstone
git branch --show-current
pwd
```

✅ 성공 확인: `dev-server`, `/home/ubuntu/ANG-Capstone` (7-8의 `DEPLOY_PATH` 값).

### 7-4. `.env` 작성

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
cp .env.example .env
nano .env
```

4-1 표의 **EC2 값** 열대로 바꾼다. 결과는 아래와 같은 모양이다.

```text
DB_URL=jdbc:mariadb://<RDS엔드포인트>:3306/ang
DB_USERNAME=angadmin
DB_PASSWORD=<DB비밀번호>
JWT_SECRET=<32자이상의임의문자열>
ADMIN_INIT_PASSWORD=<아무값>
CORS_ALLOWED_ORIGIN_PATTERNS=http://<EC2공인IP>:5500
AI_BASE_URL=http://host.docker.internal:8888
HWP_EDIT_BASE_URL=http://host.docker.internal:8877
OLLAMA_MODEL=ang-ai:latest
OLLAMA_SECRETARY_MODEL=ang-secretary:latest
AWS_ACCESS_KEY_ID=<IAM액세스키ID>
AWS_SECRET_ACCESS_KEY=<IAM비밀액세스키>
AWS_REGION=ap-northeast-3
S3_BUCKET=<S3버킷이름>
```

- nano 저장: **Ctrl+O → Enter**, 나가기: **Ctrl+X**
- `MARIADB_ROOT_PASSWORD` 줄은 지워도 된다(EC2는 RDS 사용).
- JWT 키는 `openssl rand -hex 32` 로 만들 수 있다(64자).

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
chmod 600 .env
grep -n '<' .env | grep -v '^[0-9]*:#'
```

✅ 성공 확인: 마지막 명령이 아무것도 출력하지 않는다.

### 7-5. RDS에 쿼리 실행

3-6과 같은 명령이다.

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
mariadb -h <RDS엔드포인트> -P 3306 -u angadmin -p -e "SELECT 1 AS connected;"
mariadb -h <RDS엔드포인트> -P 3306 -u angadmin -p < db/ang_init.sql
```

✅ 성공 확인: `table_count 32`, `admin 최고관리자 시스템운영자 최고관리자 100 평생교육원`.

### 7-6. 업로드 폴더 유지

`FileService.java` 는 일부 파일을 컨테이너 안 `/app/uploads` 에 저장한다. 자동 배포(`cd.yml`)는 매번 `docker compose down` → `up --build` 를 해서 컨테이너가 새로 만들어지고, 그 안의 파일은 사라진다. EC2 폴더에 연결해 둔다.

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
mkdir -p uploads
cat > docker-compose.override.yml <<'EOF'
services:
  backend:
    volumes:
      - ./uploads:/app/uploads
EOF
printf "\ndocker-compose.override.yml\n" >> .git/info/exclude
git status --short
```

- `docker compose` 는 같은 폴더의 `docker-compose.override.yml` 을 **자동으로** 함께 읽는다.
- `uploads/` 는 `.gitignore` 에, override 파일은 `.git/info/exclude` 에 있어서 Git에 올라가지 않고, `cd.yml` 의 `git reset --hard` 에도 지워지지 않는다(추적하지 않는 파일).

✅ 성공 확인: `git status --short` 가 아무것도 출력하지 않는다.

### 7-7. docker compose up

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
docker compose config --quiet && echo CONFIG_OK
docker compose up -d --build
docker compose ps
docker compose logs --tail=60 backend
```

첫 빌드는 오래 걸린다. 끝나면 확인한다.

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
curl -s http://127.0.0.1:9090/api/health; echo
curl -s -X POST http://127.0.0.1:9090/api/auth/login -H 'Content-Type: application/json' \
  -d '{"empNo":"admin","password":"qwer1234!"}' | head -c 200; echo
curl -sI http://127.0.0.1:5500 | head -1
curl -s http://127.0.0.1:8888/health; echo
```

✅ 성공 확인

- `CONFIG_OK`
- `docker compose ps` 에 `ang-backend`, `ang-frontend`, `ang-ai` 가 `Up`
- health `"status":"ok"`, login `"success":true`, 5500 `HTTP/1.1 200 OK`, AI `"status":"missing-pywin32"` (리눅스라서 정상)
- 내 PC 브라우저에서 `http://<EC2공인IP>:5500` → `admin` / `qwer1234!` 로그인

AI 문서 생성·AI 비서·HWP 기능은 8단원(역터널)까지 끝나야 동작한다.

❌ 안 되면

- `docker compose ps` 에 backend가 계속 `Restarting` → `docker compose logs --tail=100 backend`. RDS 접속 에러면 `.env` 의 `DB_URL`, 비밀번호, `ang-rds-sg` 확인.
- 브라우저에서 로그인은 되는데 CORS 에러 → `.env` 의 `CORS_ALLOWED_ORIGIN_PATTERNS` 에 `http://<EC2공인IP>:5500` 이 정확히 있는지 확인 후 `docker compose up -d`.

### 7-8. GitHub Actions 자동 배포

| 파일 | 언제 | 하는 일 |
|---|---|---|
| `.github/workflows/ci.yml` | `main`, `dev`, `dev-server`, `test-server` 에 push·PR | 백엔드 `bootJar`, 프론트 `npm run build`, AI `pip install`, Dockerfile 3개 빌드 확인 |
| `.github/workflows/cd.yml` | `dev`, `dev-server` 에 push | GitHub 서버가 EC2에 SSH 접속 → `git fetch` → `git checkout <브랜치>` → `git reset --hard origin/<브랜치>` → `docker compose down` → `docker compose up -d --build` → `docker image prune -f` |

**① GitHub Secrets 등록**: 레포 → **Settings** → **Secrets and variables** → **Actions** → **New repository secret** 을 4번.

| Name | Secret |
|---|---|
| `DEPLOY_HOST` | `<EC2공인IP>` |
| `DEPLOY_USER` | `ubuntu` |
| `DEPLOY_KEY` | `ang-key.pem` 파일 내용 전체 (`-----BEGIN ... KEY-----` 부터 `-----END ... KEY-----` 까지) |
| `DEPLOY_PATH` | `/home/ubuntu/ANG-Capstone` |

`.pem` 내용은 아래 명령으로 클립보드에 복사해서 붙여넣는다.

**[실행 위치]** Windows PowerShell · 아무 폴더

```powershell
Get-Content C:\ANG\keys\ang-key.pem -Raw | Set-Clipboard
```

**② 22번 포트**: GitHub 서버의 IP는 정해져 있지 않다. `ang-ec2-sg` 의 SSH(22) 소스가 `0.0.0.0/0` 이어야 배포가 접속된다(1-5).

**③ 시험**: `dev-server` 에 push 한다 (권한이 있는 사람만).

**[실행 위치]** Windows PowerShell · `C:\ANG\ANG-Capstone`

```powershell
git checkout dev-server
git pull
git commit --allow-empty -m "chore: CD 배포 시험"
git push origin dev-server
```

✅ 성공 확인: 레포 → **Actions** → `CD Deploy` 가 초록색 체크. 로그에 `===== DEPLOY COMPLETE =====`. EC2에서 `docker compose ps` 가 모두 `Up`.

❌ 안 되면

- `ssh: handshake failed` / `i/o timeout` → `DEPLOY_HOST`, `DEPLOY_KEY`(줄바꿈 포함 전체), 22번 포트 소스 확인.
- `cd: /home/ubuntu/ANG-Capstone: No such file or directory` → `DEPLOY_PATH` 와 7-3의 `pwd` 결과를 맞춘다.
- `.env` 는 Git에 없으므로 배포해도 바뀌지 않는다. `.env` 를 고치면 EC2에서 직접 `docker compose up -d`.

➡️ 다음: 8단원 SSH 역터널

---

## 8. SSH 역터널

### 이 단원에서 하는 것
학교 AI 서버 PC의 Ollama(11434)와 HWP 브릿지(8877)를 EC2에서 쓸 수 있게 연결하고, 서버 PC가 켜지면 자동으로 연결되게 한다.

### 왜 필요한가

![SSH 역터널 구조](docs/images/tunnel.svg)

- 서버 PC는 학교 사설망 안에 있어서 **EC2가 서버 PC로 먼저 접속할 수 없다.**
- 반대로 서버 PC는 EC2의 22번으로 나갈 수 있다. 그래서 **서버 PC가 EC2에 SSH로 접속하면서** `-R` 옵션으로 "EC2의 11434·8877 로 오는 요청을 이 연결을 거꾸로 타고 나에게 보내라"고 한다.
- 터널 끝은 EC2의 `127.0.0.1:11434`, `127.0.0.1:8877` 에 열린다.
  - ai 컨테이너는 host 네트워크라서 `localhost:11434` 로 바로 닿는다.
  - backend 컨테이너는 `host.docker.internal`(= Docker 게이트웨이 `172.17.0.1`)로 부른다. `127.0.0.1` 에만 열린 터널에는 닿지 않으므로 **socat** 으로 `172.17.0.1` 에 입구를 하나 더 연다.

### 준비물
- 6단원 완료 (서버 PC에서 Ollama, HWP 브릿지 실행 중)
- 7단원 완료 (EC2에서 compose 실행 중)
- `ang-key.pem` 을 서버 PC의 `C:\ANG\keys\ang-key.pem` 에 복사(USB 등)

### 8-1. 서버 PC: 키 권한과 첫 접속

**[실행 위치]** Windows PowerShell(서버 PC) · 아무 폴더

```powershell
icacls C:\ANG\keys\ang-key.pem /inheritance:r
icacls C:\ANG\keys\ang-key.pem /grant:r "${env:USERNAME}:R"
ssh -i C:\ANG\keys\ang-key.pem ubuntu@<EC2공인IP> "echo TUNNEL_SSH_OK"
```

처음이면 `yes` 를 입력한다.

✅ 성공 확인: `TUNNEL_SSH_OK` 가 출력된다.

### 8-2. 서버 PC: 터널 실행 파일 만들기

끊어지면 10초 뒤 다시 연결하는 PowerShell 스크립트를 `C:\ANG\scripts\ang-tunnel.ps1` 로 만든다. **첫 줄의 `<EC2공인IP>` 만 바꿔서** 통째로 붙여넣는다.

**[실행 위치]** Windows PowerShell(서버 PC) · 아무 폴더

```powershell
$Ec2Ip = '<EC2공인IP>'
New-Item -ItemType Directory -Force C:\ANG\scripts | Out-Null
$script = @'
# ANG SSH 역터널: 서버 PC의 Ollama(11434), HWP 브릿지(8877)를 EC2 127.0.0.1 에 연다.
$Key = 'C:\ANG\keys\ang-key.pem'
$Target = 'ubuntu@__EC2IP__'
$Log = 'C:\ANG\scripts\ang-tunnel.log'
while ($true) {
    Add-Content -Path $Log -Value ("{0} connect" -f (Get-Date -Format s))
    ssh -i $Key -N -T `
        -o ServerAliveInterval=30 -o ServerAliveCountMax=3 `
        -o ExitOnForwardFailure=yes -o StrictHostKeyChecking=accept-new `
        -R 127.0.0.1:11434:127.0.0.1:11434 `
        -R 127.0.0.1:8877:127.0.0.1:8877 `
        $Target
    $msg = "{0} disconnected (exit {1})" -f (Get-Date -Format s), $LASTEXITCODE
    Add-Content -Path $Log -Value $msg
    Start-Sleep -Seconds 10
}
'@
$script.Replace('__EC2IP__', $Ec2Ip) |
    Set-Content -Path C:\ANG\scripts\ang-tunnel.ps1 -Encoding UTF8
Get-Content C:\ANG\scripts\ang-tunnel.ps1 | Select-String 'ubuntu@'
```

✅ 성공 확인: 마지막 줄에 `$Target = 'ubuntu@<내 EC2 IP>'` 가 보인다(꺾쇠 없이 숫자 IP).

**시험 실행** (확인 후 Ctrl+C)

**[실행 위치]** Windows PowerShell(서버 PC) · 아무 폴더

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File C:\ANG\scripts\ang-tunnel.ps1
```

아무 출력 없이 멈춰 있으면 연결된 것이다. 이 상태로 8-4의 EC2 확인을 해 봐도 된다.

### 8-3. 서버 PC: 작업 스케줄러 자동 실행

**[실행 위치]** Windows PowerShell(서버 PC, 관리자) · 아무 폴더

```powershell
$arg = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass ' +
    '-File C:\ANG\scripts\ang-tunnel.ps1'
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive
Register-ScheduledTask -TaskName 'ANG-SSH-Tunnel' -Action $action -Trigger $trigger `
    -Settings $settings -Principal $principal -Force
Start-ScheduledTask -TaskName 'ANG-SSH-Tunnel'
Get-ScheduledTask -TaskName 'ANG-SSH-Tunnel' | Select-Object TaskName, State
Get-Content C:\ANG\scripts\ang-tunnel.log -Tail 5
```

✅ 성공 확인: `State` 가 `Running`, 로그 마지막 줄이 `... connect` (뒤에 `disconnected` 가 계속 반복되지 않음).

❌ 안 되면: 로그에 `disconnected (exit 255)` 가 반복 → 8-1의 첫 접속이 되는지, EC2에 이미 같은 포트를 잡은 다른 터널이 있는지 확인(8-5).

### 8-4. EC2: socat 프록시

**[실행 위치]** EC2 터미널 · `~`

```bash
docker network inspect bridge --format '{{(index .IPAM.Config 0).Gateway}}'
```

`172.17.0.1` 이 나오는지 확인한다. 다른 값이면 아래 두 곳의 `172.17.0.1` 을 그 값으로 바꾼다.

**[실행 위치]** EC2 터미널 · `~`

```bash
sudo tee /etc/systemd/system/ang-ollama-proxy.service >/dev/null <<'EOF'
[Unit]
Description=ANG Docker gateway Ollama proxy
After=network-online.target docker.service
Wants=network-online.target

[Service]
ExecStart=/usr/bin/socat TCP-LISTEN:11434,bind=172.17.0.1,reuseaddr,fork TCP:127.0.0.1:11434
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/ang-hwp-proxy.service >/dev/null <<'EOF'
[Unit]
Description=ANG Docker gateway HWP proxy
After=network-online.target docker.service
Wants=network-online.target

[Service]
ExecStart=/usr/bin/socat TCP-LISTEN:8877,bind=172.17.0.1,reuseaddr,fork TCP:127.0.0.1:8877
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now ang-ollama-proxy ang-hwp-proxy
sudo systemctl status ang-ollama-proxy ang-hwp-proxy --no-pager
```

✅ 성공 확인: 두 서비스 모두 `active (running)`.

### 8-5. 연결 확인

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
sudo ss -lntp | grep -E ':(11434|8877|8888) '
curl -s http://127.0.0.1:11434/api/tags | head -c 300; echo
curl -s http://172.17.0.1:11434/api/tags | head -c 300; echo
curl -s http://127.0.0.1:8877/health; echo
curl -s http://172.17.0.1:8877/health; echo
docker compose exec backend node -e \
  "fetch('http://host.docker.internal:11434/api/tags').then(r=>console.log('ollama', r.status))"
docker compose exec backend node -e \
  "fetch('http://host.docker.internal:8877/health').then(r=>console.log('hwp', r.status))"
curl -s -X POST http://127.0.0.1:8888/chat -H 'Content-Type: application/json' \
  -d '{"message":"회의록 제목 3개만 추천해줘"}'; echo
```

✅ 성공 확인

- `ss` 에 `127.0.0.1:11434`, `127.0.0.1:8877`(sshd), `172.17.0.1:11434`, `172.17.0.1:8877`(socat), `*:8888`(ai)
- `/api/tags` 두 번 모두 `ang-ai`, `ang-secretary` 가 들어 있다
- `/health` 두 번 모두 `"status":"ok"`
- `ollama 200`, `hwp 200`
- `/chat` 이 `{"reply":"..."}`
- 브라우저 `http://<EC2공인IP>:5500` 에서 AI 문서 생성, AI 비서, HWP 파일 미리보기가 동작한다

❌ 안 되면

- `127.0.0.1:11434` 가 없다 → 서버 PC의 터널이 끊겼다. 서버 PC에서 `Get-Content C:\ANG\scripts\ang-tunnel.log -Tail 20`.
- `127.0.0.1` 은 되는데 `172.17.0.1` 이 안 된다 → `sudo systemctl restart ang-ollama-proxy ang-hwp-proxy`.
- 이전 터널이 포트를 잡고 있다 → `sudo ss -lntp | grep 11434` 의 `sshd` pid를 확인하고 `sudo kill <pid>` 후 서버 PC 터널이 다시 붙기를 기다린다.

➡️ 다음: 9단원 문제 해결

---

## 9. 문제 해결

### 이 단원에서 하는 것
자주 생기는 문제를 증상으로 찾는다. 전체 표는 [docs/troubleshooting.md](docs/troubleshooting.md).

### 먼저 볼 것 (EC2)

**[실행 위치]** EC2 터미널 · `~/ANG-Capstone`

```bash
docker compose ps
docker compose logs --tail=100 backend
docker compose logs --tail=100 ai
sudo systemctl status ang-ollama-proxy ang-hwp-proxy --no-pager
curl -s http://127.0.0.1:11434/api/tags | head -c 200; echo
curl -s http://127.0.0.1:8877/health; echo
```

| 증상 | 확인할 것 | 해결 |
|---|---|---|
| `required variable ... is missing a value` 로 compose가 안 뜬다 | 현재 폴더에 `.env` 가 있나 | 프로젝트 루트에서 실행, `.env.example` 복사해서 채우기 |
| backend가 `Restarting` 반복 | `logs backend` 의 첫 에러 | 아래 세 줄 참고 |
| `Access key ID cannot be blank` | `.env` 의 AWS 키 | IAM 키 입력 후 `up -d` |
| `WeakKeyException` | `JWT_SECRET` 길이 | 32자 이상 |
| `Communications link failure` / `Connection refused` (DB) | `DB_URL`, RDS SG, 로컬은 `ang-db` healthy | 3-2 / 1-8 |
| 로그인 401 | 사번·비밀번호 | `admin` / `qwer1234!` (백엔드 재시작 시 이 값으로 되돌아감) |
| 브라우저 CORS 에러 | `CORS_ALLOWED_ORIGIN_PATTERNS` | 접속 주소 그대로 추가 후 `up -d` |
| 화면은 뜨는데 `502 Bad Gateway` | `ang-backend` 상태 | backend 로그 확인 후 `up -d backend` |
| 채팅만 연결 실패 | EC2 SG 9090 | `ang-ec2-sg` 에 9090 추가 (1-5) |
| AI 문서 생성 실패 / 오래 걸림 | 터널(`127.0.0.1:11434`), `ollama list` | 8-5, 서버 PC Ollama 실행 |
| AI 비서만 실패 | `ang-secretary:latest` 존재, socat | 6-3, 8-4 |
| HWP 미리보기·생성 실패 | 브릿지 `/health`, 터널 8877 | 6-5, 8-5, [docs/troubleshooting.md](docs/troubleshooting.md) |
| 결재 완료 문서의 [PDF] 버튼이 `AccessDenied` | 버킷 퍼블릭 차단 | [docs/troubleshooting.md](docs/troubleshooting.md) "S3" 항목 |
| 재배포 뒤 업로드 파일 404 | `docker-compose.override.yml` | 7-6 |
| CD 실패 `i/o timeout` | 22번 소스, Secrets | 7-8 |
| `Port 5500 is already in use` | 컨테이너와 Vite가 동시에 실행 | `docker stop ang-frontend` 또는 Vite 종료 |
| `no space left on device` (EC2) | `df -h`, `docker system df` | `docker image prune -af`, `docker builder prune -f` |

---

## 부록

### A. 전체 성공 체크리스트

| # | 항목 | 확인 방법 | 체크 |
|---|---|---|---|
| 1 | 소스 클론 | `git branch --show-current` → `dev-server` | ☐ |
| 2 | S3 버킷·IAM 키 | 버킷 리전 `ap-northeast-3`, 액세스 키 메모 | ☐ |
| 3 | VPC·SG·EC2·탄력적 IP | `ssh -i ... ubuntu@<EC2공인IP>` 접속 | ☐ |
| 4 | RDS | EC2에서 `SELECT 1 AS connected;` | ☐ |
| 5 | 비용 알림 | Budgets에 `ang-monthly` | ☐ |
| 6 | Docker Desktop | `docker run --rm hello-world` | ☐ |
| 7 | 로컬 DB | `ang-db` healthy, 테이블 32개, `admin` 1개 | ☐ |
| 8 | 로컬 백엔드 | `/api/health` ok, 로그인 `success:true` | ☐ |
| 9 | 로컬 프론트 | `http://localhost:5500` 로그인 | ☐ |
| 10 | 모델 2개 | 서버 PC `ollama list` 에 `ang-ai`, `ang-secretary` | ☐ |
| 11 | HWP 브릿지 | 서버 PC `curl.exe http://127.0.0.1:8877/health` → ok, 재부팅 후에도 | ☐ |
| 12 | EC2 compose | `docker compose ps` 3개 Up | ☐ |
| 13 | 역터널 | EC2 `curl http://172.17.0.1:11434/api/tags` | ☐ |
| 14 | AI | EC2 `/chat` reply, 화면에서 AI 문서 생성 | ☐ |
| 15 | CD | push → Actions 초록색 | ☐ |

### B. 포트 표

| 포트 | 서비스 | 어디서 열림 | 밖(인터넷)에서 접근 |
|---|---|---|---|
| 22 | SSH | EC2 | 연다 (SSH, 역터널, CD) |
| 5500 | 프론트엔드 Nginx (컨테이너 80) / 로컬 Vite | EC2 / 내 PC | 연다 |
| 9090 | 백엔드 (`/api`, 채팅 `/api/ws`) | EC2 | 연다 (채팅) |
| 8888 | AI 서버 (FastAPI) | EC2 (host 네트워크) | 열지 않음 |
| 11434 | Ollama | 서버 PC → 터널 → EC2 `127.0.0.1`, socat `172.17.0.1` | 열지 않음 |
| 8877 | HWP 브릿지 | 서버 PC → 터널 → EC2 `127.0.0.1`, socat `172.17.0.1` | 열지 않음 |
| 3306 | MariaDB | RDS / 로컬 `ang-db` | RDS는 `ang-ec2-sg` 에서만 |

### C. 폴더 구조

```text
ANG-Capstone/
├── INSTALL.md                  # 이 문서
├── README.md                   # 프로젝트 소개
├── .env.example                # 환경 변수 예시 (복사해서 .env)
├── docker-compose.yml          # backend · frontend · ai
├── docker-compose.local.yml    # 로컬용 MariaDB(db)
├── db/
│   └── ang_init.sql            # DB 초기화 (테이블 32개 + admin)
├── Backend/                    # Spring Boot 3.4 · Java 21 (:9090, /api)
│   ├── Dockerfile
│   ├── build.gradle.kts        # bootRun 이 ../.env 를 읽음
│   └── src/main/
│       ├── java/com/ang/Backend/
│       │   ├── config/         # DataInitializer, S3Config, SecurityConfig, WebSocketConfig ...
│       │   ├── security/       # JWT
│       │   └── domain/         # auth, user, document, approval, chat, mail, aiassistant ...
│       └── resources/application.yml
├── Frontend/                   # React 19 · Vite 8
│   ├── Dockerfile
│   ├── nginx.conf
│   ├── vite.config.js          # dev 5500, /api → 127.0.0.1:9090
│   └── src/
├── AI/                         # FastAPI (:8888), Modelfile, Modelfile_secretary
├── HwpBridge/                  # Windows 한글·Word COM 자동화 (:8877)
├── scripts/
│   └── dev-up-with-hwp.ps1     # (개발용) HWP 브릿지 + compose 동시 실행
├── docs/                       # 상세 문서, 기능·API·ERD 명세
└── .github/workflows/          # ci.yml, cd.yml
```
