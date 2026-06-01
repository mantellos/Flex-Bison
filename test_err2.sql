-- =========================================
-- test_err2.sql - Άγνωστο alias στο JOIN
-- Αναμενόμενο: Σημασιολογικό σφάλμα - άγνωστο alias 'x'
-- =========================================

CREATE TABLE students ( id int, name varchar(50) );
CREATE TABLE courses ( course_id int, student_id int );

SELECT *
FROM students AS s
JOIN courses ON x.id = courses.student_id;
