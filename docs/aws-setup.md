# AWS 세팅 상세

[INSTALL.md](../INSTALL.md) 1단원의 화면별 상세 설명이다. 클릭 순서와 입력값은 INSTALL.md 1단원 표를 그대로 따르고, 이 문서에서는 **왜 그렇게 하는지**, **화면에서 헷갈리는 곳**, **비용과 삭제 순서**를 설명한다.

---

## 1. 용어

| 용어 | 뜻 | 우리 프로젝트 |
|---|---|---|
| 리전(Region) | AWS 데이터센터가 모인 지역. 자원은 리전마다 따로 보인다 | 아시아 태평양(오사카) `ap-northeast-3` |
| 가용 영역(AZ) | 한 리전 안의 독립된 데이터센터 묶음 | 오사카 AZ 2개 사용 |
| VPC | 내 전용 가상 네트워크 | `ang-vpc` (`10.0.0.0/16`) |
| 서브넷 | VPC를 잘게 나눈 네트워크. **퍼블릭**은 인터넷과 직접 통신, **프라이빗**은 VPC 안에서만 | EC2 → 퍼블릭, RDS → 프라이빗 |
| 인터넷 게이트웨이 | VPC와 인터넷을 잇는 문. "VPC 등" 생성 시 자동으로 만들어진다 | `ang-igw` |
| 보안 그룹(SG) | 서버 앞의 방화벽. 들어오는(인바운드) 포트를 정한다 | `ang-ec2-sg`, `ang-rds-sg` |
| EC2 | 가상 서버 | `ang-ec2` (Ubuntu 24.04) |
| 탄력적 IP(EIP) | 고정 공인 IP | `ang-ec2` 에 연결 |
| RDS | AWS가 관리해 주는 DB 서버 | `ang-rds` (MariaDB) |
| S3 | 파일 저장소. 버킷 = 최상위 폴더 | 업로드 파일, 결재 PDF, 서명 이미지 |
| IAM | 계정·권한 관리. 사용자, 정책, 액세스 키 | `ang-s3-user`, `ang-s3-policy` |

## 2. 만드는 자원과 이름

| 순서 | 자원 | 이름 | 만든 뒤 메모할 값 |
|---|---|---|---|
| 1 | S3 버킷 | `<S3버킷이름>` | 버킷 이름 → `.env` `S3_BUCKET` |
| 2 | IAM 정책 | `ang-s3-policy` | - |
| 3 | IAM 사용자 | `ang-s3-user` | 액세스 키 ID / 비밀 키 → `.env` `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` |
| 4 | VPC | `ang-vpc` | - |
| 5 | 보안 그룹 | `ang-ec2-sg`, `ang-rds-sg` | - |
| 6 | EC2 | `ang-ec2`, 키 페어 `ang-key` | `ang-key.pem` 파일 |
| 7 | 탄력적 IP | (이름 없음) | `<EC2공인IP>` → `.env` CORS, GitHub `DEPLOY_HOST` |
| 8 | DB 서브넷 그룹 | `ang-db-subnet-group` | - |
| 9 | RDS | `ang-rds` | `<RDS엔드포인트>`, 마스터 사용자·암호 → `.env` `DB_URL` / `DB_USERNAME` / `DB_PASSWORD` |
| 10 | 예산 | `ang-monthly` | - |

순서가 중요한 이유: 보안 그룹은 VPC가 있어야, EC2·RDS는 보안 그룹이 있어야 고를 수 있다. `ang-rds-sg` 의 소스로 `ang-ec2-sg` 를 고르려면 `ang-ec2-sg` 를 먼저 만들어야 한다.

## 3. 화면별 상세

### 3-1. S3

- **버킷 이름은 전 세계에서 하나뿐**이어야 한다. 이미 있는 이름이면 "Bucket name already exists" 가 나온다. 학번이나 날짜를 붙인다.
- **퍼블릭 액세스 차단**: 백엔드는 IAM 키로 S3에 접속해서 `putObject`, `getObject`, `deleteObject` 를 한다(`S3FileService.java`, `ApprovalDocService.java` 등). 파일 다운로드·미리보기는 백엔드를 거친다. 그래서 버킷을 공개할 필요가 없다.
  - 예외: 전자결재 완료 문서의 **[PDF]** 버튼은 `ESignature.jsx` 가 S3 주소(`https://<버킷>.s3.ap-northeast-3.amazonaws.com/e-approval/pdf/...`)를 브라우저에서 바로 연다. 버킷이 비공개이면 `AccessDenied` 가 보인다. → [troubleshooting.md](troubleshooting.md) "S3"
- 코드가 버킷 안에 쓰는 경로(키 접두사) 예: `e-approval/pdf/<문서ID>/...` (`ApprovalPdfService.java`), `previews/` (`DocumentService.java`).

### 3-2. IAM

**정책 설명**

| Statement | Action | Resource | 이유 |
|---|---|---|---|
| 1 | `s3:ListBucket` | `arn:aws:s3:::<S3버킷이름>` (버킷 자체) | 버킷 안 목록 조회. 없는 파일을 `getObject` 할 때 `AccessDenied` 대신 `NoSuchKey` 를 받게 해 준다 |
| 2 | `s3:GetObject`, `s3:PutObject`, `s3:DeleteObject` | `arn:aws:s3:::<S3버킷이름>/*` (버킷 안 모든 파일) | 코드가 쓰는 읽기·쓰기·삭제 |

- Resource의 `/*` 유무가 다르다. 버킷 단위 동작(ListBucket)은 버킷 ARN, 파일 단위 동작은 `버킷/*` 이다.
- 사용자에게 **콘솔 로그인 권한을 주지 않는다.** 이 사용자는 프로그램(백엔드)만 쓴다.
- **루트 계정의 액세스 키는 만들지 않는다.** 루트 키가 새면 계정 전체가 위험하다.

**액세스 키가 유출됐을 때** (GitHub에 `.env` 를 올렸거나, 채팅방에 붙여넣었을 때)

1. IAM → 사용자 → `ang-s3-user` → 보안 자격 증명 → 해당 키 **비활성화**
2. **액세스 키 만들기** 로 새 키 발급
3. 로컬·EC2의 `.env` 를 새 키로 바꾸고 `docker compose up -d`
4. 옛 키 **삭제**

### 3-3. VPC ("VPC 등")

"VPC 등"을 고르면 한 번에 아래가 만들어진다. 오른쪽 **미리 보기** 그림으로 확인할 수 있다.

| 만들어지는 것 | 이름 예 |
|---|---|
| VPC | `ang-vpc` |
| 퍼블릭 서브넷 2 | `ang-subnet-public1-ap-northeast-3a`, `...public2-...` |
| 프라이빗 서브넷 2 | `ang-subnet-private1-...`, `...private2-...` |
| 인터넷 게이트웨이 | `ang-igw` |
| 라우팅 테이블 | 퍼블릭용 1(인터넷 게이트웨이로 나감), 프라이빗용 |

- **NAT 게이트웨이 없음**: NAT 게이트웨이는 켜 두는 시간만큼 요금이 나간다. 프라이빗 서브넷에는 RDS만 두고, RDS는 인터넷에 나갈 일이 없으므로 필요 없다.
- **VPC 엔드포인트 없음**: 기본값으로 "S3 게이트웨이"가 선택되어 있으면 **없음** 으로 바꾼다. EC2는 퍼블릭 서브넷이라 인터넷을 통해 S3에 접속한다.
- RDS는 **AZ 2개 이상**의 서브넷이 든 서브넷 그룹이 있어야 만들 수 있다. 그래서 AZ를 2개로 한다.

### 3-4. 보안 그룹

- 인바운드 규칙만 정한다. 아웃바운드는 기본값(모두 허용)을 둔다. EC2가 Docker 이미지, GitHub, S3에 접속해야 한다.
- 소스 `0.0.0.0/0` 은 "모든 IP" 다. **22(SSH)는 키 파일 없이는 접속할 수 없지만** 열어 두는 범위가 넓다. 자동 배포(GitHub Actions)를 쓰지 않으면 내 IP·학교 IP로 좁힌다.
  - GitHub Actions(`cd.yml`)는 GitHub 서버에서 `appleboy/ssh-action` 으로 EC2 22번에 접속한다. GitHub 서버 IP는 정해져 있지 않다.
- **9090** 을 여는 이유: `Frontend/src/components/pages/Chat.jsx` 의 `getBackendWsBase()` 가 접속 포트가 9090이 아니면 `<호스트>:9090/api/ws` 로 SockJS 연결을 만든다. 막혀 있으면 화면에 "실시간 채팅 서버에 연결하지 못했습니다" 가 뜬다.
- **열지 않는 포트**: 8888(AI), 8877(HWP), 11434(Ollama)는 EC2 안에서만 쓰고, 서버 PC와는 SSH 역터널(22번)로 연결한다. 3306은 RDS SG에서 EC2만 허용한다.
- `ang-rds-sg` 의 소스로 **IP 대신 보안 그룹(`ang-ec2-sg`)** 을 고르면, 그 보안 그룹이 붙은 서버만 접속할 수 있다. EC2 IP가 바뀌어도 규칙을 고칠 필요가 없다.

### 3-5. EC2

| 항목 | 설명 |
|---|---|
| AMI | Ubuntu Server 24.04 LTS. INSTALL.md 7-2의 Docker 설치 명령이 Ubuntu 기준이다. 로그인 사용자 이름은 `ubuntu` |
| 인스턴스 유형 | EC2 안에서 `docker compose up -d --build` 로 백엔드(Gradle 빌드)·AI 이미지를 빌드한다. `cd.yml` 도 배포 때마다 빌드한다. 메모리가 작으면 빌드가 매우 느리거나 멈춘다 |
| 키 페어 | `.pem` 은 **만들 때 한 번만** 내려받을 수 있다. 잃어버리면 그 키로는 접속할 수 없다. 팀 공유 드라이브 등 안전한 곳에 보관한다 |
| 퍼블릭 IP 자동 할당 | 활성화해야 처음 SSH로 접속할 수 있다. 이후 탄력적 IP로 바꾼다 |
| 스토리지 | 로컬 빌드 결과: backend 이미지 약 3.4GB, ai 약 2.5GB, frontend 약 0.12GB. 빌드 캐시와 옛 이미지가 쌓이므로 여유 있게 잡는다 |

**Windows에서 `.pem` 권한**: Windows OpenSSH는 다른 사용자도 읽을 수 있는 키 파일을 거부한다(`UNPROTECTED PRIVATE KEY FILE`). INSTALL.md 1-6의 `icacls` 두 줄이 상속 권한을 끊고 내 계정만 읽게 만든다.

### 3-6. 탄력적 IP

- EC2를 **중지 → 시작** 하면 자동 할당 공인 IP가 바뀐다. 탄력적 IP를 연결하면 바뀌지 않는다.
- IP가 바뀌면 고칠 곳: `.env` 의 `CORS_ALLOWED_ORIGIN_PATTERNS`, GitHub Secret `DEPLOY_HOST`, 서버 PC의 `C:\ANG\scripts\ang-tunnel.ps1`.

### 3-7. RDS

| 항목 | 설명 |
|---|---|
| 엔진 버전 | 로컬 Docker가 `mariadb:11.4` 이므로 RDS도 11.4 계열을 고르면 로컬과 동작이 같다 |
| 마스터 사용자 | `.env` 의 `DB_USERNAME`. 예시는 `angadmin` |
| 마스터 암호 | 명령줄(`mariadb -p...`)과 `.env` 에 넣기 쉽게 영문·숫자로 정한다 |
| 퍼블릭 액세스 아니요 | 인터넷에서 DB에 직접 접속할 수 없다. 접속은 EC2에서만 한다 |
| 초기 데이터베이스 이름 비움 | `db/ang_init.sql` 이 `CREATE DATABASE IF NOT EXISTS ang CHARACTER SET utf8mb4` 로 만든다. RDS가 먼저 만들면 서버 기본 문자셋으로 만들어지고, 그 경우 `IF NOT EXISTS` 때문에 utf8mb4 설정이 적용되지 않는다(테이블은 각각 utf8mb4로 만들어진다) |
| 자동 백업 | 하루 한 번 스냅샷. 직접 백업은 INSTALL.md 3-7 `mariadb-dump` |

**HeidiSQL로 RDS 보기**: RDS는 퍼블릭 액세스가 꺼져 있으므로 HeidiSQL의 **SSH 터널** 기능을 쓴다.

| 탭 | 항목 | 값 |
|---|---|---|
| 설정 | 네트워크 유형 | MariaDB or MySQL (SSH tunnel) |
| 설정 | 호스트명 / 사용자 / 암호 / 포트 | `<RDS엔드포인트>` / `angadmin` / `<DB비밀번호>` / `3306` |
| SSH 터널 | SSH 호스트 + 포트 | `<EC2공인IP>` / `22` |
| SSH 터널 | 사용자 이름 | `ubuntu` |
| SSH 터널 | 개인 키 파일 | `C:\ANG\keys\ang-key.pem` (HeidiSQL 버전에 따라 `.ppk` 변환을 요구하면 PuTTYgen으로 변환) |

### 3-8. 예산(Budgets)

- 예산을 넘거나 넘을 것으로 예상되면 이메일이 온다. **자동으로 서버를 끄지는 않는다.**
- 요금이 나가는 주요 항목: EC2 실행 시간, EBS(디스크) 용량, RDS 실행 시간·스토리지, 퍼블릭 IPv4 주소(탄력적 IP 포함), S3 저장 용량·요청, 데이터 전송.

## 4. 운영 중 끄고 켜기

| 하고 싶은 것 | 방법 | 주의 |
|---|---|---|
| EC2 잠시 끄기 | EC2 → 인스턴스 상태 → 중지 | 디스크(EBS)와 탄력적 IP 요금은 계속 나간다. 켜면 Docker와 컨테이너(`restart: unless-stopped`)가 자동으로 다시 켜진다. socat 서비스도 `enable` 되어 있어 자동 실행 |
| RDS 잠시 끄기 | RDS → `ang-rds` → 작업 → 일시적으로 중지 | 최대 7일 뒤 AWS가 자동으로 다시 켠다 |
| 서버 PC 재부팅 | 로그인하면 Ollama, HWP 브릿지, 터널이 자동 실행 | INSTALL.md 6-5, 8-3 의 작업 스케줄러 등록 필요 |

## 5. 프로젝트가 끝났을 때 삭제 순서

의존 관계 때문에 **역순**으로 지운다. 지우기 전에 DB를 백업한다(INSTALL.md 3-7).

1. RDS `ang-rds` 삭제 (최종 스냅샷 생성 여부 선택) → DB 서브넷 그룹 `ang-db-subnet-group` 삭제
2. EC2 `ang-ec2` 종료(Terminate)
3. 탄력적 IP **연결 해제 → 릴리스** (연결 해제만 하면 요금이 계속 나간다)
4. 보안 그룹 `ang-rds-sg` → `ang-ec2-sg` 삭제
5. VPC `ang-vpc` 삭제 (서브넷, 라우팅 테이블, 인터넷 게이트웨이가 함께 지워진다)
6. S3 버킷 **비우기 → 삭제**
7. IAM 액세스 키 삭제 → 사용자 `ang-s3-user` 삭제 → 정책 `ang-s3-policy` 삭제
8. 키 페어 `ang-key` 삭제, GitHub Secrets 삭제
9. 다음 달 청구서에서 0원인지 확인 후 예산 삭제
