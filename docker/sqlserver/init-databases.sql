-- TNEnglish: điểm vào sqlcmd của Docker cho bộ schema + catalog hiện hành.
-- SQL thực thi được quản lý trong dbchangelog theo chính sách repo.
-- Mount bắt buộc: ./dbchangelog/current:/bootstrap:ro, chỉ dùng bộ mới nhất.
-- Không chạy bằng JDBC/SSMS thường nếu chưa bật SQLCMD mode và mount /bootstrap.
-- Không DROP/reset/restore DB đã có. DB đang dùng phải nâng cấp bằng migration mới.
-- Khi schema/catalog thay đổi: tạo snapshot SQL mới + cập nhật dispatcher/manifest cùng thay đổi.
:on error exit
:r /bootstrap/245_docker_bootstrap_current.sql
