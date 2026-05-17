DROP DATABASE IF EXISTS RikkeiClinicDB;
CREATE DATABASE RikkeiClinicDB;
USE RikkeiClinicDB;

-- PHẦN 1: TẠO CẤU TRÚC BẢNG

CREATE TABLE Patients (
    patient_id INT PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    phone VARCHAR(15) UNIQUE NOT NULL,
    date_of_birth DATE
);

CREATE TABLE Services (
    service_id INT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    price DECIMAL(18,2) NOT NULL
);

CREATE TABLE Wallets (
    patient_id INT PRIMARY KEY,
    balance DECIMAL(18,2) NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'Active',

    FOREIGN KEY (patient_id)
        REFERENCES Patients(patient_id)
);

CREATE TABLE Service_Usages (
    usage_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id INT NOT NULL,
    service_id INT NOT NULL,
    actual_price DECIMAL(18,2) DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (patient_id)
        REFERENCES Patients(patient_id),

    FOREIGN KEY (service_id)
        REFERENCES Services(service_id)
);

-- PHẦN 2: CHÈN DỮ LIỆU MẪU

INSERT INTO Patients
(patient_id, full_name, phone, date_of_birth)
VALUES
(1, 'Nguyen Van An', '0901111222', '1990-05-15'),
(2, 'Tran Thi Binh', '0912222333', '1985-08-20'),
(3, 'Le Hoang Cuong', '0923333444', '2000-12-01');

INSERT INTO Services
(service_id, name, price)
VALUES
(1, 'Sieu am o bung', 200000.00),
(2, 'Xet nghiem mau', 150000.00),
(3, 'Chup X-Quang', 250000.00);

INSERT INTO Wallets
(patient_id, balance, status)
VALUES
(1, 500000.00, 'Active'),
(2, 50000.00, 'Active'),
(3, 1000000.00, 'Inactive');

-- PHẦN A: PHÂN TÍCH KIẾN TRÚC TRIGGER

/*
1. Sự kiện Trigger:
- BEFORE INSERT ON Service_Usages

Lý do:
- Cần kiểm tra ví và tính toán giá trước khi dữ liệu được lưu xuống database.
- Nếu không hợp lệ thì chặn INSERT ngay bằng SIGNAL.

2. Các biến cục bộ cần DECLARE:
- v_service_price
    -> Lưu giá dịch vụ lấy từ bảng Services

- v_wallet_balance
    -> Lưu số dư ví bệnh nhân

- v_wallet_status
    -> Lưu trạng thái ví (Active / Inactive)

3. Luồng xử lý:
B1: Lấy giá dịch vụ
B2: Gán giá vào NEW.actual_price
B3: Lấy thông tin ví
B4: Kiểm tra ví bị khóa
B5: Kiểm tra đủ tiền
B6: Trừ tiền khỏi Wallets
*/

-- PHẦN B: TẠO TRIGGER

DELIMITER //

CREATE TRIGGER AutoDeductWallet
BEFORE INSERT ON Service_Usages
FOR EACH ROW
BEGIN

    -- KHAI BÁO BIẾN

    DECLARE v_service_price DECIMAL(18,2);
    DECLARE v_wallet_balance DECIMAL(18,2);
    DECLARE v_wallet_status VARCHAR(20);

    -- LẤY GIÁ DỊCH VỤ

    SELECT price
    INTO v_service_price
    FROM Services
    WHERE service_id = NEW.service_id;

    -- GÁN GIÁ THỰC TẾ

    SET NEW.actual_price = v_service_price;

    -- LẤY THÔNG TIN VÍ

    SELECT balance, status
    INTO v_wallet_balance, v_wallet_status
    FROM Wallets
    WHERE patient_id = NEW.patient_id;

    -- KIỂM TRA VÍ BỊ KHÓA

    IF v_wallet_status = 'Inactive' THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
        'That bai: Vi tra truoc dang bi khoa';

    END IF;

    -- KIỂM TRA KHÔNG ĐỦ TIỀN

    IF v_wallet_balance < v_service_price THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
        'That bai: So du vi khong du de thanh toan';

    END IF;

    -- TRỪ TIỀN KHỎI VÍ

    UPDATE Wallets
    SET balance = balance - v_service_price
    WHERE patient_id = NEW.patient_id;

END //

DELIMITER ;

-- KIỂM THỬ HỆ THỐNG

-- TEST 1: GIAO DỊCH HỢP LỆ
-- Ví Active + Đủ tiền

INSERT INTO Service_Usages
(patient_id, service_id)
VALUES
(1, 1);

-- Thành công

-- Kiểm tra ví đã bị trừ tiền

SELECT *
FROM Wallets
WHERE patient_id = 1;

-- Kết quả:
-- 500000 - 200000 = 300000

-- TEST 2: THẺ KHÓA

INSERT INTO Service_Usages
(patient_id, service_id)
VALUES
(3, 2);

-- ERROR 1644 (45000):
-- That bai: Vi tra truoc dang bi khoa


-- TEST 3: CHÁY VÍ

INSERT INTO Service_Usages
(patient_id, service_id)
VALUES
(2, 1);

-- ERROR 1644 (45000):
-- That bai: So du vi khong du de thanh toan


-- XEM DỮ LIỆU SERVICE_USAGES

SELECT
    usage_id,
    patient_id,
    service_id,
    actual_price,
    created_at
FROM Service_Usages;

-- XEM TRẠNG THÁI WALLET SAU KIỂM THỬ

SELECT
    patient_id,
    balance,
    status
FROM Wallets
ORDER BY patient_id;