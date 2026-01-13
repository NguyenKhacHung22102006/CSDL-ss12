

-- 1. Xóa database cũ nếu có (để tránh lỗi trùng lặp)
DROP DATABASE IF EXISTS SocialNetwork;

-- 2. Tạo mới và sử dụng
CREATE DATABASE SocialNetwork;
USE SocialNetwork;

-- 3. Tạo bảng Users (Tạo trước vì các bảng khác cần user_id)
CREATE TABLE Users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 4. Tạo bảng Posts
CREATE TABLE Posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- 5. Tạo bảng Comments
CREATE TABLE Comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES Posts(post_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- 6. Tạo bảng Friends
CREATE TABLE Friends (
    user_id INT,
    friend_id INT,
    status VARCHAR(20),
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, friend_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (friend_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    CONSTRAINT chk_status CHECK (status IN ('pending', 'accepted'))
);

-- 7. Tạo bảng Likes
CREATE TABLE Likes (
    user_id INT,
    post_id INT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, post_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (post_id) REFERENCES Posts(post_id) ON DELETE CASCADE
);


-- 1. Thêm Users
INSERT INTO Users (username, password, email) VALUES 
('nguyenvana', 'pass123', 'vana@gmail.com'),
('tranvanb', 'pass456', 'vanb@gmail.com'),
('lethic', 'pass789', 'thic@gmail.com'),
('phamvand', 'pass321', 'vand@gmail.com'),
('hoangthie', 'pass654', 'thie@gmail.com');

-- 2. Thêm Posts
INSERT INTO Posts (user_id, content) VALUES 
(1, 'Hôm nay trời đẹp quá! Code SQL thật vui.'),
(1, 'Đang học về Stored Procedure, ai có tài liệu hay không?'),
(2, 'Hello mọi người, mình là thành viên mới.'),
(3, 'Check-in tại quán cà phê học bài.'),
(4, 'Có ai biết cách tối ưu Index không?');

-- 3. Thêm Comments
INSERT INTO Comments (post_id, user_id, content) VALUES 
(1, 2, 'Đúng vậy, trời rất đẹp.'),
(1, 3, 'SQL khó nhưng thú vị mà.'),
(2, 4, 'Mình có tài liệu này hay lắm, inbox nhé.'),
(3, 1, 'Chào mừng bạn mới!');

-- 4. Thêm Likes
INSERT INTO Likes (user_id, post_id) VALUES 
(2, 1), (3, 1), (4, 1), 
(1, 3), (4, 3);

-- 5. Thêm Friends
INSERT INTO Friends (user_id, friend_id, status) VALUES 
(1, 2, 'accepted'),
(1, 3, 'accepted'),
(2, 4, 'pending');
USE SocialNetwork;

-- ====================================================
-- PHẦN 3: TẠO VIEWS & INDEXES (Tối ưu & Bảo mật)
-- ====================================================

-- 1. View thông tin công khai (Ẩn mật khẩu, email)
CREATE OR REPLACE VIEW vw_public_users AS
SELECT user_id, username, created_at
FROM Users;

-- 2. View Newsfeed (Bài viết kèm tên người đăng)
CREATE OR REPLACE VIEW vw_newsfeed AS
SELECT p.post_id, u.username, p.content, p.created_at
FROM Posts p
JOIN Users u ON p.user_id = u.user_id
ORDER BY p.created_at DESC;

-- 3. Tạo Index để tăng tốc tìm kiếm
-- Index tìm nhanh theo tên đăng nhập
CREATE INDEX idx_username ON Users(username);
-- Index tìm nhanh bài viết của 1 người dùng cụ thể
CREATE INDEX idx_posts_userid ON Posts(user_id);

-- ====================================================
-- PHẦN 4: STORED PROCEDURES (Xử lý nghiệp vụ)
-- ====================================================
DELIMITER $$

-- 1. Thủ tục Đăng bài viết (sp_create_post)
-- Input: ID người đăng, Nội dung
DROP PROCEDURE IF EXISTS sp_create_post $$
CREATE PROCEDURE sp_create_post(
    IN p_user_id INT,
    IN p_content TEXT
)
BEGIN
    -- Kiểm tra User có tồn tại không
    IF EXISTS (SELECT 1 FROM Users WHERE user_id = p_user_id) THEN
        INSERT INTO Posts (user_id, content) VALUES (p_user_id, p_content);
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Người dùng không tồn tại!';
    END IF;
END $$

-- 2. Thủ tục Thống kê bài viết (sp_count_posts)
-- Input: ID người dùng -> Output: Tổng số bài
DROP PROCEDURE IF EXISTS sp_count_posts $$
CREATE PROCEDURE sp_count_posts(
    IN p_user_id INT,
    OUT p_total_posts INT
)
BEGIN
    SELECT COUNT(*) INTO p_total_posts
    FROM Posts
    WHERE user_id = p_user_id;
END $$

-- 3. Thủ tục Gợi ý kết bạn (sp_suggest_friends)
-- Logic: Gợi ý những người CHƯA kết bạn với mình
DROP PROCEDURE IF EXISTS sp_suggest_friends $$
CREATE PROCEDURE sp_suggest_friends(
    IN p_user_id INT
)
BEGIN
    SELECT user_id, username 
    FROM Users
    WHERE user_id != p_user_id -- Không gợi ý chính mình
    AND user_id NOT IN (
        -- Lọc những người đã là bạn (hoặc đã gửi lời mời)
        SELECT friend_id FROM Friends WHERE user_id = p_user_id
        UNION
        SELECT user_id FROM Friends WHERE friend_id = p_user_id
    )
    LIMIT 5; -- Gợi ý tối đa 5 người
END $$

DELIMITER ;



-- 1. Thử đăng bài mới cho User 1
CALL sp_create_post(1, 'Đây là bài viết test từ Procedure!');

-- 2. Xem Newsfeed cập nhật
SELECT * FROM vw_newsfeed;

-- 3. Gợi ý bạn bè cho User 1
CALL sp_suggest_friends(1);
-- Kiểm tra kết quả
SELECT * FROM Users;
SELECT * FROM Posts;