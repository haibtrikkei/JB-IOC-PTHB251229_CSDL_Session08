select * from classes;

--Cài đặt thủ thục để insert dl
create or replace procedure proc_insert_classes(
	p_class_id char(15),
	p_class_name varchar(100),
	p_enable boolean
)
language plpgsql
as $$
begin
	insert into classes(class_id,class_name,enabled) values (p_class_id, p_class_name, p_enable);
end $$

-- gọi thủ tục:
call proc_insert_classes('jbe_2602-25','Lớp lập trình Java Backend khoa 26-02-2025',true);


-- Xoá thủ tục
drop procedure proc_insert_classes(char(15),varchar(100),boolean);

-- Tham số OUT
create or replace procedure proc_count_total_classes(
	out total_classes int
)
language plpgsql
as $$
begin
	select count(*) into total_classes from classes;
end $$;

--
do $$
declare total int;
begin
	call proc_count_total_classes(total);
	RAISE NOTICE 'Total classes: %', total;
end $$;


-- list danh sách các lớp học bằng thủ tục
create or replace procedure list_classes()
language plpgsql
as $$
declare
	row_class RECORD;
begin
	for row_class in select class_id,class_name,enabled from classes
	loop
		raise notice 'Info: class_id: %, class_name: %, enabled: %',row_class.class_id,row_class.class_name,row_class.enabled;
	end loop;
end $$

-- test
call list_classes();

update classes set enabled = false where class_id = 'jbe_251011';


-- Thủ tục update classes
create or replace procedure proc_update_classes(
	p_class_id char(15),
	p_class_name varchar(100),
	p_enable boolean
)
language plpgsql
as $$
begin
	update classes set class_name = p_class_name, enabled = p_enable where
	class_id = p_class_id;
end $$

--
call proc_update_classes('jbe_260120','Lớp lập trình Java Backend khoá 20-01-2026',true);


-- BÀI TẬP TỔNG HỢP
-- Bảng khách hàng (2 triệu records)
CREATE TABLE KhachHang (
    id SERIAL PRIMARY KEY,
    ma_kh VARCHAR(20) UNIQUE NOT NULL,
    ho_ten VARCHAR(100) NOT NULL,
    so_du DECIMAL(15,2) DEFAULT 0.00,
    trang_thai VARCHAR(20) DEFAULT 'ACTIVE',
    created_at TIMESTAMP DEFAULT NOW()
);

-- Bảng tài khoản (3 triệu records - mỗi KH có thể nhiều TK)
CREATE TABLE TaiKhoan (
    id SERIAL PRIMARY KEY,
    ma_tk VARCHAR(20) UNIQUE NOT NULL,
    khach_hang_id INTEGER REFERENCES KhachHang(id),
    so_du DECIMAL(15,2) DEFAULT 0.00,
    loai_tk VARCHAR(50) DEFAULT 'THUONG',
    trang_thai VARCHAR(20) DEFAULT 'ACTIVE',
    created_at TIMESTAMP DEFAULT NOW()
);

-- Bảng giao dịch (20 triệu records)
CREATE TABLE GiaoDich (
    id SERIAL PRIMARY KEY,
    ma_gd VARCHAR(30) UNIQUE NOT NULL,
    tai_khoan_id INTEGER REFERENCES TaiKhoan(id),
    loai_gd VARCHAR(20) NOT NULL, -- 'CHUYEN_TIEN', 'RUT_TIEN', 'GUI_TIEN'
    so_tien DECIMAL(15,2) NOT NULL,
    tai_khoan_doi_tac INTEGER, -- Dùng cho chuyển tiền
    noi_dung TEXT,
    trang_thai VARCHAR(20) DEFAULT 'PENDING',
    created_at TIMESTAMP DEFAULT NOW()
);

-- Bảng lịch sử số dư
CREATE TABLE LichSuSoDu (
    id SERIAL PRIMARY KEY,
    tai_khoan_id INTEGER REFERENCES TaiKhoan(id),
    so_du_truoc DECIMAL(15,2),
    so_du_sau DECIMAL(15,2),
    thoi_gian TIMESTAMP DEFAULT NOW()
);

-- -- Chuyển tiền giữa 2 tài khoản

-- test call chuyen_tien
call chuyen_tien('TK0001','TK0002',1000000,'Chuyển tiền 1tr cho người nhận');

select * from TaiKhoan;
select * from GiaoDich;

CREATE OR REPLACE PROCEDURE chuyen_tien(
    p_ma_tk_nguoi_gui VARCHAR,
    p_ma_tk_nguoi_nhan VARCHAR, 
    p_so_tien DECIMAL,
    p_noi_dung TEXT DEFAULT NULL
)
language plpgsql
as $$
declare
	sinh_ma_gd varchar(30) := substring(md5(random()::text), 1, 30);
	tk_nguoi_gui_id int;	
	tk_nguoi_nhan_id int;	
begin
	select id into tk_nguoi_gui_id from TaiKhoan where ma_tk = p_ma_tk_nguoi_gui;
	select id into tk_nguoi_nhan_id from TaiKhoan where ma_tk = p_ma_tk_nguoi_nhan;
	if not exists (select * from TaiKhoan where ma_tk = p_ma_tk_nguoi_gui and trang_thai = 'ACTIVE' ) then
		-- Kiểm tra tài khoản gửi có tồn tại hoặc hoạt động hay không?
		raise notice 'Tài khoản gửi: % không tồn tại hoặc không hoạt động!',p_ma_tk_nguoi_gui;
	else
		if not exists (select * from TaiKhoan where ma_tk = p_ma_tk_nguoi_nhan and trang_thai = 'ACTIVE' ) then
			-- Kiểm tra tài khoản nhận có tồn tại hoặc hoạt động hay không?
			raise notice 'Tài khoản nhận: % không tồn tại hoặc không hoạt động!',p_ma_tk_nguoi_nhan;
		else
			if not exists (select * from TaiKhoan where ma_tk = p_ma_tk_nguoi_gui and so_du>p_so_tien) then
				-- Kiểm tra số dư tài khoản gửi có đủ số tiền hay không?
				raise notice 'Tài khoản gửi: % không đủ số dư: %!',p_ma_tk_nguoi_nhan,p_so_tien;
			else
				-- xử lý chuyển tiền
				update TaiKhoan set so_du = so_du - p_so_tien where ma_tk = p_ma_tk_nguoi_gui;
				update TaiKhoan set so_du = so_du + p_so_tien where ma_tk = p_ma_tk_nguoi_nhan;

				-- Ghi giao dịch
				insert into GiaoDich(ma_gd,tai_khoan_id,loai_gd,so_tien,tai_khoan_doi_tac,noi_dung,trang_thai)
				values (sinh_ma_gd,tk_nguoi_gui_id,'CHUYEN_TIEN',p_so_tien,tk_nguoi_nhan_id,p_noi_dung,'SUCCESS');
			end if;
		end if;
	end if;
end $$;

/*
Yêu cầu:

Kiểm tra tài khoản tồn tại và ACTIVE
Kiểm tra số dư đủ
Thực hiện trong transaction
Ghi nhận giao dịch
Cập nhật số dư 2 tài khoản
Xử lý lỗi: Rollback nếu có bất kỳ lỗi nào
*/

-- Procedure với OUT parameters:
select * from TaiKhoan;
select * from KhachHang;
select * from GiaoDich;

CREATE OR REPLACE PROCEDURE thong_tin_tai_khoan(
    p_ma_tk VARCHAR,
    OUT p_ho_ten VARCHAR,
    OUT p_so_du DECIMAL,
    OUT p_so_giao_dich INTEGER
)
language plpgsql
as $$
begin
	select kh.ho_ten,tk.so_du,count(gd.id) into p_ho_ten,p_so_du,p_so_giao_dich
	from KhachHang kh join TaiKhoan tk on kh.id = tk.khach_hang_id
	join GiaoDich gd on tk.id = gd.tai_khoan_id
	group by gd.tai_khoan_id,tk.so_du,kh.ho_ten;	
end $$;


-- Test
do $$
declare
	ho_ten VARCHAR;
    so_du DECIMAL;
    so_giao_dich INTEGER;
begin
	call thong_tin_tai_khoan('TK0001',ho_ten, so_du,so_giao_dich);
	raise notice 'Thông tin tài khoản - Mã tài khoản: TK0001, Họ tên: %, Số dư: %, Tổng số giao dịch: %',ho_ten,so_du,so_giao_dich;
end $$;

-- DL bảng khách hàng
INSERT INTO KhachHang (ma_kh, ho_ten, so_du, trang_thai, created_at) VALUES
('KH001', 'Nguyen Van A', 5000000, 'ACTIVE', NOW()),
('KH002', 'Tran Thi B', 3000000, 'ACTIVE', NOW()),
('KH003', 'Le Van C', 7000000, 'ACTIVE', NOW()),
('KH004', 'Pham Thi D', 2000000, 'ACTIVE', NOW()),
('KH005', 'Hoang Van E', 9000000, 'ACTIVE', NOW()),
('KH006', 'Do Thi F', 1000000, 'ACTIVE', NOW()),
('KH007', 'Bui Van G', 4000000, 'ACTIVE', NOW()),
('KH008', 'Vu Thi H', 6000000, 'ACTIVE', NOW()),
('KH009', 'Dang Van I', 8000000, 'ACTIVE', NOW()),
('KH010', 'Ngo Thi K', 2500000, 'ACTIVE', NOW());

-- DL bảng Tài khoản
INSERT INTO TaiKhoan (ma_tk, khach_hang_id, so_du, loai_tk, trang_thai, created_at) VALUES
('TK0001', 1, 5000000, 'THUONG', 'ACTIVE', NOW()),
('TK0002', 2, 3000000, 'VIP', 'ACTIVE', NOW()),
('TK0003', 3, 7000000, 'THUONG', 'ACTIVE', NOW()),
('TK0004', 4, 2000000, 'VIP', 'ACTIVE', NOW()),
('TK0005', 5, 9000000, 'THUONG', 'ACTIVE', NOW()),
('TK0006', 6, 1000000, 'THUONG', 'ACTIVE', NOW()),
('TK0007', 7, 4000000, 'VIP', 'ACTIVE', NOW()),
('TK0008', 8, 6000000, 'THUONG', 'ACTIVE', NOW()),
('TK0009', 9, 8000000, 'VIP', 'ACTIVE', NOW()),
('TK0010', 10, 2500000, 'THUONG', 'ACTIVE', NOW());

-- DL bảng giao dịch
INSERT INTO GiaoDich
(ma_gd, tai_khoan_id, loai_gd, so_tien, tai_khoan_doi_tac, noi_dung, trang_thai, created_at) VALUES
('GD00001', 1, 'GUI_TIEN', 1000000, NULL, 'Gui tien lan 1', 'SUCCESS', NOW()),
('GD00002', 2, 'RUT_TIEN', 500000, NULL, 'Rut tien ATM', 'SUCCESS', NOW()),
('GD00003', 3, 'CHUYEN_TIEN', 700000, 4, 'Chuyen cho TK4', 'SUCCESS', NOW()),
('GD00004', 4, 'GUI_TIEN', 2000000, NULL, 'Gui luong', 'SUCCESS', NOW()),
('GD00005', 5, 'RUT_TIEN', 1000000, NULL, 'Rut tai quay', 'SUCCESS', NOW()),
('GD00006', 6, 'CHUYEN_TIEN', 300000, 7, 'Chuyen cho TK7', 'SUCCESS', NOW()),
('GD00007', 7, 'GUI_TIEN', 1500000, NULL, 'Gui tiet kiem', 'SUCCESS', NOW()),
('GD00008', 8, 'RUT_TIEN', 800000, NULL, 'Rut tien online', 'SUCCESS', NOW()),
('GD00009', 9, 'CHUYEN_TIEN', 1200000, 10, 'Chuyen cho TK10', 'SUCCESS', NOW()),
('GD00010', 10, 'GUI_TIEN', 900000, NULL, 'Gui tien lan 2', 'SUCCESS', NOW());

-- Dữ liệu bảng LichSuSoDu
INSERT INTO LichSuSoDu
(tai_khoan_id, so_du_truoc, so_du_sau, thoi_gian) VALUES
(1, 4000000, 5000000, NOW()),
(2, 3500000, 3000000, NOW()),
(3, 6300000, 7000000, NOW()),
(4, 0, 2000000, NOW()),
(5, 10000000, 9000000, NOW()),
(6, 700000, 1000000, NOW()),
(7, 2500000, 4000000, NOW()),
(8, 6800000, 6000000, NOW()),
(9, 9200000, 8000000, NOW()),
(10, 1600000, 2500000, NOW());


/*
Procedure tính lãi suất với biến phức tạp:
CREATE OR REPLACE PROCEDURE tinh_lai_suat_thang(
    p_thang INTEGER,
    p_nam INTEGER
)
Sử dụng biến để tính lãi cho tất cả tài khoản trong tháng
*/

-- Chưa bài Kha-01
create table order_detail(
	id serial primary key,
	order_id int,
	product_name varchar(100),
	quantity int,
	unit_price numeric
);

/*
Viết một Stored Procedure có tên calculate_order_total(order_id_input INT, OUT total NUMERIC)
Tham số order_id_input: mã đơn hàng cần tính
Tham số total: tổng giá trị đơn hàng
*/
create or replace procedure calculate_order_total(order_id_input INT, OUT total NUMERIC)
language plpgsql
as $$
begin
	select sum(quantity*unit_price) into total
	from order_detail where order_id = order_id_input
	group by order_id;
end $$;

select * from order_detail;

-- insert dữ liệu
INSERT INTO order_detail (order_id, product_name, quantity, unit_price) VALUES
(1, 'Laptop Dell Inspiron', 2, 15000000),
(1, 'Chuột Logitech', 3, 350000),
(1, 'Bàn phím cơ Keychron', 1, 1800000),
(2, 'iPhone 14', 1, 22000000),
(2, 'Ốp lưng iPhone', 2, 250000),
(3, 'Tai nghe Sony WH-1000XM5', 1, 8500000),
(3, 'Sạc nhanh Anker', 2, 600000),
(4, 'Màn hình LG 27 inch', 1, 4500000),
(4, 'Cáp HDMI 2m', 3, 150000),
(5, 'MacBook Air M2', 1, 28000000),
(5, 'Hub USB-C', 1, 900000),
(6, 'Máy in HP LaserJet', 1, 6500000),
(6, 'Giấy in A4', 5, 80000),
(7, 'Router WiFi TP-Link', 1, 1200000),
(7, 'Dây mạng LAN 10m', 2, 100000),
(8, 'Ổ cứng SSD Samsung 1TB', 1, 2500000),
(8, 'USB Kingston 64GB', 2, 300000),
(9, 'Loa Bluetooth JBL', 1, 1800000),
(9, 'Pin sạc dự phòng Xiaomi', 1, 700000),
(10, 'Webcam Logitech C920', 1, 2200000);


do $$
declare
	total NUMERIC;
begin
	call calculate_order_total(1, total);
	raise notice 'Tổng giá trị đơn hàng 1: %',total;
end $$;


/*
Xuất sắc 01
*/
create table employee(
id serial primary key,
name varchar(100) not null,
department varchar(50),
salary numeric(10,2),
bonus numeric(10,2) default 0
)

INSERT INTO employee (name, department, salary, bonus) VALUES
('Nguyễn Văn An', 'IT', 1500.00, 200.00),
('Trần Thị Bình', 'HR', 1200.00, 150.00),
('Lê Văn Cường', 'IT', 1800.00, 300.00),
('Phạm Thị Dung', 'Finance', 1700.00, 250.00),
('Hoàng Văn Em', 'Sales', 1300.00, 100.00),
('Vũ Thị Hoa', 'Marketing', 1400.00, 180.00),
('Đặng Văn I', 'IT', 2000.00, 400.00),
('Bùi Thị Lan', 'HR', 1100.00, 100.00),
('Ngô Văn Minh', 'Finance', 1900.00, 350.00),
('Đỗ Thị Nga', 'Sales', 1250.00, 120.00),
('Phan Văn Oanh', 'Marketing', 1450.00, 160.00),
('Lý Thị Phương', 'IT', 2100.00, 500.00),
('Tạ Văn Quân', 'Finance', 1750.00, 220.00),
('Mai Thị Rose', 'HR', 1150.00, 130.00),
('Trịnh Văn Sơn', 'Sales', 1350.00, 150.00),
('Hà Thị Trang', 'Marketing', 1500.00, 200.00),
('Phùng Văn Uy', 'IT', 1950.00, 300.00),
('Đinh Thị Vân', 'Finance', 1650.00, 210.00),
('Chu Văn Xuân', 'Sales', 1400.00, 170.00),
('Nguyễn Thị Yến', 'HR', 1250.00, 160.00);

/*
Tạo procedure update_employee_status với yêu cầu sau:

Tham số vào:
p_emp_id INT — mã nhân viên
Tham số ra:
p_status TEXT — trạng thái sau khi cập nhật
Yêu cầu xử lý:

Nếu nhân viên không tồn tại, ném lỗi "Employee not found"
Nếu lương < 5000 → cập nhật status = 'Junior'
Nếu lương từ 5000–10000 → cập nhật status = 'Mid-level'
Nếu lương > 10000 → cập nhật status = 'Senior’
Trả ra p_status sau khi cập nhật
*/
create or replace procedure update_employee_status(
	p_emp_id INT,
	out p_status TEXT
)
language plpgsql
as $$
declare 
	salary_temp numeric(10,2);
begin
	select salary into salary_temp from employee where id=p_emp_id;
	
	if not exists (select * from employee where id = p_emp_id) then
		raise notice 'Employee not found';
	else
		if salary_temp < 5000 then
			-- update employee set  status = 'Junior' where id = p_emp_id;
			p_status := 'Junior';
		else if salary_temp<10000 then
				-- update employee set  status = 'Mid-level' where id = p_emp_id;
				p_status := 'Mid-level';
			 else
			 	-- update employee set  status = 'Senior' where id = p_emp_id;
				p_status := 'Senior';
			end if;
		end if;	
	end if;
end $$;


update employee set salary = 20000 where id = 7;
-- test
do $$
declare
	p_status TEXT;
begin
	call update_employee_status(7,p_status);
	raise notice 'Trạng thái cập nhật la: %',p_status;
end $$;


