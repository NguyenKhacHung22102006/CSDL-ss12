
DROP DATABASE IF EXISTS SocialNetworkDB;
CREATE DATABASE SocialNetworkDB;
USE SocialNetworkDB;

-- 1. Bảng Users
CREATE TABLE Users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    status ENUM('active', 'banned') DEFAULT 'active', -- Cột này phục vụ bài tập mức Giỏi
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- 2. Bảng Posts
CREATE TABLE Posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- 3. Bảng Comments
CREATE TABLE Comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES Posts(post_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- 4. Bảng Friends
CREATE TABLE Friends (
    user_id INT,
    friend_id INT,
    status VARCHAR(20) CHECK (status IN ('pending','accepted')),
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, friend_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (friend_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- 5. Bảng Likes
CREATE TABLE Likes (
    user_id INT,
    post_id INT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, post_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (post_id) REFERENCES Posts(post_id) ON DELETE CASCADE
);

INSERT INTO Users (username, password, email, status) VALUES 
('nguyenvana', 'pass123', 'a@gmail.com', 'active'),
('tranvanb', 'pass456', 'b@gmail.com', 'active'),
('lethic', 'pass789', 'c@gmail.com', 'active'),
('phamvand', 'pass111', 'd@gmail.com', 'banned'), -- User bị khóa để test
('nguyenuser', 'pass222', 'e@gmail.com', 'active');

INSERT INTO Posts (user_id, content) VALUES 
(1, 'Hôm nay trời đẹp quá!'),
(1, 'Đang làm Mini Project SQL.'),
(2, 'Hello cả nhà, mình là thành viên mới.'),
(3, 'Cần tìm bạn học nhóm Database.');

-- Bài 2: View hiển thị thông tin công khai
CREATE VIEW vw_public_users AS
SELECT user_id, username, created_at
FROM Users;

-- Bài 3: Index cho username
CREATE INDEX idx_username ON Users(username);


-- Bài 4: Procedure đăng bài viết
DELIMITER $$
CREATE PROCEDURE sp_create_post(
    IN p_user_id INT,
    IN p_content TEXT
)
BEGIN
    IF EXISTS (SELECT 1 FROM Users WHERE user_id = p_user_id) THEN
        INSERT INTO Posts (user_id, content) VALUES (p_user_id, p_content);
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: User không tồn tại!';
    END IF;
END $$
DELIMITER ;

-- Bài 5: View News Feed (7 ngày gần nhất)
CREATE VIEW vw_recent_posts AS
SELECT p.post_id, u.username, p.content, p.created_at
FROM Posts p
JOIN Users u ON p.user_id = u.user_id
WHERE p.created_at >= DATE_SUB(NOW(), INTERVAL 7 DAY);

-- Bài 6: Index tối ưu tìm kiếm bài viết
CREATE INDEX idx_posts_userid ON Posts(user_id);
CREATE INDEX idx_user_created ON Posts(user_id, created_at);

-- Bài 7: Thống kê số bài viết (OUT Parameter)
DELIMITER $$
CREATE PROCEDURE sp_count_posts(
    IN p_user_id INT,
    OUT p_total INT
)
BEGIN
    SELECT COUNT(*) INTO p_total
    FROM Posts
    WHERE user_id = p_user_id;
END $$
DELIMITER ;


-- Bài 8: View quản lý user đang hoạt động (WITH CHECK OPTION)
CREATE VIEW vw_active_users AS
SELECT user_id, username, email, status
FROM Users
WHERE status = 'active'
WITH CHECK OPTION;

-- Bài 9: Procedure gửi lời mời kết bạn
DELIMITER $$
CREATE PROCEDURE sp_add_friend(
    IN p_user_id INT,
    IN p_friend_id INT
)
BEGIN
    -- Kiểm tra logic: Không tự kết bạn, chưa kết bạn trước đó
    IF p_user_id = p_friend_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Không thể kết bạn với chính mình';
    ELSEIF EXISTS (SELECT 1 FROM Friends WHERE user_id = p_user_id AND friend_id = p_friend_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Đã gửi lời mời hoặc đã là bạn bè';
    ELSE
        INSERT INTO Friends (user_id, friend_id, status) VALUES (p_user_id, p_friend_id, 'pending');
    END IF;
END $$
DELIMITER ;

-- Bài 10: Procedure gợi ý bạn bè (Logic: Chưa kết bạn)
DELIMITER $$
CREATE PROCEDURE sp_suggest_friends(
    IN p_user_id INT,
    INOUT p_limit INT
)
BEGIN
    SELECT u.user_id, u.username
    FROM Users u
    WHERE u.user_id != p_user_id
    AND u.user_id NOT IN (
        SELECT friend_id FROM Friends WHERE user_id = p_user_id
    )
    LIMIT p_limit;
END $$
DELIMITER ;

-- Bài 11: Thống kê tương tác (Top Posts)
CREATE INDEX idx_likes_post ON Likes(post_id);

CREATE VIEW vw_top_posts AS
SELECT p.post_id, p.content, COUNT(l.user_id) AS total_likes
FROM Posts p
LEFT JOIN Likes l ON p.post_id = l.post_id
GROUP BY p.post_id, p.content
ORDER BY total_likes DESC
LIMIT 5;


-- Bài 12: Quản lý bình luận
DELIMITER $$
CREATE PROCEDURE sp_add_comment(
    IN p_user_id INT,
    IN p_post_id INT,
    IN p_content TEXT
)
BEGIN
    DECLARE v_user_exists INT DEFAULT 0;
    DECLARE v_post_exists INT DEFAULT 0;
    
    SELECT COUNT(*) INTO v_user_exists FROM Users WHERE user_id = p_user_id;
    SELECT COUNT(*) INTO v_post_exists FROM Posts WHERE post_id = p_post_id;
    
    IF v_user_exists = 0 OR v_post_exists = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: User hoặc Post không tồn tại';
    ELSE
        INSERT INTO Comments (post_id, user_id, content) VALUES (p_post_id, p_user_id, p_content);
    END IF;
END $$
DELIMITER ;

CREATE VIEW vw_post_comments AS
SELECT c.content, u.username, c.created_at
FROM Comments c
JOIN Users u ON c.user_id = u.user_id;

-- Bài 13: Quản lý lượt thích (Chặn trùng lặp)
DELIMITER $$
CREATE PROCEDURE sp_like_post(
    IN p_user_id INT,
    IN p_post_id INT
)
BEGIN
    IF EXISTS (SELECT 1 FROM Likes WHERE user_id = p_user_id AND post_id = p_post_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User đã thích bài viết này rồi';
    ELSE
        INSERT INTO Likes (user_id, post_id) VALUES (p_user_id, p_post_id);
    END IF;
END $$
DELIMITER ;

CREATE VIEW vw_post_likes AS
SELECT post_id, COUNT(*) AS total_likes
FROM Likes
GROUP BY post_id;

-- Bài 14: Tìm kiếm đa năng (User hoặc Post)
DELIMITER $$
CREATE PROCEDURE sp_search_social(
    IN p_option INT, -- 1: User, 2: Post
    IN p_keyword VARCHAR(100)
)
BEGIN
    IF p_option = 1 THEN
        SELECT user_id, username, email FROM Users WHERE username LIKE CONCAT('%', p_keyword, '%');
    ELSEIF p_option = 2 THEN
        SELECT post_id, content, created_at FROM Posts WHERE content LIKE CONCAT('%', p_keyword, '%');
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Option không hợp lệ';
    END IF;
END $$
DELIMITER ;


-- 1. Test đăng bài mới
CALL sp_create_post(1, 'Bài viết kiểm tra Procedure');

-- 2. Test đếm bài viết
SET @total = 0;
CALL sp_count_posts(1, @total);
SELECT @total AS 'Số bài viết của User 1';

-- 3. Test gửi lời mời kết bạn (1 gửi cho 2)
CALL sp_add_friend(1, 2);

-- 4. Test gợi ý bạn bè (Gợi ý cho User 1 tối đa 2 người)
SET @limit_val = 2;
CALL sp_suggest_friends(1, @limit_val);

-- 5. Test Like và Comment
CALL sp_like_post(2, 1); -- User 2 like bài 1
CALL sp_like_post(3, 1); -- User 3 like bài 1
CALL sp_add_comment(2, 1, 'Bài viết rất hay!');

-- 6. Test Tìm kiếm
CALL sp_search_social(1, 'nguyen'); -- Tìm user tên có chữ nguyen
CALL sp_search_social(2, 'Project'); -- Tìm bài viết có chữ Project

-- 7. Kiểm tra các View thống kê
SELECT * FROM vw_top_posts;      -- Xem bài viết nhiều like nhất
SELECT * FROM vw_post_likes;     -- Xem thống kê like
SELECT * FROM vw_recent_posts;   -- Xem newsfeed