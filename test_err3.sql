-- =========================================
-- test_err1.sql - Λάθος σειρά όρων SELECT
-- Αναμενόμενο: Συντακτικό σφάλμα γραμμής 5
-- =========================================

CREATE TABLE students ( id int, name varchar(50), grade float );

SELECT * FROM students LIMIT 5 WHERE grade > 5.0;
