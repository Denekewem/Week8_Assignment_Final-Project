/* ===========================================================================
   LIBRARY MANAGEMENT SYSTEM (MySQL 8.x)
   ---------------------------------------------------------------------------
   Demonstrates:
     - Proper normalization and constraints
     - 1–1, 1–M, and M–M relationships
     - Sensible indexing and referential actions
   =========================================================================== */

-- Safety first: start from a clean slate (optional for your environment)
DROP DATABASE IF EXISTS library_db;
CREATE DATABASE library_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE library_db;

/* ===========================================================================
   REFERENCE / MASTER TABLES
   =========================================================================== */

-- Branches that own physical copies
CREATE TABLE branches (
  branch_id       BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  name            VARCHAR(120) NOT NULL,
  code            VARCHAR(20)  NOT NULL UNIQUE,
  phone           VARCHAR(30),
  email           VARCHAR(120),
  address_line1   VARCHAR(150) NOT NULL,
  address_line2   VARCHAR(150),
  city            VARCHAR(80)  NOT NULL,
  state_province  VARCHAR(80),
  postal_code     VARCHAR(20),
  country         VARCHAR(80)  NOT NULL DEFAULT 'Ethiopia',
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Library staff
CREATE TABLE staff (
  staff_id        BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  branch_id       BIGINT UNSIGNED NOT NULL,
  first_name      VARCHAR(60) NOT NULL,
  last_name       VARCHAR(60) NOT NULL,
  email           VARCHAR(120) NOT NULL UNIQUE,
  phone           VARCHAR(30),
  role            ENUM('LIBRARIAN','ASSISTANT','ADMIN') NOT NULL DEFAULT 'ASSISTANT',
  active          TINYINT(1) NOT NULL DEFAULT 1,
  hired_date      DATE NOT NULL,
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_staff_branch
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- Members (patrons)
CREATE TABLE members (
  member_id       BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  first_name      VARCHAR(60) NOT NULL,
  last_name       VARCHAR(60) NOT NULL,
  email           VARCHAR(120) NOT NULL UNIQUE,
  phone           VARCHAR(30),
  date_of_birth   DATE,
  registered_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  status          ENUM('ACTIVE','SUSPENDED','INACTIVE') NOT NULL DEFAULT 'ACTIVE'
) ENGINE=InnoDB;

-- 1–1 relationship example: each member may have a single membership card
-- Enforced via UNIQUE FK (member_id) -> members.member_id
CREATE TABLE member_cards (
  card_id         BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  member_id       BIGINT UNSIGNED NOT NULL UNIQUE,
  card_number     CHAR(12) NOT NULL UNIQUE,      -- e.g., barcode or printed ID
  issued_at       DATE NOT NULL,
  expires_at      DATE NOT NULL,
  active          TINYINT(1) NOT NULL DEFAULT 1,
  CONSTRAINT fk_member_cards_member
    FOREIGN KEY (member_id) REFERENCES members(member_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT chk_card_dates
    CHECK (expires_at > issued_at)
) ENGINE=InnoDB;

-- Publishers
CREATE TABLE publishers (
  publisher_id    BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  name            VARCHAR(150) NOT NULL UNIQUE,
  country         VARCHAR(80),
  website         VARCHAR(200)
) ENGINE=InnoDB;

-- Authors
CREATE TABLE authors (
  author_id       BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  first_name      VARCHAR(60) NOT NULL,
  last_name       VARCHAR(60) NOT NULL,
  UNIQUE KEY uk_author_name (first_name, last_name)
) ENGINE=InnoDB;

-- Categories / Subjects
CREATE TABLE categories (
  category_id     BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  name            VARCHAR(100) NOT NULL UNIQUE,
  description     VARCHAR(250)
) ENGINE=InnoDB;

/* ===========================================================================
   BIBLIOGRAPHIC ENTITIES
   =========================================================================== */

-- Books (works/editions; physical availability is tracked in copies)
CREATE TABLE books (
  book_id         BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  publisher_id    BIGINT UNSIGNED,
  isbn_13         CHAR(13) UNIQUE,               -- optional but unique when present
  title           VARCHAR(250) NOT NULL,
  edition         VARCHAR(40),
  publish_year    YEAR,
  language        VARCHAR(40) DEFAULT 'English',
  pages           INT UNSIGNED,
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_books_publisher
    FOREIGN KEY (publisher_id) REFERENCES publishers(publisher_id)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

-- M–M: book ↔ authors
CREATE TABLE book_authors (
  book_id         BIGINT UNSIGNED NOT NULL,
  author_id       BIGINT UNSIGNED NOT NULL,
  author_order    INT UNSIGNED NOT NULL DEFAULT 1,  -- 1 for primary author, etc.
  PRIMARY KEY (book_id, author_id),
  CONSTRAINT fk_ba_book
    FOREIGN KEY (book_id) REFERENCES books(book_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_ba_author
    FOREIGN KEY (author_id) REFERENCES authors(author_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- M–M: book ↔ categories
CREATE TABLE book_categories (
  book_id         BIGINT UNSIGNED NOT NULL,
  category_id     BIGINT UNSIGNED NOT NULL,
  PRIMARY KEY (book_id, category_id),
  CONSTRAINT fk_bc_book
    FOREIGN KEY (book_id) REFERENCES books(book_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_bc_category
    FOREIGN KEY (category_id) REFERENCES categories(category_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* ===========================================================================
   INVENTORY & CIRCULATION
   =========================================================================== */

-- Physical copies that patrons borrow (1–M: book -> copies; 1–M: branch -> copies)
CREATE TABLE copies (
  copy_id         BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  book_id         BIGINT UNSIGNED NOT NULL,
  branch_id       BIGINT UNSIGNED NOT NULL,
  barcode         VARCHAR(32) NOT NULL UNIQUE,
  acquisition_dt  DATE NOT NULL,
  condition_note  VARCHAR(200),
  status          ENUM('AVAILABLE','ON_LOAN','RESERVED','LOST','DAMAGED')
                  NOT NULL DEFAULT 'AVAILABLE',
  CONSTRAINT fk_copies_book
    FOREIGN KEY (book_id) REFERENCES books(book_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_copies_branch
    FOREIGN KEY (branch_id) REFERENCES branches(branch_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- Loans (borrowing records) — 1–M: member -> loans; 1–M: copy -> loans
CREATE TABLE loans (
  loan_id         BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  copy_id         BIGINT UNSIGNED NOT NULL,
  member_id       BIGINT UNSIGNED NOT NULL,
  staff_id        BIGINT UNSIGNED,                  -- who processed checkout
  loaned_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  due_at          DATETIME NOT NULL,
  returned_at     DATETIME NULL,
  status          ENUM('OPEN','RETURNED','OVERDUE','LOST') NOT NULL DEFAULT 'OPEN',
  CONSTRAINT fk_loans_copy
    FOREIGN KEY (copy_id) REFERENCES copies(copy_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_loans_member
    FOREIGN KEY (member_id) REFERENCES members(member_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_loans_staff
    FOREIGN KEY (staff_id) REFERENCES staff(staff_id)
    ON UPDATE SET NULL ON DELETE SET NULL,
  CONSTRAINT chk_due_after_loan
    CHECK (due_at > loaned_at)
) ENGINE=InnoDB;

-- Reservations / holds — 1–M: member -> reservations; (optional) copy-specific hold
CREATE TABLE reservations (
  reservation_id  BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  member_id       BIGINT UNSIGNED NOT NULL,
  book_id         BIGINT UNSIGNED NOT NULL,
  copy_id         BIGINT UNSIGNED NULL, -- when reserved for a specific copy
  placed_at       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  status          ENUM('ACTIVE','FULFILLED','CANCELLED','EXPIRED') NOT NULL DEFAULT 'ACTIVE',
  CONSTRAINT fk_res_member
    FOREIGN KEY (member_id) REFERENCES members(member_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_res_book
    FOREIGN KEY (book_id) REFERENCES books(book_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_res_copy
    FOREIGN KEY (copy_id) REFERENCES copies(copy_id)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB;

-- Fines (assessed on loans) — 1–M: loan -> fines; 1–M: member -> fines
CREATE TABLE fines (
  fine_id         BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  loan_id         BIGINT UNSIGNED NOT NULL,
  member_id       BIGINT UNSIGNED NOT NULL,
  amount_cents    INT UNSIGNED NOT NULL,         -- store money in smallest unit
  reason          ENUM('LATE_RETURN','LOST_ITEM','DAMAGED_ITEM','OTHER') NOT NULL,
  assessed_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  settled         TINYINT(1) NOT NULL DEFAULT 0,
  CONSTRAINT fk_fines_loan
    FOREIGN KEY (loan_id) REFERENCES loans(loan_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_fines_member
    FOREIGN KEY (member_id) REFERENCES members(member_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- Optional: payments toward fines (1–M: fine -> payments)
CREATE TABLE payments (
  payment_id      BIGINT UNSIGNED PRIMARY KEY AUTO_INCREMENT,
  fine_id         BIGINT UNSIGNED NOT NULL,
  member_id       BIGINT UNSIGNED NOT NULL,
  amount_cents    INT UNSIGNED NOT NULL,
  paid_at         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  method          ENUM('CASH','CARD','MOBILE','OTHER') NOT NULL DEFAULT 'CASH',
  CONSTRAINT fk_payments_fine
    FOREIGN KEY (fine_id) REFERENCES fines(fine_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_payments_member
    FOREIGN KEY (member_id) REFERENCES members(member_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

/* ===========================================================================
   INDEXING (beyond PK/UK) FOR LOOKUPS & JOINS
   =========================================================================== */

CREATE INDEX idx_staff_branch       ON staff(branch_id);
CREATE INDEX idx_books_publisher    ON books(publisher_id);
CREATE INDEX idx_ba_author          ON book_authors(author_id);
CREATE INDEX idx_bc_category        ON book_categories(category_id);
CREATE INDEX idx_copies_book        ON copies(book_id);
CREATE INDEX idx_copies_branch      ON copies(branch_id);
CREATE INDEX idx_loans_member       ON loans(member_id);
CREATE INDEX idx_loans_copy         ON loans(copy_id);
CREATE INDEX idx_res_member_status  ON reservations(member_id, status);
CREATE INDEX idx_res_book_status    ON reservations(book_id, status);
CREATE INDEX idx_fines_member       ON fines(member_id);
CREATE INDEX idx_payments_member    ON payments(member_id);

/* ===========================================================================
   NOTES ON RELATIONSHIPS
   ---------------------------------------------------------------------------
   - 1–1: members ↔ member_cards (member_id is UNIQUE in member_cards)
   - 1–M: branches → copies, members → loans, books → copies
   - M–M: books ↔ authors (book_authors), books ↔ categories (book_categories)
   - Referential actions:
       * CASCADE where child rows should follow parent deletes (e.g., book_authors)
       * RESTRICT where business rules prevent deletion if children exist (e.g., copies)
       * SET NULL where history is kept but link can drop (e.g., loans.staff_id)
   =========================================================================== */



