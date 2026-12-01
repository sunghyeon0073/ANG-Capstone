<div align="center">

# ANG (AI Network Group)

**문서 관리 · 전자결재 · 실시간 협업 · AI 문서 작성을 하나로 묶은 대학 행정 그룹웨어**

2026 영진전문대학교 캡스톤 디자인 7조

![Spring Boot](https://img.shields.io/badge/Spring_Boot_3.4-6DB33F?style=flat-square&logo=springboot&logoColor=white)
![Java](https://img.shields.io/badge/Java_21-007396?style=flat-square&logo=openjdk&logoColor=white)
![React](https://img.shields.io/badge/React_19-61DAFB?style=flat-square&logo=react&logoColor=black)
![Vite](https://img.shields.io/badge/Vite_8-646CFF?style=flat-square&logo=vite&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-009688?style=flat-square&logo=fastapi&logoColor=white)
![Ollama](https://img.shields.io/badge/Qwen3_+_Ollama-000000?style=flat-square&logo=ollama&logoColor=white)
![MariaDB](https://img.shields.io/badge/MariaDB-003545?style=flat-square&logo=mariadb&logoColor=white)
![AWS](https://img.shields.io/badge/AWS_EC2_·_RDS_·_S3-232F3E?style=flat-square&logo=amazonwebservices&logoColor=white)
![Docker](https://img.shields.io/badge/Docker_Compose-2496ED?style=flat-square&logo=docker&logoColor=white)

</div>

## 📌 프로젝트 소개

ANG는 대학 행정 조직(평생교육원)을 위한 사내 그룹웨어입니다.
흩어져 있던 문서·결재·메신저·메일·일정 업무를 한 화면에서 처리하고, 반복적인 문서 작성은 **학교 안 서버에서 돌리는 LLM(Qwen3 + Ollama)** 으로 줄입니다.
문서가 외부 AI 서비스로 나가지 않도록 모델을 직접 운영하는 것이 특징입니다.

| 항목 | 내용 |
|---|---|
| 대상 | 영진전문대학교 평생교육원 (회사 → 부서 → 팀 3단계 조직) |
| 구성 | Web Frontend(React) · Backend(Spring Boot) · AI 서버(FastAPI) · LLM(Qwen3 + Ollama) · HWP 브릿지(Windows) |
| 운영 | AWS EC2(Docker Compose) + RDS(MariaDB) + S3, 학교 AI 서버 PC(SSH 역터널) |

## ✨ 주요 기능

| 기능 | 설명 |
|---|---|
| 🏠 대시보드 | 결재 대기, 일정, 공지, 받은 메일, 알림 요약 |
| 📝 AI 문서 작성 | 요청·메모를 입력하면 DOCX · XLSX · HWP 문서를 만들고, 기존 양식의 빈칸을 채움 |
| 📁 문서 / 파일 저장소 | 업로드·다운로드, PDF·이미지·Word·Excel·HWP 미리보기, 즐겨찾기, 공유 |
| ✅ 전자결재 | 양식 선택 → 결재선 지정 → 승인/반려, 서명, 댓글, 완료 문서 PDF 생성 |
| 💬 실시간 채팅 | STOMP(SockJS) 1:1·그룹 채팅, 파일 전송 |
| 🔔 실시간 알림 | 결재·메일·채팅 이벤트 알림 |
| 🤖 AI 비서 | "이번 주 일정 알려줘" 같은 질문에 일정·메일·문서·결재를 찾아 답하고, 메일·메시지 예약 발송 |
| ✉️ 메일 | 내부 메일 발신·수신, 첨부파일, 중요 표시 |
| 📅 일정 · 메모 · 게시판 | 개인·부서 캘린더, 메모, 공지·자유 게시판 |
| 🏢 조직 / 관리자 | 조직도, 여러 부서 동시 소속, 가입 승인·거절, 권한 변경 |

## 🏗 구성도

![ANG 시스템 구성도](docs/images/architecture.svg)

| 구성 요소 | 실행 위치 | 포트 |
|---|---|---|
| 프론트엔드 (React + Nginx) | EC2 Docker | 5500 |
| 백엔드 (Spring Boot, `/api`) | EC2 Docker | 9090 |
| AI 서버 (FastAPI) | EC2 Docker (host 네트워크) | 8888 |
| LLM (Qwen3 + Ollama: `ang-ai`, `ang-secretary`) | 학교 AI 서버 PC | 11434 |
| HWP 브릿지 (한글·Word COM 자동화) | 학교 AI 서버 PC | 8877 |
| DB (MariaDB) / 파일 (S3) | AWS RDS / S3 (오사카) | 3306 / - |

## 🛠 기술 스택

| 분류 | 기술 |
|---|---|
| Backend | Spring Boot 3.4, Java 21, Spring Security, Spring Data JPA, WebSocket(STOMP), JWT(JJWT 0.12), Apache POI, openhtmltopdf, LibreOffice(headless), kordoc |
| Frontend | React 19, Vite 8, React Router 7, TanStack Query, Axios, @stomp/stompjs + SockJS, @rhwp(HWP 뷰어), docx-preview, xlsx |
| AI | Python 3.12, FastAPI, Ollama + Qwen3 (문서 생성 qwen3:14b `ang-ai` / AI 비서 qwen3:8b `ang-secretary`) |
| 문서 자동화 | HWP 브릿지: FastAPI + pywin32 (한컴오피스 한글, MS Word) |
| DB / 저장소 | MariaDB (AWS RDS, 로컬 Docker 11.4), AWS S3 |
| Infra | Docker Compose, Nginx, AWS EC2, GitHub Actions (CI/CD), SSH 역터널 + socat |

## 🖥 화면

| 화면 | 설명 | 소스 |
|---|---|---|
| 로그인 / 회원가입 | 사번 로그인, 부서 코드로 가입 신청 | `Frontend/src/components/auth` |
| 홈 | 대시보드 요약, AI 비서 | `pages/Home.jsx` |
| 문서 작성 | AI 문서 생성·수정 | `pages/DocumentWriter.jsx` |
| 파일 저장소 | 파일 목록, 미리보기, 공유 | `pages/FileStorage.jsx`, `pages/DocumentFilePreview.jsx`, `pages/HwpViewer.jsx` |
| 전자결재 | 기안·결재·서명·PDF | `pages/ESignature.jsx` |
| 채팅 / 메일 | 실시간 채팅, 내부 메일 | `pages/Chat.jsx`, `pages/Mail.jsx` |
| 일정 / 게시판 | 캘린더, 게시판 | `pages/Calendar.jsx`, `pages/Board.jsx` |
| 조직도 / 관리자 / 마이페이지 | 조직·권한 관리, 내 정보 | `pages/Organization.jsx`, `pages/Admin.jsx`, `pages/MyPage.jsx` |

<!-- 화면 캡처는 assets/screenshots/ 에 넣고 아래처럼 연결한다.
| 홈 | 문서 작성 | 전자결재 | 채팅 |
|:---:|:---:|:---:|:---:|
| <img src="assets/screenshots/home.png" width="220"/> | <img src="assets/screenshots/document.png" width="220"/> | <img src="assets/screenshots/approval.png" width="220"/> | <img src="assets/screenshots/chat.png" width="220"/> |
-->

## 🚀 설치

**👉 [INSTALL.md — ANG 설치 및 실행 매뉴얼](INSTALL.md)**

AWS 세팅부터 Docker, DB, 백엔드, 프론트엔드, AI 서버 PC, EC2 배포, SSH 역터널까지 위에서부터 순서대로 따라 하면 실행됩니다.

```powershell
git clone -b dev-server https://github.com/sunghyeon0073/ANG-Capstone.git
Set-Location ANG-Capstone
Copy-Item .env.example .env   # 값을 채운 뒤
docker compose -f docker-compose.yml -f docker-compose.local.yml up -d --build db backend frontend
```

초기 관리자 계정: `admin` / `qwer1234!`

## 📚 문서

| 문서 | 내용 |
|---|---|
| [INSTALL.md](INSTALL.md) | 설치 및 실행 매뉴얼 (0~9단원) |
| [docs/aws-setup.md](docs/aws-setup.md) | AWS 세팅 상세 |
| [docs/docker-guide.md](docs/docker-guide.md) | Docker 가이드 |
| [docs/ai-server-pc.md](docs/ai-server-pc.md) | AI 서버 PC (Ollama, HWP 브릿지, 역터널) |
| [docs/troubleshooting.md](docs/troubleshooting.md) | 문제 해결 |
| [docs/기술_명세서.md](docs/기술_명세서.md) | 핵심 비즈니스 로직, API 명세 요약 |
| [docs/API_기능_명세서.md](docs/API_기능_명세서.md) | API 기능 명세서 |
| [docs/ERD_구조_정의서.md](docs/ERD_구조_정의서.md) | ERD 구조 정의서 |
| [docs/최종_기능_정의서.md](docs/최종_기능_정의서.md) | 최종 기능 정의서 |
| [db/ang_init.sql](db/ang_init.sql) | DB 초기화 스크립트 (테이블 32개 + admin) |

## 👥 팀원

| 이름 |
|---|
| 김성현 |
| 성수찬 |
| 김재우 |
| 이상열 |
| 임건수 |
| 김광민 |
