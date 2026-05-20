CREATE TABLE students (
    student_id int,
    name varchar(50),
    grade float
);



SELECT * FROM students;

SELECT name, grade
FROM students  
WHERE grade >= 5.0
AND grade NOT IN ('F','D')
GROUP BY student_id
ORDER BY grade
LIMIT 10;