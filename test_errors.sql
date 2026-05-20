-- Λάθος σειρά όρων
SELECT * FROM students LIMIT 5 WHERE id = 1;

-- Πίνακας που δεν υπάρχει
SELECT * FROM nonexistent;

-- Λείπει το semicolon
SELECT * FROM students