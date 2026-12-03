-- =====================================================================
--  FINPRO DATABASE LAB — COMP6799001 Database Technology
--  DailySpend: Sistem Manajemen Keuangan Mahasiswa
--
--  Kelompok:
--    Rafa Ahnaf Fahimsya        - 2902698785
--    Fransiska Nera Anak Jean   - 2902731946
--    Zubdatul Ama               - 2902706225
--
--  DBMS     : MySQL 8.0 (diuji pada MySQL 8.0.46 dan MariaDB 10.11)
--  Isi file : 1) DDL 13 tabel + constraint
--             2) Index (physical design)
--             3) Function, trigger, stored procedure, view
--             4) Data contoh (DML)
--             5) Query analisis + demo transaksi
--  Cara pakai: jalankan seluruh file sekaligus, misalnya
--             mysql -u root -p < DailySpend.sql
-- =====================================================================

DROP DATABASE IF EXISTS dailyspend;
CREATE DATABASE dailyspend CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE dailyspend;

-- =====================================================================
-- BAGIAN 1. DDL — TABEL MASTER / REFERENSI
-- =====================================================================

-- 1) Pengguna aplikasi (mahasiswa)
CREATE TABLE pengguna (
    id_pengguna     INT AUTO_INCREMENT PRIMARY KEY,
    nama_lengkap    VARCHAR(100) NOT NULL,
    email           VARCHAR(150) NOT NULL,
    no_hp           VARCHAR(20)  NULL,
    universitas     VARCHAR(100) NOT NULL,
    status_tinggal  ENUM('kost','tidak_kost') NOT NULL,
    tanggal_daftar  DATE NOT NULL,
    CONSTRAINT uq_pengguna_email UNIQUE (email),
    CONSTRAINT uq_pengguna_hp    UNIQUE (no_hp),
    CONSTRAINT ck_pengguna_email CHECK (email LIKE '%_@_%._%')
);

-- 2) Metode pembayaran (Tunai, QRIS, Transfer, dst.)
CREATE TABLE metode_pembayaran (
    id_metode    INT AUTO_INCREMENT PRIMARY KEY,
    nama_metode  VARCHAR(30) NOT NULL,
    CONSTRAINT uq_metode_nama UNIQUE (nama_metode)
);

-- 3) Kategori pengeluaran
CREATE TABLE kategori_pengeluaran (
    id_kategori      INT AUTO_INCREMENT PRIMARY KEY,
    nama_kategori    VARCHAR(50) NOT NULL,
    jenis_kebutuhan  ENUM('pokok','sekunder','keinginan') NOT NULL,
    CONSTRAINT uq_kategori_nama UNIQUE (nama_kategori)
);

-- 4) Sumber pemasukan (kiriman orang tua, beasiswa, part-time, ...)
CREATE TABLE sumber_pemasukan (
    id_sumber    INT AUTO_INCREMENT PRIMARY KEY,
    nama_sumber  VARCHAR(50) NOT NULL,
    CONSTRAINT uq_sumber_nama UNIQUE (nama_sumber)
);

-- 5) Rekening/dompet milik pengguna (tunai, bank, e-wallet)
CREATE TABLE rekening (
    id_rekening     INT AUTO_INCREMENT PRIMARY KEY,
    id_pengguna     INT NOT NULL,
    nama_rekening   VARCHAR(50) NOT NULL,
    jenis_rekening  ENUM('tunai','bank','e-wallet') NOT NULL,
    saldo           DECIMAL(12,2) NOT NULL DEFAULT 0,
    CONSTRAINT fk_rekening_pengguna FOREIGN KEY (id_pengguna)
        REFERENCES pengguna(id_pengguna) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT uq_rekening_nama UNIQUE (id_pengguna, nama_rekening),
    CONSTRAINT ck_rekening_saldo CHECK (saldo >= 0)
);

-- =====================================================================
-- BAGIAN 1. DDL — TABEL TRANSAKSI
-- =====================================================================

-- 6) Pemasukan. id_pengguna TIDAK disimpan karena sudah ditentukan oleh
--    id_rekening (menghindari dependensi transitif -> 3NF).
CREATE TABLE pemasukan (
    id_pemasukan  INT AUTO_INCREMENT PRIMARY KEY,
    id_rekening   INT NOT NULL,
    id_sumber     INT NOT NULL,
    jumlah        DECIMAL(12,2) NOT NULL,
    tanggal       DATE NOT NULL,
    keterangan    VARCHAR(200) NULL,
    CONSTRAINT fk_pemasukan_rekening FOREIGN KEY (id_rekening)
        REFERENCES rekening(id_rekening) ON DELETE CASCADE,
    CONSTRAINT fk_pemasukan_sumber FOREIGN KEY (id_sumber)
        REFERENCES sumber_pemasukan(id_sumber),
    CONSTRAINT ck_pemasukan_jumlah CHECK (jumlah > 0)
);

-- 7) Pengeluaran (transaksi belanja harian)
CREATE TABLE pengeluaran (
    id_pengeluaran  INT AUTO_INCREMENT PRIMARY KEY,
    id_rekening     INT NOT NULL,
    id_kategori     INT NOT NULL,
    id_metode       INT NOT NULL,
    jumlah          DECIMAL(12,2) NOT NULL,
    tanggal         DATE NOT NULL,
    keterangan      VARCHAR(200) NULL,
    CONSTRAINT fk_pengeluaran_rekening FOREIGN KEY (id_rekening)
        REFERENCES rekening(id_rekening) ON DELETE CASCADE,
    CONSTRAINT fk_pengeluaran_kategori FOREIGN KEY (id_kategori)
        REFERENCES kategori_pengeluaran(id_kategori),
    CONSTRAINT fk_pengeluaran_metode FOREIGN KEY (id_metode)
        REFERENCES metode_pembayaran(id_metode),
    CONSTRAINT ck_pengeluaran_jumlah CHECK (jumlah > 0)
);

-- 8) Transfer antar-rekening milik pengguna yang sama (mis. tarik tunai)
CREATE TABLE transfer_rekening (
    id_transfer         INT AUTO_INCREMENT PRIMARY KEY,
    id_rekening_asal    INT NOT NULL,
    id_rekening_tujuan  INT NOT NULL,
    jumlah              DECIMAL(12,2) NOT NULL,
    tanggal             DATE NOT NULL,
    keterangan          VARCHAR(200) NULL,
    CONSTRAINT fk_transfer_asal FOREIGN KEY (id_rekening_asal)
        REFERENCES rekening(id_rekening),
    CONSTRAINT fk_transfer_tujuan FOREIGN KEY (id_rekening_tujuan)
        REFERENCES rekening(id_rekening),
    CONSTRAINT ck_transfer_jumlah CHECK (jumlah > 0),
    CONSTRAINT ck_transfer_beda CHECK (id_rekening_asal <> id_rekening_tujuan)
);

-- =====================================================================
-- BAGIAN 1. DDL — TABEL PERENCANAAN & LAPORAN
-- =====================================================================

-- 9) Anggaran bulanan per kategori. periode = tanggal 1 bulan tersebut.
CREATE TABLE anggaran (
    id_anggaran     INT AUTO_INCREMENT PRIMARY KEY,
    id_pengguna     INT NOT NULL,
    id_kategori     INT NOT NULL,
    periode         DATE NOT NULL,
    batas_anggaran  DECIMAL(12,2) NOT NULL,
    CONSTRAINT fk_anggaran_pengguna FOREIGN KEY (id_pengguna)
        REFERENCES pengguna(id_pengguna) ON DELETE CASCADE,
    CONSTRAINT fk_anggaran_kategori FOREIGN KEY (id_kategori)
        REFERENCES kategori_pengeluaran(id_kategori),
    CONSTRAINT uq_anggaran UNIQUE (id_pengguna, id_kategori, periode),
    CONSTRAINT ck_anggaran_batas   CHECK (batas_anggaran > 0),
    CONSTRAINT ck_anggaran_periode CHECK (DAY(periode) = 1)
);

-- 10) Target keuangan (tujuan menabung)
CREATE TABLE target_keuangan (
    id_target       INT AUTO_INCREMENT PRIMARY KEY,
    id_pengguna     INT NOT NULL,
    nama_target     VARCHAR(100) NOT NULL,
    nominal_target  DECIMAL(12,2) NOT NULL,
    tanggal_mulai   DATE NOT NULL,
    tenggat         DATE NOT NULL,
    status          ENUM('berjalan','tercapai','dibatalkan') NOT NULL DEFAULT 'berjalan',
    CONSTRAINT fk_target_pengguna FOREIGN KEY (id_pengguna)
        REFERENCES pengguna(id_pengguna) ON DELETE CASCADE,
    CONSTRAINT ck_target_nominal CHECK (nominal_target > 0),
    CONSTRAINT ck_target_tenggat CHECK (tenggat > tanggal_mulai)
);

-- 11) Setoran tabungan ke sebuah target (uang dipindah dari rekening)
CREATE TABLE tabungan (
    id_tabungan  INT AUTO_INCREMENT PRIMARY KEY,
    id_target    INT NOT NULL,
    id_rekening  INT NOT NULL,
    jumlah       DECIMAL(12,2) NOT NULL,
    tanggal      DATE NOT NULL,
    CONSTRAINT fk_tabungan_target FOREIGN KEY (id_target)
        REFERENCES target_keuangan(id_target) ON DELETE CASCADE,
    CONSTRAINT fk_tabungan_rekening FOREIGN KEY (id_rekening)
        REFERENCES rekening(id_rekening),
    CONSTRAINT ck_tabungan_jumlah CHECK (jumlah > 0)
);

-- 12) Laporan bulanan (snapshot hasil stored procedure).
--     Redundansi terkendali: disimpan agar riwayat laporan tidak berubah.
CREATE TABLE laporan_bulanan (
    id_laporan         INT AUTO_INCREMENT PRIMARY KEY,
    id_pengguna        INT NOT NULL,
    periode            DATE NOT NULL,
    total_pemasukan    DECIMAL(12,2) NOT NULL DEFAULT 0,
    total_pengeluaran  DECIMAL(12,2) NOT NULL DEFAULT 0,
    total_tabungan     DECIMAL(12,2) NOT NULL DEFAULT 0,
    selisih            DECIMAL(12,2) AS (total_pemasukan - total_pengeluaran) STORED,
    kategori_terbesar  VARCHAR(50) NULL,
    dibuat_pada        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_laporan_pengguna FOREIGN KEY (id_pengguna)
        REFERENCES pengguna(id_pengguna) ON DELETE CASCADE,
    CONSTRAINT uq_laporan UNIQUE (id_pengguna, periode)
);

-- 13) Notifikasi anggaran (diisi otomatis oleh trigger)
CREATE TABLE notifikasi (
    id_notifikasi  INT AUTO_INCREMENT PRIMARY KEY,
    id_pengguna    INT NOT NULL,
    id_anggaran    INT NULL,
    pesan          VARCHAR(255) NOT NULL,
    dibuat_pada    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    sudah_dibaca   BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_notifikasi_pengguna FOREIGN KEY (id_pengguna)
        REFERENCES pengguna(id_pengguna) ON DELETE CASCADE,
    CONSTRAINT fk_notifikasi_anggaran FOREIGN KEY (id_anggaran)
        REFERENCES anggaran(id_anggaran) ON DELETE SET NULL
);

-- =====================================================================
-- BAGIAN 2. PHYSICAL DESIGN — INDEX
-- Workload utama: riwayat & rekap pengeluaran per rekening per bulan,
-- rekap per kategori, dan cek anggaran di trigger. Kolom di WHERE/JOIN
-- dengan kondisi rentang tanggal dijadikan composite index.
-- =====================================================================
CREATE INDEX idx_pengeluaran_rek_tgl  ON pengeluaran (id_rekening, tanggal);
CREATE INDEX idx_pengeluaran_kat_tgl  ON pengeluaran (id_kategori, tanggal);
CREATE INDEX idx_pemasukan_rek_tgl    ON pemasukan (id_rekening, tanggal);
CREATE INDEX idx_tabungan_target      ON tabungan (id_target, tanggal);
CREATE INDEX idx_notifikasi_belum     ON notifikasi (id_pengguna, sudah_dibaca);

-- =====================================================================
-- BAGIAN 3. ADVANCED SQL — FUNCTION
-- =====================================================================
DELIMITER $$

-- Total pengeluaran seorang pengguna pada bulan tertentu
CREATE FUNCTION fn_total_pengeluaran(p_id_pengguna INT, p_periode DATE)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(12,2);
    SELECT COALESCE(SUM(pg.jumlah), 0) INTO v_total
    FROM pengeluaran pg
    JOIN rekening r ON r.id_rekening = pg.id_rekening
    WHERE r.id_pengguna = p_id_pengguna
      AND pg.tanggal >= p_periode
      AND pg.tanggal <  p_periode + INTERVAL 1 MONTH;
    RETURN v_total;
END $$

-- Sisa anggaran (boleh negatif = sudah melebihi batas)
CREATE FUNCTION fn_sisa_anggaran(p_id_anggaran INT)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_batas DECIMAL(12,2);
    DECLARE v_terpakai DECIMAL(12,2);
    SELECT a.batas_anggaran, COALESCE(SUM(pg.jumlah), 0)
      INTO v_batas, v_terpakai
    FROM anggaran a
    JOIN rekening r ON r.id_pengguna = a.id_pengguna
    LEFT JOIN pengeluaran pg
           ON pg.id_rekening = r.id_rekening
          AND pg.id_kategori = a.id_kategori
          AND pg.tanggal >= a.periode
          AND pg.tanggal <  a.periode + INTERVAL 1 MONTH
    WHERE a.id_anggaran = p_id_anggaran
    GROUP BY a.id_anggaran, a.batas_anggaran;
    RETURN v_batas - v_terpakai;
END $$

-- =====================================================================
-- BAGIAN 3. ADVANCED SQL — TRIGGER
-- Menjaga saldo rekening selalu sesuai dengan transaksi.
-- =====================================================================

-- Pemasukan menambah saldo
CREATE TRIGGER trg_pemasukan_ai AFTER INSERT ON pemasukan
FOR EACH ROW
BEGIN
    UPDATE rekening SET saldo = saldo + NEW.jumlah
    WHERE id_rekening = NEW.id_rekening;
END $$

CREATE TRIGGER trg_pemasukan_ad AFTER DELETE ON pemasukan
FOR EACH ROW
BEGIN
    UPDATE rekening SET saldo = saldo - OLD.jumlah
    WHERE id_rekening = OLD.id_rekening;
END $$

-- Tolak pengeluaran bila saldo tidak cukup
CREATE TRIGGER trg_pengeluaran_bi BEFORE INSERT ON pengeluaran
FOR EACH ROW
BEGIN
    DECLARE v_saldo DECIMAL(12,2);
    SELECT saldo INTO v_saldo FROM rekening WHERE id_rekening = NEW.id_rekening;
    IF v_saldo < NEW.jumlah THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Saldo rekening tidak cukup untuk pengeluaran ini';
    END IF;
END $$

-- Kurangi saldo + kirim notifikasi bila anggaran mencapai 80% / terlampaui
CREATE TRIGGER trg_pengeluaran_ai AFTER INSERT ON pengeluaran
FOR EACH ROW
BEGIN
    DECLARE v_pengguna INT;
    DECLARE v_anggaran INT;
    DECLARE v_batas DECIMAL(12,2);
    DECLARE v_total DECIMAL(12,2);
    DECLARE v_kategori VARCHAR(50);
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_anggaran = NULL;

    UPDATE rekening SET saldo = saldo - NEW.jumlah
    WHERE id_rekening = NEW.id_rekening;

    SELECT id_pengguna INTO v_pengguna FROM rekening WHERE id_rekening = NEW.id_rekening;

    SELECT a.id_anggaran, a.batas_anggaran, k.nama_kategori
      INTO v_anggaran, v_batas, v_kategori
    FROM anggaran a
    JOIN kategori_pengeluaran k ON k.id_kategori = a.id_kategori
    WHERE a.id_pengguna = v_pengguna
      AND a.id_kategori = NEW.id_kategori
      AND a.periode = DATE_FORMAT(NEW.tanggal, '%Y-%m-01')
    LIMIT 1;

    IF v_anggaran IS NOT NULL THEN
        SELECT COALESCE(SUM(pg.jumlah), 0) INTO v_total
        FROM pengeluaran pg
        JOIN rekening r ON r.id_rekening = pg.id_rekening
        WHERE r.id_pengguna = v_pengguna
          AND pg.id_kategori = NEW.id_kategori
          AND pg.tanggal >= DATE_FORMAT(NEW.tanggal, '%Y-%m-01')
          AND pg.tanggal <  DATE_FORMAT(NEW.tanggal, '%Y-%m-01') + INTERVAL 1 MONTH;

        IF v_total > v_batas AND v_total - NEW.jumlah <= v_batas THEN
            INSERT INTO notifikasi (id_pengguna, id_anggaran, pesan, dibuat_pada)
            VALUES (v_pengguna, v_anggaran,
                    CONCAT('Anggaran ', v_kategori, ' bulan ini sudah TERLAMPAUI (Rp',
                           FORMAT(v_total, 0), ' dari Rp', FORMAT(v_batas, 0), ').'),
                    NEW.tanggal);
        ELSEIF v_total >= 0.8 * v_batas AND v_total - NEW.jumlah < 0.8 * v_batas THEN
            INSERT INTO notifikasi (id_pengguna, id_anggaran, pesan, dibuat_pada)
            VALUES (v_pengguna, v_anggaran,
                    CONCAT('Pengeluaran ', v_kategori, ' sudah mencapai 80% anggaran (Rp',
                           FORMAT(v_total, 0), ' dari Rp', FORMAT(v_batas, 0), ').'),
                    NEW.tanggal);
        END IF;
    END IF;
END $$

-- Koreksi data pengeluaran: kembalikan saldo lama, kurangi saldo baru
CREATE TRIGGER trg_pengeluaran_au AFTER UPDATE ON pengeluaran
FOR EACH ROW
BEGIN
    UPDATE rekening SET saldo = saldo + OLD.jumlah WHERE id_rekening = OLD.id_rekening;
    UPDATE rekening SET saldo = saldo - NEW.jumlah WHERE id_rekening = NEW.id_rekening;
END $$

CREATE TRIGGER trg_pengeluaran_ad AFTER DELETE ON pengeluaran
FOR EACH ROW
BEGIN
    UPDATE rekening SET saldo = saldo + OLD.jumlah WHERE id_rekening = OLD.id_rekening;
END $$

-- Setoran tabungan: rekening harus milik pemilik target, saldo cukup,
-- dan target masih berjalan
CREATE TRIGGER trg_tabungan_bi BEFORE INSERT ON tabungan
FOR EACH ROW
BEGIN
    DECLARE v_pemilik_rek INT;
    DECLARE v_pemilik_target INT;
    DECLARE v_saldo DECIMAL(12,2);
    DECLARE v_status VARCHAR(20);

    SELECT id_pengguna, saldo INTO v_pemilik_rek, v_saldo
    FROM rekening WHERE id_rekening = NEW.id_rekening;
    SELECT id_pengguna, status INTO v_pemilik_target, v_status
    FROM target_keuangan WHERE id_target = NEW.id_target;

    IF v_pemilik_rek <> v_pemilik_target THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Rekening dan target harus milik pengguna yang sama';
    ELSEIF v_status <> 'berjalan' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Target sudah tidak aktif';
    ELSEIF v_saldo < NEW.jumlah THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Saldo rekening tidak cukup untuk menabung';
    END IF;
END $$

-- Setelah menabung: kurangi saldo, tandai target tercapai bila sudah penuh
CREATE TRIGGER trg_tabungan_ai AFTER INSERT ON tabungan
FOR EACH ROW
BEGIN
    UPDATE rekening SET saldo = saldo - NEW.jumlah
    WHERE id_rekening = NEW.id_rekening;

    UPDATE target_keuangan t
    SET t.status = 'tercapai'
    WHERE t.id_target = NEW.id_target
      AND (SELECT SUM(jumlah) FROM tabungan WHERE id_target = NEW.id_target)
          >= t.nominal_target;
END $$

-- =====================================================================
-- BAGIAN 3. ADVANCED SQL — STORED PROCEDURE
-- =====================================================================

-- Transfer saldo antar-rekening dalam SATU transaksi (atomicity).
-- SELECT ... FOR UPDATE memasang exclusive lock (Strict 2PL di InnoDB)
-- sehingga dua transfer bersamaan dari rekening yang sama tidak bisa
-- membaca saldo yang sama (mencegah lost update).
CREATE PROCEDURE sp_transfer_saldo(
    IN p_asal INT, IN p_tujuan INT, IN p_jumlah DECIMAL(12,2),
    IN p_tanggal DATE, IN p_keterangan VARCHAR(200))
BEGIN
    DECLARE v_saldo DECIMAL(12,2);
    DECLARE v_pemilik_asal INT;
    DECLARE v_pemilik_tujuan INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        SELECT saldo, id_pengguna INTO v_saldo, v_pemilik_asal
        FROM rekening WHERE id_rekening = p_asal FOR UPDATE;

        SELECT id_pengguna INTO v_pemilik_tujuan
        FROM rekening WHERE id_rekening = p_tujuan FOR UPDATE;

        IF v_pemilik_asal IS NULL OR v_pemilik_tujuan IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rekening tidak ditemukan';
        END IF;
        IF v_pemilik_asal <> v_pemilik_tujuan THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Transfer hanya boleh antar-rekening milik sendiri';
        END IF;
        IF v_saldo < p_jumlah THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Saldo rekening asal tidak cukup';
        END IF;

        UPDATE rekening SET saldo = saldo - p_jumlah WHERE id_rekening = p_asal;
        UPDATE rekening SET saldo = saldo + p_jumlah WHERE id_rekening = p_tujuan;

        INSERT INTO transfer_rekening
            (id_rekening_asal, id_rekening_tujuan, jumlah, tanggal, keterangan)
        VALUES (p_asal, p_tujuan, p_jumlah, p_tanggal, p_keterangan);
    COMMIT;
END $$

-- Membuat / memperbarui laporan bulanan seorang pengguna
CREATE PROCEDURE sp_buat_laporan_bulanan(IN p_id_pengguna INT, IN p_periode DATE)
BEGIN
    DECLARE v_masuk DECIMAL(12,2);
    DECLARE v_keluar DECIMAL(12,2);
    DECLARE v_tabung DECIMAL(12,2);
    DECLARE v_kat VARCHAR(50);
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_kat = NULL;

    SELECT COALESCE(SUM(pm.jumlah), 0) INTO v_masuk
    FROM pemasukan pm JOIN rekening r ON r.id_rekening = pm.id_rekening
    WHERE r.id_pengguna = p_id_pengguna
      AND pm.tanggal >= p_periode AND pm.tanggal < p_periode + INTERVAL 1 MONTH;

    SET v_keluar = fn_total_pengeluaran(p_id_pengguna, p_periode);

    SELECT COALESCE(SUM(tb.jumlah), 0) INTO v_tabung
    FROM tabungan tb JOIN target_keuangan t ON t.id_target = tb.id_target
    WHERE t.id_pengguna = p_id_pengguna
      AND tb.tanggal >= p_periode AND tb.tanggal < p_periode + INTERVAL 1 MONTH;

    SELECT k.nama_kategori INTO v_kat
    FROM pengeluaran pg
    JOIN rekening r ON r.id_rekening = pg.id_rekening
    JOIN kategori_pengeluaran k ON k.id_kategori = pg.id_kategori
    WHERE r.id_pengguna = p_id_pengguna
      AND pg.tanggal >= p_periode AND pg.tanggal < p_periode + INTERVAL 1 MONTH
    GROUP BY k.id_kategori, k.nama_kategori
    ORDER BY SUM(pg.jumlah) DESC
    LIMIT 1;

    INSERT INTO laporan_bulanan
        (id_pengguna, periode, total_pemasukan, total_pengeluaran,
         total_tabungan, kategori_terbesar)
    VALUES (p_id_pengguna, p_periode, v_masuk, v_keluar, v_tabung, v_kat)
    ON DUPLICATE KEY UPDATE
        total_pemasukan   = VALUES(total_pemasukan),
        total_pengeluaran = VALUES(total_pengeluaran),
        total_tabungan    = VALUES(total_tabungan),
        kategori_terbesar = VALUES(kategori_terbesar),
        dibuat_pada       = CURRENT_TIMESTAMP;
END $$

-- Rekap pengeluaran per kategori vs anggaran untuk satu pengguna & bulan
CREATE PROCEDURE sp_rekap_kategori(IN p_id_pengguna INT, IN p_periode DATE)
BEGIN
    SELECT k.nama_kategori,
           COALESCE(SUM(pg.jumlah), 0)            AS total_pengeluaran,
           a.batas_anggaran,
           a.batas_anggaran - COALESCE(SUM(pg.jumlah), 0) AS sisa
    FROM kategori_pengeluaran k
    LEFT JOIN anggaran a
           ON a.id_kategori = k.id_kategori
          AND a.id_pengguna = p_id_pengguna
          AND a.periode = p_periode
    LEFT JOIN (pengeluaran pg JOIN rekening r ON r.id_rekening = pg.id_rekening)
           ON pg.id_kategori = k.id_kategori
          AND r.id_pengguna = p_id_pengguna
          AND pg.tanggal >= p_periode
          AND pg.tanggal <  p_periode + INTERVAL 1 MONTH
    GROUP BY k.id_kategori, k.nama_kategori, a.batas_anggaran
    HAVING total_pengeluaran > 0 OR a.batas_anggaran IS NOT NULL
    ORDER BY total_pengeluaran DESC;
END $$

DELIMITER ;

-- =====================================================================
-- BAGIAN 3. VIEW
-- =====================================================================

-- Riwayat pengeluaran lengkap (siap dibaca)
CREATE VIEW v_pengeluaran_detail AS
SELECT pg.id_pengeluaran, u.id_pengguna, u.nama_lengkap, u.status_tinggal,
       pg.tanggal, k.nama_kategori, k.jenis_kebutuhan,
       r.nama_rekening, m.nama_metode, pg.jumlah, pg.keterangan
FROM pengeluaran pg
JOIN rekening r             ON r.id_rekening = pg.id_rekening
JOIN pengguna u             ON u.id_pengguna = r.id_pengguna
JOIN kategori_pengeluaran k ON k.id_kategori = pg.id_kategori
JOIN metode_pembayaran m    ON m.id_metode   = pg.id_metode;

-- Status setiap anggaran: terpakai, sisa, persentase
CREATE VIEW v_status_anggaran AS
SELECT a.id_anggaran, u.nama_lengkap, a.periode, k.nama_kategori,
       a.batas_anggaran,
       COALESCE(SUM(pg.jumlah), 0) AS terpakai,
       a.batas_anggaran - COALESCE(SUM(pg.jumlah), 0) AS sisa,
       ROUND(COALESCE(SUM(pg.jumlah), 0) / a.batas_anggaran * 100, 1) AS persen,
       CASE
           WHEN COALESCE(SUM(pg.jumlah), 0) > a.batas_anggaran THEN 'TERLAMPAUI'
           WHEN COALESCE(SUM(pg.jumlah), 0) >= 0.8 * a.batas_anggaran THEN 'WASPADA'
           ELSE 'AMAN'
       END AS status
FROM anggaran a
JOIN pengguna u             ON u.id_pengguna = a.id_pengguna
JOIN kategori_pengeluaran k ON k.id_kategori = a.id_kategori
LEFT JOIN (pengeluaran pg JOIN rekening r ON r.id_rekening = pg.id_rekening)
       ON r.id_pengguna = a.id_pengguna
      AND pg.id_kategori = a.id_kategori
      AND pg.tanggal >= a.periode
      AND pg.tanggal <  a.periode + INTERVAL 1 MONTH
GROUP BY a.id_anggaran, u.nama_lengkap, a.periode, k.nama_kategori, a.batas_anggaran;

-- Total saldo semua rekening per pengguna
CREATE VIEW v_saldo_pengguna AS
SELECT u.id_pengguna, u.nama_lengkap, COUNT(r.id_rekening) AS jumlah_rekening,
       COALESCE(SUM(r.saldo), 0) AS total_saldo
FROM pengguna u
LEFT JOIN rekening r ON r.id_pengguna = u.id_pengguna
GROUP BY u.id_pengguna, u.nama_lengkap;

-- =====================================================================
-- BAGIAN 4. DML — DATA CONTOH
-- Urutan insert: master -> pemasukan -> transfer -> anggaran ->
-- pengeluaran -> target & tabungan. Saldo rekening di bawah adalah
-- SALDO AWAL; trigger dan procedure memperbaruinya otomatis.
-- Periode data: Oktober 2026 dan 1-24 November 2026.
-- =====================================================================

INSERT INTO metode_pembayaran (id_metode, nama_metode) VALUES
    (1, 'Tunai'),
    (2, 'QRIS'),
    (3, 'Transfer Bank'),
    (4, 'Kartu Debit'),
    (5, 'E-Wallet');

INSERT INTO kategori_pengeluaran (id_kategori, nama_kategori, jenis_kebutuhan) VALUES
    (1, 'Makan & Minum', 'pokok'),
    (2, 'Transportasi', 'pokok'),
    (3, 'Sewa Kost', 'pokok'),
    (4, 'Kebutuhan Harian', 'pokok'),
    (5, 'Kesehatan', 'pokok'),
    (6, 'Pulsa & Kuota', 'sekunder'),
    (7, 'Laundry', 'sekunder'),
    (8, 'Perlengkapan Kuliah', 'sekunder'),
    (9, 'Jajan & Kopi', 'keinginan'),
    (10, 'Hiburan', 'keinginan'),
    (11, 'Belanja Online', 'keinginan');

INSERT INTO sumber_pemasukan (id_sumber, nama_sumber) VALUES
    (1, 'Kiriman Orang Tua'),
    (2, 'Uang Saku Mingguan'),
    (3, 'Beasiswa'),
    (4, 'Kerja Part-time'),
    (5, 'Freelance'),
    (6, 'Hadiah / Lainnya');

INSERT INTO pengguna (id_pengguna, nama_lengkap, email, no_hp, universitas, status_tinggal, tanggal_daftar) VALUES
    (1, 'Alya Putri Ramadhani', 'alya.putri@example.com', '081234560001', 'BINUS University @Malang', 'kost', '2026-09-25'),
    (2, 'Bima Aditya Santoso', 'bima.aditya@example.com', '081234560002', 'Universitas Brawijaya', 'tidak_kost', '2026-09-26'),
    (3, 'Citra Ayu Lestari', 'citra.ayu@example.com', '081234560003', 'Universitas Negeri Malang', 'kost', '2026-09-26'),
    (4, 'Dimas Prasetyo', 'dimas.prasetyo@example.com', '081234560004', 'BINUS University @Malang', 'kost', '2026-09-27'),
    (5, 'Eka Wulandari', 'eka.wulandari@example.com', NULL, 'Universitas Brawijaya', 'tidak_kost', '2026-09-28'),
    (6, 'Farhan Maulana Hakim', 'farhan.hakim@example.com', '081234560006', 'BINUS University @Malang', 'kost', '2026-09-29');

INSERT INTO rekening (id_rekening, id_pengguna, nama_rekening, jenis_rekening, saldo) VALUES
    (1, 1, 'Dompet Tunai', 'tunai', 150000),
    (2, 1, 'GoPay', 'e-wallet', 50000),
    (3, 1, 'BCA', 'bank', 400000),
    (4, 2, 'Dompet Tunai', 'tunai', 100000),
    (5, 2, 'OVO', 'e-wallet', 30000),
    (6, 3, 'Dompet Tunai', 'tunai', 80000),
    (7, 3, 'BRI', 'bank', 250000),
    (8, 3, 'DANA', 'e-wallet', 20000),
    (9, 4, 'Dompet Tunai', 'tunai', 120000),
    (10, 4, 'BNI', 'bank', 300000),
    (11, 5, 'Dompet Tunai', 'tunai', 60000),
    (12, 5, 'ShopeePay', 'e-wallet', 40000),
    (13, 6, 'Dompet Tunai', 'tunai', 100000),
    (14, 6, 'Mandiri', 'bank', 500000),
    (15, 6, 'GoPay', 'e-wallet', 25000);

-- Pemasukan (trigger trg_pemasukan_ai menambah saldo)
INSERT INTO pemasukan (id_rekening, id_sumber, jumlah, tanggal, keterangan) VALUES
    (3, 1, 2500000, '2026-10-01', 'Kiriman bulanan'),
    (7, 1, 2200000, '2026-10-01', 'Kiriman bulanan'),
    (10, 1, 2000000, '2026-10-01', 'Kiriman bulanan'),
    (14, 1, 2800000, '2026-10-01', 'Kiriman bulanan'),
    (5, 1, 200000, '2026-10-02', 'Top-up dari orang tua'),
    (12, 1, 150000, '2026-10-02', 'Top-up dari orang tua'),
    (4, 2, 300000, '2026-10-05', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-10-05', 'Uang saku mingguan'),
    (7, 3, 1000000, '2026-10-10', 'Pencairan beasiswa semester ganjil'),
    (4, 2, 300000, '2026-10-12', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-10-12', 'Uang saku mingguan'),
    (5, 5, 400000, '2026-10-18', 'Desain poster acara'),
    (4, 2, 300000, '2026-10-19', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-10-19', 'Uang saku mingguan'),
    (10, 4, 750000, '2026-10-25', 'Gaji barista part-time'),
    (4, 2, 300000, '2026-10-26', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-10-26', 'Uang saku mingguan'),
    (3, 1, 2500000, '2026-11-01', 'Kiriman bulanan'),
    (7, 1, 2200000, '2026-11-01', 'Kiriman bulanan'),
    (10, 1, 2000000, '2026-11-01', 'Kiriman bulanan'),
    (14, 1, 2800000, '2026-11-01', 'Kiriman bulanan'),
    (4, 2, 300000, '2026-11-02', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-11-02', 'Uang saku mingguan'),
    (5, 1, 200000, '2026-11-02', 'Top-up dari orang tua'),
    (12, 1, 150000, '2026-11-02', 'Top-up dari orang tua'),
    (15, 6, 100000, '2026-11-08', 'Hadiah lomba'),
    (4, 2, 300000, '2026-11-09', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-11-09', 'Uang saku mingguan'),
    (5, 5, 350000, '2026-11-15', 'Desain logo UMKM'),
    (4, 2, 300000, '2026-11-16', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-11-16', 'Uang saku mingguan'),
    (4, 2, 300000, '2026-11-23', 'Uang saku mingguan'),
    (11, 2, 250000, '2026-11-23', 'Uang saku mingguan');

-- Transfer antar-rekening lewat stored procedure (transaksi atomik)
CALL sp_transfer_saldo(3, 1, 300000, '2026-10-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(7, 6, 300000, '2026-10-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(10, 9, 400000, '2026-10-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(14, 13, 250000, '2026-10-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(3, 2, 700000, '2026-10-05', 'Top-up e-wallet');
CALL sp_transfer_saldo(7, 8, 500000, '2026-10-05', 'Top-up e-wallet');
CALL sp_transfer_saldo(11, 12, 350000, '2026-10-05', 'Top-up e-wallet di minimarket');
CALL sp_transfer_saldo(14, 15, 900000, '2026-10-05', 'Top-up e-wallet');
CALL sp_transfer_saldo(3, 1, 300000, '2026-10-16', 'Tarik tunai ATM');
CALL sp_transfer_saldo(7, 6, 300000, '2026-10-16', 'Tarik tunai ATM');
CALL sp_transfer_saldo(10, 9, 400000, '2026-10-16', 'Tarik tunai ATM');
CALL sp_transfer_saldo(14, 13, 250000, '2026-10-16', 'Tarik tunai ATM');
CALL sp_transfer_saldo(3, 1, 300000, '2026-11-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(7, 6, 300000, '2026-11-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(10, 9, 400000, '2026-11-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(14, 13, 250000, '2026-11-02', 'Tarik tunai ATM');
CALL sp_transfer_saldo(3, 2, 700000, '2026-11-05', 'Top-up e-wallet');
CALL sp_transfer_saldo(7, 8, 500000, '2026-11-05', 'Top-up e-wallet');
CALL sp_transfer_saldo(11, 12, 350000, '2026-11-05', 'Top-up e-wallet di minimarket');
CALL sp_transfer_saldo(14, 15, 900000, '2026-11-05', 'Top-up e-wallet');
CALL sp_transfer_saldo(3, 1, 300000, '2026-11-14', 'Tarik tunai ATM');
CALL sp_transfer_saldo(7, 6, 300000, '2026-11-14', 'Tarik tunai ATM');
CALL sp_transfer_saldo(10, 9, 400000, '2026-11-14', 'Tarik tunai ATM');
CALL sp_transfer_saldo(14, 13, 250000, '2026-11-14', 'Tarik tunai ATM');

-- Anggaran bulanan (diinsert sebelum pengeluaran agar trigger notifikasi bekerja)
INSERT INTO anggaran (id_anggaran, id_pengguna, id_kategori, periode, batas_anggaran) VALUES
    (1, 1, 1, '2026-10-01', 650000),
    (2, 1, 2, '2026-10-01', 120000),
    (3, 1, 9, '2026-10-01', 400000),
    (4, 1, 10, '2026-10-01', 150000),
    (5, 1, 11, '2026-10-01', 250000),
    (6, 2, 1, '2026-10-01', 300000),
    (7, 2, 2, '2026-10-01', 200000),
    (8, 2, 9, '2026-10-01', 250000),
    (9, 2, 10, '2026-10-01', 100000),
    (10, 3, 1, '2026-10-01', 550000),
    (11, 3, 2, '2026-10-01', 100000),
    (12, 3, 9, '2026-10-01', 200000),
    (13, 3, 11, '2026-10-01', 150000),
    (14, 4, 1, '2026-10-01', 500000),
    (15, 4, 2, '2026-10-01', 100000),
    (16, 4, 9, '2026-10-01', 200000),
    (17, 4, 10, '2026-10-01', 100000),
    (18, 5, 1, '2026-10-01', 250000),
    (19, 5, 2, '2026-10-01', 180000),
    (20, 5, 9, '2026-10-01', 180000),
    (21, 6, 1, '2026-10-01', 600000),
    (22, 6, 2, '2026-10-01', 120000),
    (23, 6, 9, '2026-10-01', 250000),
    (24, 6, 10, '2026-10-01', 250000),
    (25, 6, 11, '2026-10-01', 200000),
    (26, 1, 1, '2026-11-01', 650000),
    (27, 1, 2, '2026-11-01', 120000),
    (28, 1, 9, '2026-11-01', 400000),
    (29, 1, 10, '2026-11-01', 150000),
    (30, 1, 11, '2026-11-01', 250000),
    (31, 2, 1, '2026-11-01', 300000),
    (32, 2, 2, '2026-11-01', 200000),
    (33, 2, 9, '2026-11-01', 250000),
    (34, 2, 10, '2026-11-01', 100000),
    (35, 3, 1, '2026-11-01', 550000),
    (36, 3, 2, '2026-11-01', 100000),
    (37, 3, 9, '2026-11-01', 200000),
    (38, 3, 11, '2026-11-01', 150000),
    (39, 4, 1, '2026-11-01', 500000),
    (40, 4, 2, '2026-11-01', 100000),
    (41, 4, 9, '2026-11-01', 200000),
    (42, 4, 10, '2026-11-01', 100000),
    (43, 5, 1, '2026-11-01', 250000),
    (44, 5, 2, '2026-11-01', 180000),
    (45, 5, 9, '2026-11-01', 180000),
    (46, 6, 1, '2026-11-01', 600000),
    (47, 6, 2, '2026-11-01', 120000),
    (48, 6, 9, '2026-11-01', 250000),
    (49, 6, 10, '2026-11-01', 250000),
    (50, 6, 11, '2026-11-01', 200000);

-- Pengeluaran (trigger mengurangi saldo & membuat notifikasi anggaran)
INSERT INTO pengeluaran (id_rekening, id_kategori, id_metode, jumlah, tanggal, keterangan) VALUES
    (1, 2, 1, 15500, '2026-10-01', 'Angkot'),
    (4, 8, 1, 29000, '2026-10-01', 'Print tugas'),
    (8, 9, 2, 17000, '2026-10-01', 'Camilan'),
    (12, 9, 2, 31500, '2026-10-01', 'Boba'),
    (15, 4, 2, 60500, '2026-10-01', 'Belanja minimarket'),
    (15, 9, 2, 25500, '2026-10-01', 'Kopi susu'),
    (15, 9, 2, 25000, '2026-10-01', 'Boba'),
    (1, 4, 1, 87000, '2026-10-02', 'Sabun & sampo'),
    (2, 9, 2, 15000, '2026-10-02', 'Boba'),
    (5, 8, 2, 9500, '2026-10-02', 'Beli buku catatan'),
    (9, 9, 1, 32500, '2026-10-02', 'Croissant kafe'),
    (11, 1, 1, 33000, '2026-10-02', 'Makan malam'),
    (11, 4, 1, 54500, '2026-10-02', 'Galon air'),
    (3, 3, 3, 1100000, '2026-10-03', 'Bayar kost bulan ini'),
    (1, 1, 1, 25500, '2026-10-03', 'Sarapan nasi pecel'),
    (7, 3, 3, 900000, '2026-10-03', 'Bayar kost bulan ini'),
    (10, 3, 3, 850000, '2026-10-03', 'Bayar kost bulan ini'),
    (14, 3, 3, 1250000, '2026-10-03', 'Bayar kost bulan ini'),
    (15, 2, 5, 13000, '2026-10-03', 'Ojol ke kampus'),
    (8, 9, 2, 35000, '2026-10-04', 'Es teh & gorengan'),
    (8, 10, 2, 37500, '2026-10-04', 'Karaoke'),
    (11, 1, 1, 31000, '2026-10-04', 'Makan siang warteg'),
    (12, 10, 2, 38000, '2026-10-04', 'Karaoke'),
    (13, 7, 1, 30000, '2026-10-04', 'Laundry kiloan'),
    (15, 6, 2, 85500, '2026-10-04', 'Paket kuota bulanan'),
    (13, 9, 1, 35000, '2026-10-04', 'Croissant kafe'),
    (2, 4, 2, 65000, '2026-10-05', 'Tisu & detergen'),
    (5, 1, 2, 33500, '2026-10-05', 'Sarapan nasi pecel'),
    (9, 1, 1, 16000, '2026-10-05', 'Sarapan nasi pecel'),
    (9, 4, 1, 85000, '2026-10-05', 'Galon air'),
    (12, 9, 2, 32000, '2026-10-05', 'Boba'),
    (11, 9, 1, 32000, '2026-10-05', 'Es teh & gorengan'),
    (15, 1, 2, 21500, '2026-10-05', 'Makan malam'),
    (15, 1, 2, 23000, '2026-10-05', 'Sarapan nasi pecel'),
    (6, 1, 1, 26000, '2026-10-06', 'Ayam geprek'),
    (6, 8, 1, 32500, '2026-10-06', 'Print tugas'),
    (8, 9, 2, 25000, '2026-10-06', 'Martabak'),
    (9, 1, 1, 19000, '2026-10-06', 'Sarapan nasi pecel'),
    (2, 9, 2, 28500, '2026-10-07', 'Martabak'),
    (5, 2, 5, 23000, '2026-10-07', 'Parkir'),
    (9, 7, 1, 29500, '2026-10-07', 'Laundry kiloan'),
    (1, 7, 1, 34000, '2026-10-08', 'Laundry kiloan'),
    (1, 1, 1, 33000, '2026-10-08', 'Mie ayam'),
    (6, 9, 1, 18000, '2026-10-08', 'Kopi susu'),
    (13, 1, 1, 29500, '2026-10-08', 'Mie ayam'),
    (2, 8, 2, 39500, '2026-10-09', 'Jilid laporan'),
    (4, 2, 1, 36000, '2026-10-09', 'Parkir'),
    (9, 6, 1, 75500, '2026-10-09', 'Paket kuota bulanan'),
    (13, 7, 1, 26000, '2026-10-09', 'Laundry kiloan'),
    (15, 1, 2, 24500, '2026-10-09', 'Mie ayam'),
    (13, 1, 1, 28500, '2026-10-09', 'Ayam geprek'),
    (13, 1, 1, 25000, '2026-10-09', 'Mie ayam'),
    (15, 10, 2, 115500, '2026-10-09', 'Karaoke'),
    (2, 2, 5, 13500, '2026-10-10', 'Ojol ke kampus'),
    (6, 4, 1, 71000, '2026-10-10', 'Belanja minimarket'),
    (9, 1, 1, 18500, '2026-10-10', 'Mie ayam'),
    (11, 2, 1, 38500, '2026-10-10', 'Ojol pulang'),
    (11, 4, 1, 53500, '2026-10-10', 'Belanja minimarket'),
    (13, 4, 1, 52000, '2026-10-10', 'Tisu & detergen'),
    (5, 10, 2, 69500, '2026-10-11', 'Futsal bareng'),
    (10, 9, 2, 23000, '2026-10-11', 'Croissant kafe'),
    (11, 1, 1, 27000, '2026-10-11', 'Sarapan nasi pecel'),
    (13, 1, 1, 20000, '2026-10-11', 'Makan malam'),
    (15, 1, 2, 27500, '2026-10-11', 'Nasi goreng'),
    (13, 1, 1, 22000, '2026-10-11', 'Nasi goreng'),
    (15, 9, 2, 19000, '2026-10-11', 'Es teh & gorengan'),
    (15, 10, 2, 69500, '2026-10-11', 'Langganan streaming'),
    (2, 9, 2, 30500, '2026-10-12', 'Boba'),
    (4, 1, 1, 35000, '2026-10-12', 'Nasi goreng'),
    (6, 1, 1, 15500, '2026-10-12', 'Mie ayam'),
    (10, 10, 4, 75000, '2026-10-12', 'Langganan streaming'),
    (11, 1, 1, 24500, '2026-10-12', 'Sarapan nasi pecel'),
    (12, 9, 2, 17000, '2026-10-12', 'Martabak'),
    (13, 8, 1, 32000, '2026-10-12', 'Beli buku catatan'),
    (6, 5, 1, 32000, '2026-10-12', 'Obat flu'),
    (1, 1, 1, 21500, '2026-10-13', 'Ayam geprek'),
    (8, 1, 2, 17500, '2026-10-13', 'Ayam geprek'),
    (9, 7, 1, 34500, '2026-10-13', 'Laundry kiloan'),
    (12, 6, 2, 79000, '2026-10-13', 'Paket kuota bulanan'),
    (2, 1, 2, 18500, '2026-10-14', 'Sarapan nasi pecel'),
    (4, 4, 1, 40000, '2026-10-14', 'Galon air'),
    (6, 2, 1, 16000, '2026-10-14', 'Angkot'),
    (8, 1, 2, 25500, '2026-10-14', 'Sarapan nasi pecel'),
    (9, 1, 1, 15500, '2026-10-14', 'Sarapan nasi pecel'),
    (9, 1, 1, 26000, '2026-10-14', 'Makan malam'),
    (12, 2, 5, 40000, '2026-10-14', 'Ojol pulang'),
    (13, 1, 1, 26000, '2026-10-14', 'Mie ayam'),
    (15, 9, 2, 34500, '2026-10-14', 'Camilan'),
    (1, 1, 1, 24000, '2026-10-15', 'Nasi goreng'),
    (1, 1, 1, 26500, '2026-10-15', 'Makan malam'),
    (2, 11, 5, 141000, '2026-10-15', 'Kaos dari marketplace'),
    (4, 1, 1, 15000, '2026-10-15', 'Sarapan nasi pecel'),
    (5, 9, 2, 24500, '2026-10-15', 'Martabak'),
    (8, 1, 2, 24000, '2026-10-15', 'Nasi goreng'),
    (9, 7, 1, 32000, '2026-10-15', 'Laundry kiloan'),
    (12, 2, 5, 31000, '2026-10-15', 'Parkir'),
    (2, 9, 2, 37000, '2026-10-16', 'Camilan'),
    (4, 9, 1, 31000, '2026-10-16', 'Martabak'),
    (6, 1, 1, 31500, '2026-10-16', 'Makan malam'),
    (10, 9, 2, 22500, '2026-10-16', 'Kopi susu'),
    (1, 7, 1, 25000, '2026-10-17', 'Laundry kiloan'),
    (4, 9, 1, 33500, '2026-10-17', 'Boba'),
    (8, 2, 5, 22000, '2026-10-17', 'Ojol pulang'),
    (9, 9, 1, 36500, '2026-10-17', 'Boba'),
    (11, 9, 1, 18500, '2026-10-17', 'Croissant kafe'),
    (15, 2, 5, 20500, '2026-10-17', 'Ojol pulang'),
    (5, 1, 2, 19000, '2026-10-18', 'Nasi goreng'),
    (5, 11, 5, 77500, '2026-10-18', 'Sepatu diskon'),
    (6, 1, 1, 26000, '2026-10-18', 'Bakso'),
    (9, 1, 1, 21000, '2026-10-18', 'Makan siang warteg'),
    (11, 1, 1, 15500, '2026-10-18', 'Nasi goreng'),
    (13, 9, 1, 23500, '2026-10-18', 'Croissant kafe'),
    (15, 10, 2, 74000, '2026-10-18', 'Nonton bioskop'),
    (2, 7, 2, 32500, '2026-10-19', 'Laundry kiloan'),
    (1, 1, 1, 28000, '2026-10-19', 'Makan malam'),
    (8, 9, 2, 23500, '2026-10-19', 'Kopi susu'),
    (10, 1, 2, 25000, '2026-10-19', 'Makan siang warteg'),
    (9, 8, 1, 45000, '2026-10-19', 'Print tugas'),
    (15, 11, 5, 81500, '2026-10-19', 'Sepatu diskon'),
    (4, 1, 1, 18500, '2026-10-20', 'Makan siang warteg'),
    (6, 4, 1, 42000, '2026-10-20', 'Belanja minimarket'),
    (9, 1, 1, 20000, '2026-10-20', 'Makan siang warteg'),
    (15, 10, 2, 76000, '2026-10-20', 'Langganan streaming'),
    (9, 1, 1, 18000, '2026-10-20', NULL),
    (1, 6, 1, 78500, '2026-10-21', 'Paket kuota bulanan'),
    (6, 7, 1, 23000, '2026-10-21', 'Laundry kiloan'),
    (6, 7, 1, 20500, '2026-10-21', 'Laundry kiloan'),
    (9, 1, 1, 34000, '2026-10-21', 'Bakso'),
    (11, 2, 1, 21000, '2026-10-21', 'Ojol pulang'),
    (11, 8, 1, 43500, '2026-10-21', 'Jilid laporan'),
    (2, 10, 2, 65500, '2026-10-22', 'Nonton bioskop'),
    (4, 1, 1, 25000, '2026-10-22', 'Sarapan nasi pecel'),
    (8, 2, 5, 14500, '2026-10-22', 'Ojol pulang'),
    (9, 2, 1, 18500, '2026-10-22', 'Ojol ke kampus'),
    (9, 2, 1, 20000, '2026-10-22', 'Isi bensin'),
    (8, 2, 5, 19500, '2026-10-23', 'Ojol ke kampus'),
    (9, 2, 1, 23500, '2026-10-23', 'Parkir'),
    (9, 1, 1, 24000, '2026-10-23', 'Ayam geprek'),
    (9, 4, 1, 77000, '2026-10-23', 'Tisu & detergen'),
    (11, 1, 1, 19000, '2026-10-23', 'Bakso'),
    (6, 8, 1, 27500, '2026-10-24', 'Fotokopi modul'),
    (10, 9, 2, 39000, '2026-10-24', 'Martabak'),
    (13, 8, 1, 30500, '2026-10-24', 'Fotokopi modul'),
    (1, 2, 1, 24000, '2026-10-25', 'Angkot'),
    (8, 1, 2, 30500, '2026-10-25', 'Mie ayam'),
    (10, 1, 2, 22500, '2026-10-25', 'Makan malam'),
    (12, 9, 2, 35500, '2026-10-25', 'Kopi susu'),
    (1, 1, 1, 26000, '2026-10-26', 'Makan malam'),
    (2, 8, 2, 40000, '2026-10-26', 'Jilid laporan'),
    (4, 1, 1, 34500, '2026-10-26', 'Nasi goreng'),
    (4, 4, 1, 85000, '2026-10-26', 'Belanja minimarket'),
    (5, 6, 2, 87000, '2026-10-26', 'Paket kuota bulanan'),
    (5, 9, 2, 34500, '2026-10-26', 'Boba'),
    (6, 1, 1, 31500, '2026-10-26', 'Sarapan nasi pecel'),
    (6, 6, 1, 78000, '2026-10-26', 'Paket kuota bulanan'),
    (12, 8, 2, 27500, '2026-10-26', 'Fotokopi modul'),
    (1, 2, 1, 12000, '2026-10-27', 'Parkir'),
    (2, 9, 2, 39500, '2026-10-27', 'Camilan'),
    (5, 2, 5, 33500, '2026-10-27', 'Parkir'),
    (9, 9, 1, 36000, '2026-10-27', 'Kopi susu'),
    (15, 2, 5, 22500, '2026-10-27', 'Parkir'),
    (1, 1, 1, 15500, '2026-10-28', 'Bakso'),
    (6, 7, 1, 27000, '2026-10-28', 'Laundry kiloan'),
    (6, 1, 1, 18000, '2026-10-28', 'Nasi goreng'),
    (10, 11, 4, 147500, '2026-10-28', 'Casing HP'),
    (15, 7, 2, 21500, '2026-10-28', 'Laundry kiloan'),
    (1, 1, 1, 27500, '2026-10-29', 'Sarapan nasi pecel'),
    (5, 2, 5, 28500, '2026-10-29', 'Parkir'),
    (2, 1, 2, 27500, '2026-10-30', 'Sarapan nasi pecel'),
    (5, 2, 5, 34000, '2026-10-30', 'Ojol ke kampus'),
    (5, 9, 2, 26000, '2026-10-30', 'Kopi susu'),
    (15, 2, 5, 19500, '2026-10-30', 'Parkir'),
    (13, 1, 1, 25000, '2026-10-30', 'Bakso'),
    (2, 9, 2, 34000, '2026-10-31', 'Camilan'),
    (4, 9, 1, 30500, '2026-10-31', 'Camilan'),
    (6, 1, 1, 15000, '2026-10-31', 'Makan siang warteg'),
    (8, 9, 2, 28000, '2026-10-31', 'Kopi susu'),
    (9, 2, 1, 16500, '2026-10-31', 'Isi bensin'),
    (9, 8, 1, 21500, '2026-10-31', 'Beli buku catatan'),
    (11, 2, 1, 20000, '2026-10-31', 'Isi bensin'),
    (12, 1, 2, 32000, '2026-10-31', 'Sarapan nasi pecel'),
    (1, 7, 1, 21500, '2026-11-01', 'Laundry kiloan'),
    (2, 9, 2, 42000, '2026-11-01', 'Martabak'),
    (4, 1, 1, 27500, '2026-11-01', 'Makan malam'),
    (5, 9, 2, 32000, '2026-11-01', 'Boba'),
    (5, 9, 2, 19000, '2026-11-01', 'Kopi susu'),
    (8, 9, 2, 21500, '2026-11-01', 'Martabak'),
    (9, 2, 1, 13000, '2026-11-01', 'Isi bensin'),
    (9, 1, 1, 19000, '2026-11-01', 'Mie ayam'),
    (13, 7, 1, 24500, '2026-11-01', 'Laundry kiloan'),
    (2, 9, 2, 41000, '2026-11-02', 'Camilan'),
    (5, 8, 2, 23500, '2026-11-02', 'Print tugas'),
    (5, 10, 2, 31000, '2026-11-02', 'Nonton bioskop'),
    (6, 8, 1, 35500, '2026-11-02', 'Beli buku catatan'),
    (8, 9, 2, 35500, '2026-11-02', 'Camilan'),
    (8, 10, 2, 82000, '2026-11-02', 'Karaoke'),
    (9, 7, 1, 23500, '2026-11-02', 'Laundry kiloan'),
    (13, 1, 1, 18000, '2026-11-02', 'Makan malam'),
    (15, 8, 2, 21000, '2026-11-02', 'Beli buku catatan'),
    (3, 3, 3, 1100000, '2026-11-03', 'Bayar kost bulan ini'),
    (1, 1, 1, 28000, '2026-11-03', 'Bakso'),
    (5, 6, 2, 96500, '2026-11-03', 'Paket kuota bulanan'),
    (5, 9, 2, 16000, '2026-11-03', 'Es teh & gorengan'),
    (7, 3, 3, 900000, '2026-11-03', 'Bayar kost bulan ini'),
    (10, 3, 3, 850000, '2026-11-03', 'Bayar kost bulan ini'),
    (9, 6, 1, 78500, '2026-11-03', 'Paket kuota bulanan'),
    (14, 3, 3, 1250000, '2026-11-03', 'Bayar kost bulan ini'),
    (13, 7, 1, 34000, '2026-11-03', 'Laundry kiloan'),
    (15, 1, 2, 19000, '2026-11-03', 'Makan siang warteg'),
    (15, 1, 2, 28500, '2026-11-03', 'Makan malam'),
    (2, 1, 2, 35000, '2026-11-04', 'Sarapan nasi pecel'),
    (1, 9, 1, 26500, '2026-11-04', 'Martabak'),
    (5, 9, 2, 33000, '2026-11-04', 'Camilan'),
    (6, 1, 1, 31500, '2026-11-04', 'Sarapan nasi pecel'),
    (10, 9, 2, 33500, '2026-11-04', 'Kopi susu'),
    (12, 9, 2, 15500, '2026-11-04', 'Boba'),
    (12, 10, 2, 36000, '2026-11-04', 'Langganan streaming'),
    (15, 1, 2, 29500, '2026-11-04', 'Sarapan nasi pecel'),
    (2, 9, 2, 29500, '2026-11-05', 'Croissant kafe'),
    (4, 1, 1, 18000, '2026-11-05', 'Sarapan nasi pecel'),
    (12, 1, 2, 33500, '2026-11-05', 'Makan malam'),
    (15, 2, 5, 22500, '2026-11-05', 'Parkir'),
    (1, 1, 1, 26500, '2026-11-06', 'Makan siang warteg'),
    (2, 9, 2, 34500, '2026-11-06', 'Boba'),
    (1, 9, 1, 39500, '2026-11-06', 'Boba'),
    (2, 9, 2, 26500, '2026-11-06', 'Croissant kafe'),
    (5, 2, 5, 31500, '2026-11-06', 'Angkot'),
    (4, 1, 1, 18500, '2026-11-06', 'Nasi goreng'),
    (5, 9, 2, 17500, '2026-11-06', 'Es teh & gorengan'),
    (11, 1, 1, 24500, '2026-11-06', 'Mie ayam'),
    (12, 9, 2, 30000, '2026-11-06', 'Camilan'),
    (15, 2, 5, 21500, '2026-11-06', 'Ojol ke kampus'),
    (2, 1, 2, 24500, '2026-11-07', 'Sarapan nasi pecel'),
    (2, 10, 2, 62000, '2026-11-07', 'Nonton bioskop'),
    (2, 11, 5, 170500, '2026-11-07', 'Casing HP'),
    (4, 2, 1, 22500, '2026-11-07', 'Ojol pulang'),
    (8, 2, 5, 19000, '2026-11-07', 'Ojol ke kampus'),
    (6, 1, 1, 30500, '2026-11-07', 'Makan malam'),
    (6, 1, 1, 22500, '2026-11-07', 'Makan siang warteg'),
    (15, 9, 2, 23000, '2026-11-07', 'Croissant kafe'),
    (8, 7, 2, 31000, '2026-11-08', 'Laundry kiloan'),
    (6, 1, 1, 24000, '2026-11-08', 'Mie ayam'),
    (9, 2, 1, 14500, '2026-11-08', 'Ojol pulang'),
    (9, 1, 1, 23000, '2026-11-08', 'Makan siang warteg'),
    (12, 2, 5, 23000, '2026-11-08', 'Parkir'),
    (13, 7, 1, 26500, '2026-11-08', 'Laundry kiloan'),
    (13, 1, 1, 26000, '2026-11-08', 'Nasi goreng'),
    (13, 4, 1, 79000, '2026-11-08', 'Belanja minimarket'),
    (1, 4, 1, 85500, '2026-11-09', 'Tisu & detergen'),
    (4, 1, 1, 35000, '2026-11-09', 'Ayam geprek'),
    (6, 4, 1, 40000, '2026-11-09', 'Galon air'),
    (9, 8, 1, 31000, '2026-11-09', 'Print tugas'),
    (10, 9, 2, 24500, '2026-11-09', 'Camilan'),
    (10, 1, 2, 22500, '2026-11-10', 'Sarapan nasi pecel'),
    (10, 9, 2, 34000, '2026-11-10', 'Boba'),
    (10, 10, 4, 60000, '2026-11-10', 'Karaoke'),
    (11, 1, 1, 31000, '2026-11-10', 'Makan siang warteg'),
    (11, 1, 1, 34500, '2026-11-10', 'Bakso'),
    (15, 9, 2, 29500, '2026-11-10', 'Camilan'),
    (15, 9, 2, 31500, '2026-11-10', 'Martabak'),
    (2, 2, 5, 17500, '2026-11-11', 'Angkot'),
    (1, 1, 1, 30500, '2026-11-11', 'Bakso'),
    (2, 9, 2, 29500, '2026-11-11', 'Boba'),
    (2, 9, 2, 33000, '2026-11-11', 'Kopi susu'),
    (9, 2, 1, 20000, '2026-11-11', 'Parkir'),
    (10, 1, 2, 33000, '2026-11-11', 'Sarapan nasi pecel'),
    (9, 1, 1, 15500, '2026-11-11', 'Bakso'),
    (12, 2, 5, 39000, '2026-11-11', 'Angkot'),
    (1, 9, 1, 41000, '2026-11-12', 'Es teh & gorengan'),
    (4, 1, 1, 17500, '2026-11-12', 'Bakso'),
    (5, 1, 2, 23500, '2026-11-12', 'Makan malam'),
    (12, 9, 2, 34500, '2026-11-12', 'Boba'),
    (12, 9, 2, 21000, '2026-11-12', 'Kopi susu'),
    (15, 1, 2, 18000, '2026-11-12', 'Nasi goreng'),
    (15, 11, 5, 156500, '2026-11-12', 'Kaos dari marketplace'),
    (6, 5, 1, 32000, '2026-11-12', 'Obat flu'),
    (6, 2, 1, 21000, '2026-11-13', 'Parkir'),
    (6, 1, 1, 29500, '2026-11-13', 'Mie ayam'),
    (8, 11, 5, 197000, '2026-11-13', 'Sepatu diskon'),
    (9, 7, 1, 26500, '2026-11-13', 'Laundry kiloan'),
    (12, 9, 2, 33500, '2026-11-13', 'Martabak'),
    (1, 7, 1, 35000, '2026-11-14', 'Laundry kiloan'),
    (5, 1, 2, 21000, '2026-11-14', 'Makan siang warteg'),
    (6, 1, 1, 23500, '2026-11-14', 'Mie ayam'),
    (6, 1, 1, 18000, '2026-11-14', 'Makan malam'),
    (11, 4, 1, 88500, '2026-11-14', 'Galon air'),
    (13, 1, 1, 23000, '2026-11-14', 'Mie ayam'),
    (15, 6, 2, 85000, '2026-11-14', 'Paket kuota bulanan'),
    (1, 1, 1, 23000, '2026-11-15', 'Nasi goreng'),
    (1, 1, 1, 15500, '2026-11-15', 'Nasi goreng'),
    (4, 2, 1, 33500, '2026-11-15', 'Isi bensin'),
    (4, 4, 1, 57500, '2026-11-15', 'Tisu & detergen'),
    (5, 9, 2, 33000, '2026-11-15', 'Es teh & gorengan'),
    (6, 1, 1, 31500, '2026-11-15', 'Mie ayam'),
    (9, 4, 1, 80500, '2026-11-15', 'Sabun & sampo'),
    (9, 9, 1, 25000, '2026-11-15', 'Kopi susu'),
    (10, 9, 2, 23500, '2026-11-15', 'Camilan'),
    (11, 1, 1, 26000, '2026-11-15', 'Nasi goreng'),
    (12, 11, 5, 91500, '2026-11-15', 'Skincare'),
    (15, 1, 2, 16500, '2026-11-15', 'Makan malam'),
    (15, 9, 2, 33500, '2026-11-15', 'Boba'),
    (1, 2, 1, 16000, '2026-11-16', 'Isi bensin'),
    (1, 1, 1, 15500, '2026-11-16', 'Mie ayam'),
    (6, 7, 1, 35000, '2026-11-16', 'Laundry kiloan'),
    (6, 2, 1, 12500, '2026-11-16', 'Ojol pulang'),
    (9, 1, 1, 20500, '2026-11-16', 'Sarapan nasi pecel'),
    (9, 4, 1, 77500, '2026-11-16', 'Galon air'),
    (12, 1, 2, 35000, '2026-11-16', 'Bakso'),
    (11, 9, 1, 20500, '2026-11-16', 'Es teh & gorengan'),
    (1, 1, 1, 23500, '2026-11-17', 'Mie ayam'),
    (1, 1, 1, 23000, '2026-11-17', 'Sarapan nasi pecel'),
    (1, 4, 1, 62000, '2026-11-17', 'Galon air'),
    (6, 2, 1, 15500, '2026-11-17', 'Isi bensin'),
    (6, 1, 1, 20000, '2026-11-17', 'Ayam geprek'),
    (8, 8, 2, 34500, '2026-11-17', 'Print tugas'),
    (9, 8, 1, 44000, '2026-11-17', 'Beli buku catatan'),
    (12, 8, 2, 29500, '2026-11-17', 'Fotokopi modul'),
    (11, 8, 1, 31500, '2026-11-17', 'Jilid laporan'),
    (13, 1, 1, 32000, '2026-11-17', 'Nasi goreng'),
    (13, 8, 1, 43500, '2026-11-17', 'Fotokopi modul'),
    (1, 7, 1, 22500, '2026-11-18', 'Laundry kiloan'),
    (2, 8, 2, 30000, '2026-11-18', 'Fotokopi modul'),
    (1, 8, 1, 43500, '2026-11-18', 'Fotokopi modul'),
    (5, 8, 2, 27000, '2026-11-18', 'Print tugas'),
    (8, 9, 2, 20000, '2026-11-18', 'Croissant kafe'),
    (8, 9, 2, 33500, '2026-11-18', 'Boba'),
    (11, 1, 1, 32000, '2026-11-18', 'Makan malam'),
    (15, 2, 5, 24500, '2026-11-18', 'Parkir'),
    (6, 1, 1, 21500, '2026-11-19', 'Makan siang warteg'),
    (9, 1, 1, 19000, '2026-11-19', 'Mie ayam'),
    (1, 1, 1, 30000, '2026-11-20', 'Makan siang warteg'),
    (6, 1, 1, 26000, '2026-11-20', 'Mie ayam'),
    (10, 11, 4, 86000, '2026-11-20', 'Kaos dari marketplace'),
    (11, 2, 1, 26500, '2026-11-20', 'Angkot'),
    (11, 4, 1, 86000, '2026-11-20', 'Belanja minimarket'),
    (12, 6, 2, 96000, '2026-11-20', 'Paket kuota bulanan'),
    (13, 1, 1, 19500, '2026-11-20', 'Sarapan nasi pecel'),
    (15, 9, 2, 18500, '2026-11-20', 'Boba'),
    (13, 9, 1, 21000, '2026-11-20', 'Es teh & gorengan'),
    (9, 1, 1, 18000, '2026-11-20', NULL),
    (2, 2, 5, 12500, '2026-11-21', 'Parkir'),
    (1, 9, 1, 38000, '2026-11-21', 'Es teh & gorengan'),
    (5, 2, 5, 29500, '2026-11-21', 'Parkir'),
    (6, 9, 1, 20000, '2026-11-21', 'Kopi susu'),
    (9, 2, 1, 22000, '2026-11-21', 'Ojol pulang'),
    (10, 9, 2, 35000, '2026-11-21', 'Kopi susu'),
    (13, 2, 1, 13500, '2026-11-21', 'Ojol ke kampus'),
    (13, 1, 1, 28500, '2026-11-21', 'Makan siang warteg'),
    (13, 4, 1, 61000, '2026-11-21', 'Sabun & sampo'),
    (15, 10, 2, 101500, '2026-11-21', 'Futsal bareng'),
    (2, 2, 5, 19500, '2026-11-22', 'Isi bensin'),
    (1, 6, 1, 92500, '2026-11-22', 'Paket kuota bulanan'),
    (2, 9, 2, 26500, '2026-11-22', 'Kopi susu'),
    (1, 9, 1, 39500, '2026-11-22', 'Croissant kafe'),
    (5, 2, 5, 27000, '2026-11-22', 'Parkir'),
    (4, 4, 1, 79500, '2026-11-22', 'Belanja minimarket'),
    (8, 6, 2, 92500, '2026-11-22', 'Paket kuota bulanan'),
    (9, 7, 1, 27000, '2026-11-22', 'Laundry kiloan'),
    (15, 10, 2, 98000, '2026-11-22', 'Nonton bioskop'),
    (15, 10, 2, 105000, '2026-11-22', 'Futsal bareng'),
    (2, 9, 2, 42000, '2026-11-23', 'Martabak'),
    (5, 11, 5, 145500, '2026-11-23', 'Casing HP'),
    (6, 7, 1, 25000, '2026-11-23', 'Laundry kiloan'),
    (6, 4, 1, 48500, '2026-11-23', 'Sabun & sampo'),
    (8, 9, 2, 17000, '2026-11-23', 'Croissant kafe'),
    (9, 1, 1, 30000, '2026-11-23', 'Nasi goreng'),
    (10, 1, 2, 17500, '2026-11-23', 'Makan malam'),
    (12, 2, 5, 26500, '2026-11-23', 'Isi bensin'),
    (11, 2, 1, 27000, '2026-11-23', 'Isi bensin'),
    (9, 1, 1, 17500, '2026-11-24', 'Bakso'),
    (9, 1, 1, 24500, '2026-11-24', 'Sarapan nasi pecel'),
    (15, 10, 2, 90500, '2026-11-24', 'Nonton bioskop');

INSERT INTO target_keuangan (id_target, id_pengguna, nama_target, nominal_target, tanggal_mulai, tenggat) VALUES
    (1, 1, 'Laptop baru untuk kuliah', 6000000, '2026-10-01', '2027-06-30'),
    (2, 2, 'Kamera mirrorless bekas', 2500000, '2026-10-01', '2027-03-31'),
    (3, 3, 'Dana darurat', 1000000, '2026-10-01', '2026-12-31'),
    (4, 4, 'Tiket pulang kampung', 800000, '2026-10-01', '2026-12-20'),
    (5, 5, 'Dana darurat', 500000, '2026-10-01', '2027-01-31'),
    (6, 6, 'Liburan akhir semester', 1500000, '2026-10-01', '2027-01-15');

-- Setoran tabungan (trigger mengurangi saldo & menandai target tercapai)
INSERT INTO tabungan (id_target, id_rekening, jumlah, tanggal) VALUES
    (1, 3, 300000, '2026-10-28'),
    (1, 3, 300000, '2026-11-20'),
    (2, 4, 250000, '2026-10-20'),
    (2, 4, 200000, '2026-11-16'),
    (3, 7, 500000, '2026-10-11'),
    (3, 7, 500000, '2026-11-02'),
    (4, 10, 300000, '2026-10-26'),
    (4, 10, 200000, '2026-11-03'),
    (5, 11, 50000, '2026-10-30'),
    (5, 11, 50000, '2026-11-20'),
    (6, 14, 200000, '2026-10-15');

-- Laporan bulanan dibuat oleh stored procedure
CALL sp_buat_laporan_bulanan(1, '2026-10-01');
CALL sp_buat_laporan_bulanan(1, '2026-11-01');
CALL sp_buat_laporan_bulanan(2, '2026-10-01');
CALL sp_buat_laporan_bulanan(2, '2026-11-01');
CALL sp_buat_laporan_bulanan(3, '2026-10-01');
CALL sp_buat_laporan_bulanan(3, '2026-11-01');
CALL sp_buat_laporan_bulanan(4, '2026-10-01');
CALL sp_buat_laporan_bulanan(4, '2026-11-01');
CALL sp_buat_laporan_bulanan(5, '2026-10-01');
CALL sp_buat_laporan_bulanan(5, '2026-11-01');
CALL sp_buat_laporan_bulanan(6, '2026-10-01');
CALL sp_buat_laporan_bulanan(6, '2026-11-01');

-- Tandai notifikasi Oktober sebagai sudah dibaca
UPDATE notifikasi SET sudah_dibaca = TRUE WHERE dibuat_pada < '2026-11-01';

-- =====================================================================
-- BAGIAN 5. QUERY ANALISIS (DQL)
-- Menjawab kebutuhan pengguna: ke mana uang habis, apakah anggaran
-- dipatuhi, dan bagaimana kebiasaan belanja mahasiswa.
-- =====================================================================

-- Q1 (LIKE) Semua pengeluaran ojek online
SELECT nama_lengkap, tanggal, keterangan, jumlah
FROM v_pengeluaran_detail
WHERE keterangan LIKE '%ojol%'
ORDER BY tanggal
LIMIT 10;

-- Q2 (IS NULL) Pengeluaran yang belum diberi keterangan, dan pengguna tanpa no. HP
SELECT id_pengeluaran, nama_lengkap, tanggal, nama_kategori, jumlah
FROM v_pengeluaran_detail
WHERE keterangan IS NULL;

SELECT id_pengguna, nama_lengkap, email
FROM pengguna
WHERE no_hp IS NULL;

-- Q3 (JOIN + GROUP BY) Total pengeluaran per kategori, November 2026
SELECT k.nama_kategori, k.jenis_kebutuhan,
       COUNT(*)      AS jumlah_transaksi,
       SUM(pg.jumlah) AS total
FROM pengeluaran pg
JOIN kategori_pengeluaran k ON k.id_kategori = pg.id_kategori
WHERE pg.tanggal BETWEEN '2026-11-01' AND '2026-11-30'
GROUP BY k.id_kategori, k.nama_kategori, k.jenis_kebutuhan
ORDER BY total DESC;

-- Q4 (HAVING) Pengguna yang porsi belanja "keinginan" > 20% dari total
--    pengeluarannya pada November 2026
SELECT u.nama_lengkap,
       SUM(pg.jumlah) AS total_pengeluaran,
       SUM(CASE WHEN k.jenis_kebutuhan = 'keinginan' THEN pg.jumlah ELSE 0 END) AS total_keinginan,
       ROUND(SUM(CASE WHEN k.jenis_kebutuhan = 'keinginan' THEN pg.jumlah ELSE 0 END)
             / SUM(pg.jumlah) * 100, 1) AS persen_keinginan
FROM pengeluaran pg
JOIN rekening r             ON r.id_rekening = pg.id_rekening
JOIN pengguna u             ON u.id_pengguna = r.id_pengguna
JOIN kategori_pengeluaran k ON k.id_kategori = pg.id_kategori
WHERE pg.tanggal BETWEEN '2026-11-01' AND '2026-11-30'
GROUP BY u.id_pengguna, u.nama_lengkap
HAVING persen_keinginan > 20
ORDER BY persen_keinginan DESC;

-- Q5 (Subquery) Pengguna dengan pengeluaran Oktober di atas rata-rata
--    seluruh pengguna
SELECT u.nama_lengkap, u.status_tinggal, lb.total_pengeluaran
FROM laporan_bulanan lb
JOIN pengguna u ON u.id_pengguna = lb.id_pengguna
WHERE lb.periode = '2026-10-01'
  AND lb.total_pengeluaran > (SELECT AVG(total_pengeluaran)
                              FROM laporan_bulanan
                              WHERE periode = '2026-10-01')
ORDER BY lb.total_pengeluaran DESC;

-- Q6 (NOT EXISTS / setara EXCEPT) Pengguna yang belum membuat anggaran
--    Hiburan untuk November 2026
SELECT u.id_pengguna, u.nama_lengkap
FROM pengguna u
WHERE NOT EXISTS (SELECT 1
                  FROM anggaran a
                  JOIN kategori_pengeluaran k ON k.id_kategori = a.id_kategori
                  WHERE a.id_pengguna = u.id_pengguna
                    AND k.nama_kategori = 'Hiburan'
                    AND a.periode = '2026-11-01');

-- Q7 (UNION ALL) Arus kas gabungan (masuk & keluar) Alya, 1-10 Nov 2026
SELECT pm.tanggal, 'MASUK' AS arus, s.nama_sumber AS keterangan, pm.jumlah
FROM pemasukan pm
JOIN rekening r         ON r.id_rekening = pm.id_rekening
JOIN sumber_pemasukan s ON s.id_sumber = pm.id_sumber
WHERE r.id_pengguna = 1 AND pm.tanggal BETWEEN '2026-11-01' AND '2026-11-10'
UNION ALL
SELECT pg.tanggal, 'KELUAR', k.nama_kategori, -pg.jumlah
FROM pengeluaran pg
JOIN rekening r             ON r.id_rekening = pg.id_rekening
JOIN kategori_pengeluaran k ON k.id_kategori = pg.id_kategori
WHERE r.id_pengguna = 1 AND pg.tanggal BETWEEN '2026-11-01' AND '2026-11-10'
ORDER BY tanggal, arus DESC;

-- Q8 (Kebiasaan belanja) Rata-rata belanja Jajan & Kopi per transaksi:
--    akhir pekan vs hari kerja
SELECT CASE WHEN DAYOFWEEK(tanggal) IN (1, 7) THEN 'Akhir pekan' ELSE 'Hari kerja' END AS hari,
       COUNT(*)              AS jumlah_transaksi,
       ROUND(AVG(jumlah), 0) AS rata_rata,
       SUM(jumlah)           AS total
FROM v_pengeluaran_detail
WHERE nama_kategori = 'Jajan & Kopi'
GROUP BY hari;

-- Q9 (Perbandingan kelompok) Rata-rata pengeluaran bulanan per kategori:
--    mahasiswa kost vs tidak kost (Oktober 2026, bulan penuh)
SELECT d.status_tinggal, d.nama_kategori,
       ROUND(SUM(d.jumlah) / COUNT(DISTINCT d.id_pengguna), 0) AS rata_per_orang
FROM v_pengeluaran_detail d
WHERE d.tanggal BETWEEN '2026-10-01' AND '2026-10-31'
  AND d.nama_kategori IN ('Makan & Minum', 'Transportasi', 'Jajan & Kopi', 'Sewa Kost')
GROUP BY d.status_tinggal, d.nama_kategori
ORDER BY d.nama_kategori, d.status_tinggal;

-- Q10 (View) Anggaran yang perlu diwaspadai atau sudah terlampaui
SELECT nama_lengkap, periode, nama_kategori, batas_anggaran, terpakai, persen, status
FROM v_status_anggaran
WHERE status <> 'AMAN'
ORDER BY periode, persen DESC;

-- Q11 (Function) Total pengeluaran November & sisa saldo tiap pengguna
SELECT s.nama_lengkap,
       fn_total_pengeluaran(s.id_pengguna, '2026-11-01') AS pengeluaran_nov,
       s.total_saldo
FROM v_saldo_pengguna s
ORDER BY pengeluaran_nov DESC;

-- Q12 (Stored procedure) Rekap kategori vs anggaran Alya, November 2026
CALL sp_rekap_kategori(1, '2026-11-01');

-- Q13 Notifikasi anggaran yang belum dibaca
SELECT u.nama_lengkap, n.pesan, DATE(n.dibuat_pada) AS tanggal
FROM notifikasi n
JOIN pengguna u ON u.id_pengguna = n.id_pengguna
WHERE n.sudah_dibaca = FALSE
ORDER BY n.dibuat_pada;

-- Q14 Metode pembayaran yang paling sering dipakai
SELECT m.nama_metode, COUNT(*) AS jumlah_transaksi, SUM(pg.jumlah) AS total
FROM pengeluaran pg
JOIN metode_pembayaran m ON m.id_metode = pg.id_metode
GROUP BY m.id_metode, m.nama_metode
ORDER BY jumlah_transaksi DESC;

-- Q15 Progres target tabungan
SELECT u.nama_lengkap, t.nama_target, t.nominal_target,
       COALESCE(SUM(tb.jumlah), 0) AS terkumpul,
       ROUND(COALESCE(SUM(tb.jumlah), 0) / t.nominal_target * 100, 1) AS persen,
       t.tenggat, t.status
FROM target_keuangan t
JOIN pengguna u ON u.id_pengguna = t.id_pengguna
LEFT JOIN tabungan tb ON tb.id_target = t.id_target
GROUP BY t.id_target, u.nama_lengkap, t.nama_target, t.nominal_target, t.tenggat, t.status
ORDER BY persen DESC;

-- Q16 Laporan bulanan hasil stored procedure
SELECT u.nama_lengkap, lb.periode, lb.total_pemasukan, lb.total_pengeluaran,
       lb.total_tabungan, lb.selisih, lb.kategori_terbesar
FROM laporan_bulanan lb
JOIN pengguna u ON u.id_pengguna = lb.id_pengguna
ORDER BY lb.periode, u.id_pengguna;

-- =====================================================================
-- BAGIAN 6. TRANSACTION MANAGEMENT & CONCURRENCY CONTROL
-- =====================================================================

-- T1. Atomicity: transaksi dibatalkan dengan ROLLBACK, saldo kembali utuh
SELECT id_rekening, saldo AS saldo_sebelum FROM rekening WHERE id_rekening = 13;

START TRANSACTION;
    INSERT INTO pengeluaran (id_rekening, id_kategori, id_metode, jumlah, tanggal, keterangan)
    VALUES (13, 10, 1, 50000, '2026-11-24', 'Uji coba - akan dibatalkan');
    SELECT id_rekening, saldo AS saldo_dalam_transaksi FROM rekening WHERE id_rekening = 13;
ROLLBACK;

SELECT id_rekening, saldo AS saldo_setelah_rollback FROM rekening WHERE id_rekening = 13;

-- T2. Transaksi berhasil (COMMIT) melalui stored procedure
CALL sp_transfer_saldo(14, 13, 100000, '2026-11-24', 'Tarik tunai akhir bulan');
SELECT id_rekening, nama_rekening, saldo FROM rekening WHERE id_pengguna = 6;

-- T3. Contoh transaksi yang DITOLAK (jalankan terpisah; akan menghasilkan
--     error dan otomatis ROLLBACK, saldo tidak berubah):
-- CALL sp_transfer_saldo(3, 1, 99999999, '2026-11-24', 'Melebihi saldo');
-- CALL sp_transfer_saldo(3, 4, 10000, '2026-11-24', 'Ke rekening orang lain');
-- INSERT INTO pengeluaran (id_rekening, id_kategori, id_metode, jumlah, tanggal)
--     VALUES (3, 11, 4, 99999999, '2026-11-24');

-- T4. Concurrency control (simulasi dua sesi / dua tab MySQL)
--   Sesi A:  START TRANSACTION;
--            SELECT saldo FROM rekening WHERE id_rekening = 14 FOR UPDATE;  -- X-lock
--   Sesi B:  START TRANSACTION;
--            SELECT saldo FROM rekening WHERE id_rekening = 14 FOR UPDATE;  -- MENUNGGU
--   Sesi A:  UPDATE rekening SET saldo = saldo - 50000 WHERE id_rekening = 14;
--            COMMIT;                                                    -- lock dilepas
--   Sesi B:  (baru mendapat lock dan membaca saldo terbaru) ... COMMIT;
--   Tanpa FOR UPDATE, kedua sesi dapat membaca saldo yang sama lalu saling
--   menimpa (lost update / WW conflict). InnoDB memakai Strict 2PL:
--   lock dilepas saat COMMIT/ROLLBACK.
SHOW VARIABLES LIKE '%isolation%';

-- =====================================================================
-- BAGIAN 7. PHYSICAL DESIGN — BUKTI PEMAKAIAN INDEX
-- =====================================================================
EXPLAIN
SELECT SUM(jumlah)
FROM pengeluaran
WHERE id_rekening = 1 AND tanggal BETWEEN '2026-11-01' AND '2026-11-30';

SHOW INDEX FROM pengeluaran;
