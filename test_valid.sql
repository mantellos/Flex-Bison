-- =========================================
-- test_valid.sql - Ορθές εντολές mySQLq
-- Αναμενόμενο αποτέλεσμα: Συντακτικά ορθό πρόγραμμα.
-- =========================================

-- 1. Απλό CREATE TABLE
CREATE TABLE students (
    id int,
    name varchar(50),
    grade float
);

-- 2. SELECT με WHERE, ORDER BY, LIMIT
SELECT name, grade
FROM students
WHERE grade >= 5.0
ORDER BY grade
LIMIT 10;

-- 3. SELECT με AND/OR στο WHERE
SELECT id, name
FROM students
WHERE grade >= 5.0 AND grade <= 10.0;

-- 4. SELECT με NOT IN
SELECT name
FROM students
WHERE id NOT IN (1, 2, 3);

-- 5. SELECT με GROUP BY
SELECT id
FROM students
GROUP BY id;

-- 6. SELECT * χωρίς WHERE
SELECT *
FROM students;

-- 7. Δεύτερος πίνακας και JOIN
CREATE TABLE courses (
    course_id int,
    title varchar(100),
    student_id int
);

SELECT *
FROM students
JOIN courses ON students.id = courses.student_id;

-- 8. JOIN με aliases
SELECT s.name, c.title
FROM students AS s
JOIN courses AS c ON s.id = c.student_id;

-- 9. Πολλαπλά WHERE conditions με παρενθέσεις
SELECT *
FROM students
WHERE (grade >= 5.0 AND grade <= 10.0) OR id = 1;

-- 10. SELECT με όλους τους όρους μαζί
SELECT id, name
FROM students
WHERE grade > 5.0
GROUP BY id
ORDER BY grade
LIMIT 5;
