-- =====================================================================
--  ANG (AI Network Group) · 7조 — DB 초기화 스크립트 (한 번 실행용)
--  기준 소스 : sunghyeon0073/ANG-Capstone · dev-server (cf1fbbc)
--  대상 DB   : MariaDB 10.11 / 11.4 (로컬 Docker, AWS RDS 공통)
--
--  실행하면
--    1) ang 데이터베이스 (utf8mb4)
--    2) JPA 엔티티와 같은 구조의 테이블 32개
--    3) 권한 3개, 조직 8개, 관리자 계정 1개(admin)
--  가 만들어진다. 여러 번 실행해도 중복 생성되지 않는다.
--
--  초기 관리자 계정
--    admin / qwer1234!   최고관리자(권한 100)
-- =====================================================================

CREATE DATABASE IF NOT EXISTS ang
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE ang;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ---------------------------------------------------------------------
-- 1. 사용자 · 권한 (7)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
  user_id             INT          NOT NULL AUTO_INCREMENT,
  emp_no              VARCHAR(50)  NOT NULL,
  password_hash       VARCHAR(255) NOT NULL,
  name                VARCHAR(50)  NOT NULL,
  email               VARCHAR(100),
  phone               VARCHAR(20),
  birthdate           DATE,
  profile_image_url   VARCHAR(255),
  signature_image_url VARCHAR(255),
  position            VARCHAR(50),
  rejection_reason    VARCHAR(255),
  status              VARCHAR(20),
  created_at          DATETIME(6),
  deleted_at          DATETIME(6),
  PRIMARY KEY (user_id),
  UNIQUE KEY uk_users_emp_no (emp_no)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS roles (
  role_id     INT          NOT NULL AUTO_INCREMENT,
  name        VARCHAR(50)  NOT NULL,
  role_level  INT          NOT NULL,
  description VARCHAR(255),
  PRIMARY KEY (role_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS permissions (
  permission_id INT          NOT NULL AUTO_INCREMENT,
  action_name   VARCHAR(100) NOT NULL,
  PRIMARY KEY (permission_id),
  UNIQUE KEY uk_permissions_action_name (action_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS role_permissions (
  role_id       INT NOT NULL,
  permission_id INT NOT NULL,
  PRIMARY KEY (permission_id, role_id),
  CONSTRAINT fk_rp_role       FOREIGN KEY (role_id)       REFERENCES roles (role_id),
  CONSTRAINT fk_rp_permission FOREIGN KEY (permission_id) REFERENCES permissions (permission_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- 2. 조직 (2)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS scopes (
  scope_id        INT          NOT NULL AUTO_INCREMENT,
  scope_type      VARCHAR(20)  NOT NULL,
  parent_scope_id INT,
  scope_code      VARCHAR(50)  NOT NULL,
  name            VARCHAR(100) NOT NULL,
  created_at      DATETIME(6),
  deleted_at      DATETIME(6),
  PRIMARY KEY (scope_id),
  UNIQUE KEY uk_scopes_scope_code (scope_code),
  CONSTRAINT fk_scopes_parent FOREIGN KEY (parent_scope_id) REFERENCES scopes (scope_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_memberships (
  membership_id INT         NOT NULL AUTO_INCREMENT,
  user_id       INT         NOT NULL,
  scope_id      INT         NOT NULL,
  position      VARCHAR(50),
  joined_at     DATETIME(6),
  PRIMARY KEY (membership_id),
  UNIQUE KEY uk_membership_user_scope (user_id, scope_id),
  CONSTRAINT fk_um_user  FOREIGN KEY (user_id)  REFERENCES users (user_id),
  CONSTRAINT fk_um_scope FOREIGN KEY (scope_id) REFERENCES scopes (scope_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_roles (
  user_id  INT NOT NULL,
  scope_id INT NOT NULL,
  role_id  INT NOT NULL,
  PRIMARY KEY (role_id, scope_id, user_id),
  CONSTRAINT fk_ur_user  FOREIGN KEY (user_id)  REFERENCES users (user_id),
  CONSTRAINT fk_ur_scope FOREIGN KEY (scope_id) REFERENCES scopes (scope_id),
  CONSTRAINT fk_ur_role  FOREIGN KEY (role_id)  REFERENCES roles (role_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_tags (
  user_id  INT         NOT NULL,
  tag_name VARCHAR(50) NOT NULL,
  PRIMARY KEY (tag_name, user_id),
  CONSTRAINT fk_ut_user FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_signatures (
  id         BIGINT        NOT NULL AUTO_INCREMENT,
  user_id    INT           NOT NULL,
  image_url  VARCHAR(1000) NOT NULL,
  label      VARCHAR(100),
  created_at DATETIME(6),
  PRIMARY KEY (id),
  CONSTRAINT fk_us_user FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- 3. 문서 · 파일 (4)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS file_items (
  file_id            BIGINT       NOT NULL AUTO_INCREMENT,
  original_file_name VARCHAR(255) NOT NULL,
  stored_file_name   VARCHAR(255) NOT NULL,
  file_path          VARCHAR(255) NOT NULL,
  file_size          BIGINT,
  owner_type         VARCHAR(20),
  owner_id           INT,
  uploader_id        INT,
  content_type       VARCHAR(255),
  uploaded_at        DATETIME(6),
  deleted_at         DATETIME(6),
  PRIMARY KEY (file_id),
  CONSTRAINT fk_fi_uploader FOREIGN KEY (uploader_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS documents (
  doc_id           BIGINT       NOT NULL AUTO_INCREMENT,
  title            VARCHAR(255),
  original_content LONGTEXT,
  ai_summary       TEXT,
  status           VARCHAR(20),
  file_id          BIGINT,
  preview_file_id  BIGINT,
  owner_id         INT,
  scope_id         INT,
  is_ai_generated  BIT(1),
  created_at       DATETIME(6),
  updated_at       DATETIME(6),
  deleted_at       DATETIME(6),
  PRIMARY KEY (doc_id),
  UNIQUE KEY uk_documents_file (file_id),
  UNIQUE KEY uk_documents_preview_file (preview_file_id),
  CONSTRAINT fk_doc_file    FOREIGN KEY (file_id)         REFERENCES file_items (file_id),
  CONSTRAINT fk_doc_preview FOREIGN KEY (preview_file_id) REFERENCES file_items (file_id),
  CONSTRAINT fk_doc_owner   FOREIGN KEY (owner_id)        REFERENCES users (user_id),
  CONSTRAINT fk_doc_scope   FOREIGN KEY (scope_id)        REFERENCES scopes (scope_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS favorite_documents (
  id         BIGINT NOT NULL AUTO_INCREMENT,
  user_id    INT,
  doc_id     BIGINT,
  created_at DATETIME(6),
  PRIMARY KEY (id),
  UNIQUE KEY uk_fav_doc_user_doc (user_id, doc_id),
  CONSTRAINT fk_fd_user FOREIGN KEY (user_id) REFERENCES users (user_id),
  CONSTRAINT fk_fd_doc  FOREIGN KEY (doc_id)  REFERENCES documents (doc_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS favorite_files (
  id         BIGINT NOT NULL AUTO_INCREMENT,
  user_id    INT    NOT NULL,
  file_id    BIGINT NOT NULL,
  created_at DATETIME(6),
  PRIMARY KEY (id),
  CONSTRAINT fk_ff_user FOREIGN KEY (user_id) REFERENCES users (user_id),
  CONSTRAINT fk_ff_file FOREIGN KEY (file_id) REFERENCES file_items (file_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- 4. 전자결재 (7)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS approval_templates (
  id          BIGINT       NOT NULL AUTO_INCREMENT,
  title       VARCHAR(200) NOT NULL,
  category    VARCHAR(50),
  form_schema TEXT,
  created_by  INT,
  is_active   BIT(1),
  created_at  DATETIME(6),
  PRIMARY KEY (id),
  CONSTRAINT fk_at_created_by FOREIGN KEY (created_by) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS approval_docs (
  id               BIGINT       NOT NULL AUTO_INCREMENT,
  template_id      BIGINT,
  drafter_id       INT          NOT NULL,
  title            VARCHAR(200) NOT NULL,
  form_data        TEXT,
  status           VARCHAR(20)  NOT NULL,
  attachment_url   VARCHAR(255),
  attachment_name  VARCHAR(255),
  security_level   VARCHAR(50)  NOT NULL,
  retention_period VARCHAR(50)  NOT NULL,
  final_pdf_url    VARCHAR(255),
  created_at       DATETIME(6),
  updated_at       DATETIME(6),
  completed_at     DATETIME(6),
  PRIMARY KEY (id),
  CONSTRAINT fk_ad_template FOREIGN KEY (template_id) REFERENCES approval_templates (id),
  CONSTRAINT fk_ad_drafter  FOREIGN KEY (drafter_id)  REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS approval_lines (
  id                 BIGINT      NOT NULL AUTO_INCREMENT,
  doc_id             BIGINT      NOT NULL,
  approver_id        INT         NOT NULL,
  delegatee_id       INT,
  line_order         INT         NOT NULL,
  line_type          VARCHAR(20) NOT NULL,
  status             VARCHAR(20) NOT NULL,
  comment            TEXT,
  signature_snapshot VARCHAR(255),
  processed_at       DATETIME(6),
  PRIMARY KEY (id),
  KEY idx_al_doc_approver_status (doc_id, approver_id, status),
  KEY idx_al_doc_order (doc_id, line_order),
  CONSTRAINT fk_al_doc       FOREIGN KEY (doc_id)       REFERENCES approval_docs (id),
  CONSTRAINT fk_al_approver  FOREIGN KEY (approver_id)  REFERENCES users (user_id),
  CONSTRAINT fk_al_delegatee FOREIGN KEY (delegatee_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS approval_attachments (
  id           BIGINT        NOT NULL AUTO_INCREMENT,
  doc_id       BIGINT        NOT NULL,
  file_name    VARCHAR(255)  NOT NULL,
  file_url     VARCHAR(1000) NOT NULL,
  content_type VARCHAR(100),
  created_at   DATETIME(6),
  PRIMARY KEY (id),
  CONSTRAINT fk_aa_doc FOREIGN KEY (doc_id) REFERENCES approval_docs (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS approval_comments (
  id         BIGINT NOT NULL AUTO_INCREMENT,
  doc_id     BIGINT NOT NULL,
  author_id  INT    NOT NULL,
  content    TEXT   NOT NULL,
  created_at DATETIME(6),
  PRIMARY KEY (id),
  CONSTRAINT fk_ac_doc    FOREIGN KEY (doc_id)    REFERENCES approval_docs (id),
  CONSTRAINT fk_ac_author FOREIGN KEY (author_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS approval_my_lines (
  id         BIGINT       NOT NULL AUTO_INCREMENT,
  user_id    INT          NOT NULL,
  name       VARCHAR(100) NOT NULL,
  created_at DATETIME(6),
  PRIMARY KEY (id),
  CONSTRAINT fk_aml_user FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS approval_my_line_items (
  id          BIGINT      NOT NULL AUTO_INCREMENT,
  my_line_id  BIGINT      NOT NULL,
  approver_id INT         NOT NULL,
  line_order  INT         NOT NULL,
  line_type   VARCHAR(20) NOT NULL,
  PRIMARY KEY (id),
  CONSTRAINT fk_amli_line     FOREIGN KEY (my_line_id)  REFERENCES approval_my_lines (id),
  CONSTRAINT fk_amli_approver FOREIGN KEY (approver_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- 5. 협업: 메일 · 채팅 · 게시판 (8)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS mails (
  mail_id            BIGINT       NOT NULL AUTO_INCREMENT,
  sender_id          INT          NOT NULL,
  title              VARCHAR(200) NOT NULL,
  body               LONGTEXT,
  status             VARCHAR(20),
  sent_at            DATETIME(6),
  cancelled_at       DATETIME(6),
  sender_deleted_at  DATETIME(6),
  is_sender_favorite BIT(1)       NOT NULL,
  created_at         DATETIME(6),
  PRIMARY KEY (mail_id),
  CONSTRAINT fk_mail_sender FOREIGN KEY (sender_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS mail_recipients (
  recipient_id BIGINT NOT NULL AUTO_INCREMENT,
  mail_id      BIGINT NOT NULL,
  user_id      INT    NOT NULL,
  is_read      BIT(1) NOT NULL,
  read_at      DATETIME(6),
  deleted_at   DATETIME(6),
  is_favorite  BIT(1) NOT NULL,
  PRIMARY KEY (recipient_id),
  CONSTRAINT fk_mr_mail FOREIGN KEY (mail_id) REFERENCES mails (mail_id),
  CONSTRAINT fk_mr_user FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS mail_attachments (
  attachment_id BIGINT       NOT NULL AUTO_INCREMENT,
  mail_id       BIGINT       NOT NULL,
  file_url      VARCHAR(500) NOT NULL,
  file_name     VARCHAR(200) NOT NULL,
  uploaded_at   DATETIME(6),
  PRIMARY KEY (attachment_id),
  CONSTRAINT fk_ma_mail FOREIGN KEY (mail_id) REFERENCES mails (mail_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS chat_rooms (
  id                   BIGINT      NOT NULL AUTO_INCREMENT,
  type                 VARCHAR(10) NOT NULL,
  participant_key      VARCHAR(64),
  name                 VARCHAR(100),
  last_message_content VARCHAR(200),
  last_message_at      DATETIME(6),
  last_message_sender  VARCHAR(50),
  created_at           DATETIME(6),
  PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS chat_members (
  id           BIGINT      NOT NULL AUTO_INCREMENT,
  room_id      BIGINT      NOT NULL,
  user_id      INT         NOT NULL,
  custom_name  VARCHAR(100),
  last_read_at DATETIME(6),
  joined_at    DATETIME(6) NOT NULL,
  left_at      DATETIME(6),
  PRIMARY KEY (id),
  UNIQUE KEY uk_chat_member_room_user (room_id, user_id),
  CONSTRAINT fk_cm_room FOREIGN KEY (room_id) REFERENCES chat_rooms (id),
  CONSTRAINT fk_cm_user FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS chat_messages (
  id           BIGINT      NOT NULL AUTO_INCREMENT,
  room_id      BIGINT      NOT NULL,
  sender_id    INT,
  content      TEXT,
  message_type VARCHAR(10),
  file_url     VARCHAR(500),
  file_name    VARCHAR(200),
  sent_at      DATETIME(6) NOT NULL,
  PRIMARY KEY (id),
  CONSTRAINT fk_cmsg_room   FOREIGN KEY (room_id)   REFERENCES chat_rooms (id),
  CONSTRAINT fk_cmsg_sender FOREIGN KEY (sender_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS board_posts (
  post_id    BIGINT       NOT NULL AUTO_INCREMENT,
  user_id    INT          NOT NULL,
  type       VARCHAR(20)  NOT NULL,
  title      VARCHAR(300) NOT NULL,
  content    TEXT,
  pinned     BIT(1)       NOT NULL,
  views      INT          NOT NULL,
  created_at DATETIME(6),
  updated_at DATETIME(6),
  PRIMARY KEY (post_id),
  CONSTRAINT fk_bp_user FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS board_attachments (
  attachment_id BIGINT       NOT NULL AUTO_INCREMENT,
  post_id       BIGINT       NOT NULL,
  file_url      VARCHAR(500) NOT NULL,
  file_name     VARCHAR(255) NOT NULL,
  file_size     BIGINT,
  content_type  VARCHAR(100),
  uploaded_at   DATETIME(6),
  PRIMARY KEY (attachment_id),
  CONSTRAINT fk_ba_post FOREIGN KEY (post_id) REFERENCES board_posts (post_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------
-- 6. 기타: 일정 · 예약작업 · 알림 · 메모 (4)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS schedules (
  schedule_id        BIGINT       NOT NULL AUTO_INCREMENT,
  owner_id           INT          NOT NULL,
  scope_id           INT,
  start_date         DATE         NOT NULL,
  end_date           DATE         NOT NULL,
  title              VARCHAR(200) NOT NULL,
  start_time         TIME(6)      NOT NULL,
  end_time           TIME(6)      NOT NULL,
  schedule_type      VARCHAR(255) NOT NULL,
  description        TEXT,
  is_todo            BIT(1)       NOT NULL,
  is_completed       BIT(1)       NOT NULL,
  parent_schedule_id BIGINT,
  repeat_type        VARCHAR(20),
  repeat_end_date    DATE,
  created_at         DATETIME(6),
  updated_at         DATETIME(6),
  PRIMARY KEY (schedule_id),
  CONSTRAINT fk_sch_owner FOREIGN KEY (owner_id) REFERENCES users (user_id),
  CONSTRAINT fk_sch_scope FOREIGN KEY (scope_id) REFERENCES scopes (scope_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS scheduled_actions (
  scheduled_action_id BIGINT      NOT NULL AUTO_INCREMENT,
  requester_id        INT         NOT NULL,
  channel             VARCHAR(20) NOT NULL,
  status              VARCHAR(20) NOT NULL,
  scheduled_at        DATETIME(6) NOT NULL,
  recipient_emp_nos   TEXT,
  recipient_names     TEXT,
  chat_room_id        BIGINT,
  title               VARCHAR(200),
  message             TEXT,
  file_ids            TEXT,
  original_prompt     TEXT,
  result_target_id    BIGINT,
  error_message       TEXT,
  created_at          DATETIME(6),
  updated_at          DATETIME(6),
  sent_at             DATETIME(6),
  PRIMARY KEY (scheduled_action_id),
  CONSTRAINT fk_sa_requester FOREIGN KEY (requester_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS notifications (
  id          BIGINT       NOT NULL AUTO_INCREMENT,
  receiver_id INT          NOT NULL,
  type        VARCHAR(10)  NOT NULL,
  title       VARCHAR(255) NOT NULL,
  body        TEXT,
  target_id   BIGINT,
  is_read     BIT(1)       NOT NULL,
  created_at  DATETIME(6)  NOT NULL,
  PRIMARY KEY (id),
  CONSTRAINT fk_noti_receiver FOREIGN KEY (receiver_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS memos (
  memo_id    BIGINT       NOT NULL AUTO_INCREMENT,
  user_id    INT          NOT NULL,
  title      VARCHAR(200) NOT NULL,
  content    TEXT,
  created_at DATETIME(6),
  updated_at DATETIME(6),
  PRIMARY KEY (memo_id),
  CONSTRAINT fk_memo_user FOREIGN KEY (user_id) REFERENCES users (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;

-- =====================================================================
-- 7. 초기 데이터 (DataInitializer.java 와 같은 값)
-- =====================================================================

-- 7-1. 권한
INSERT INTO roles (name, role_level, description)
SELECT * FROM (SELECT '일반', 1, '일반 사용자 (팀원, 실무자)') t
WHERE NOT EXISTS (SELECT 1 FROM roles WHERE role_level = 1);
INSERT INTO roles (name, role_level, description)
SELECT * FROM (SELECT '관리자', 50, '부서 관리자 (팀장)') t
WHERE NOT EXISTS (SELECT 1 FROM roles WHERE role_level = 50);
INSERT INTO roles (name, role_level, description)
SELECT * FROM (SELECT '최고관리자', 100, '시스템 전체 운영자') t
WHERE NOT EXISTS (SELECT 1 FROM roles WHERE role_level = 100);

-- 7-2. 조직 (회사 → 평생교육원 → 팀 6개)
INSERT IGNORE INTO scopes (scope_type, parent_scope_id, scope_code, name, created_at)
VALUES ('COMPANY', NULL, 'COMPANY01', '영진전문대학교', NOW(6));

INSERT IGNORE INTO scopes (scope_type, parent_scope_id, scope_code, name, created_at)
SELECT 'DEPARTMENT', scope_id, 'DEPT_EDU', '평생교육원', NOW(6)
FROM scopes WHERE scope_code = 'COMPANY01';

INSERT IGNORE INTO scopes (scope_type, parent_scope_id, scope_code, name, created_at)
SELECT 'TEAM', p.scope_id, t.code, t.name, NOW(6)
FROM scopes p
JOIN (
  SELECT 'ANG-EDU-OP_COMM'    AS code, '평생교육원 운영위원회'            AS name UNION ALL
  SELECT 'ANG-EDU-STAND_COMM',         '상임위원'                         UNION ALL
  SELECT 'ANG-EDU-LONG_CARE',          '장기요양교육센터'                 UNION ALL
  SELECT 'ANG-EDU-EMERGENCY',          '응급구조교육센터'                 UNION ALL
  SELECT 'ANG-EDU-NATIONAL',           '국고/일반과정(지역사회 협력·기여)' UNION ALL
  SELECT 'ANG-EDU-ADMIN',              '행정지원'
) t
WHERE p.scope_code = 'DEPT_EDU';

-- 7-3. 관리자 계정 (비밀번호 qwer1234! 의 BCrypt 해시)
INSERT IGNORE INTO users (emp_no, password_hash, name, email, birthdate, position, status, created_at)
VALUES
  ('admin',   '$2a$10$qO7si.J34zz3Dw9NPR7omOjVQaEb7rC7AkrYsYj/AbWpOSmhA7hDC',
   '최고관리자', 'admin@ang.com',   '1980-01-01', '시스템운영자', 'ACTIVE', NOW(6));

-- 7-4. 소속 (평생교육원)
INSERT IGNORE INTO user_memberships (user_id, scope_id, position, joined_at)
SELECT u.user_id, s.scope_id, u.position, NOW(6)
FROM users u JOIN scopes s ON s.scope_code = 'DEPT_EDU'
WHERE u.emp_no = 'admin';

-- 7-5. 권한 부여 (최고관리자 100)
INSERT IGNORE INTO user_roles (user_id, scope_id, role_id)
SELECT u.user_id, s.scope_id, r.role_id
FROM users u
JOIN scopes s ON s.scope_code = 'DEPT_EDU'
JOIN roles  r ON r.role_level = 100
WHERE u.emp_no = 'admin';

-- =====================================================================
-- 8. 결과 확인
-- =====================================================================
SELECT COUNT(*) AS table_count
FROM information_schema.tables WHERE table_schema = 'ang';

SELECT u.emp_no, u.name, u.position, r.name AS role, r.role_level, s.name AS scope
FROM users u
JOIN user_roles ur ON ur.user_id = u.user_id
JOIN roles r       ON r.role_id  = ur.role_id
JOIN scopes s      ON s.scope_id = ur.scope_id;
