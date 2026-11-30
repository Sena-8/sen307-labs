USE sen307_11274;
DESCRIBE Enrolment;

-- =====================================================================
-- PART 1: THE VIEW  student_course_summary
-- A view is a saved query. It stores no data of its own.
-- =====================================================================
CREATE OR REPLACE VIEW student_course_summary AS
SELECT s.student_id, s.matric_no, s.full_name,
       COUNT(e.course_id) AS total_courses
FROM Student s
LEFT JOIN Enrolment e ON s.student_id = e.student_id
GROUP BY s.student_id, s.matric_no, s.full_name;

SELECT * FROM student_course_summary ORDER BY total_courses DESC;

SELECT *
FROM student_course_summary
WHERE total_courses >= 3
ORDER BY total_courses DESC;

-- WHY A VIEW IS BETTER THAN COPYING THE SAME JOIN INTO EVERY QUERY:
-- 1. Write once, reuse everywhere: any query can just SELECT from the view
--    instead of retyping the JOIN and GROUP BY, so there are fewer typing mistakes.
-- 2. One place to maintain: if the logic changes (e.g. a new column), I change
--    the view once and every query using it is updated automatically.
-- 3. Simpler and safer: users see a clean result and do not need to know the
--    table structure. The view holds no data, so it is always up to date.


-- =====================================================================
-- PART 2: THE STORED PROCEDURE  enroll_student
-- Enrols a student only if not already registered for that course.
-- DELIMITER // is needed so the semicolons inside the procedure body
-- do not end the CREATE PROCEDURE statement early.
-- =====================================================================
DROP PROCEDURE IF EXISTS enroll_student;
DELIMITER //
CREATE PROCEDURE enroll_student(IN p_student_id INT, IN p_course_id INT)
BEGIN
    -- IF logic: check for an existing registration first
    IF NOT EXISTS (
        SELECT 1 FROM Enrolment
        WHERE student_id = p_student_id AND course_id = p_course_id
    ) THEN
        INSERT INTO Enrolment (student_id, course_id)
        VALUES (p_student_id, p_course_id);
        SELECT 'Enrolment successful' AS message;
    ELSE
        SELECT 'Student is already registered for this course' AS message;
    END IF;
END //
DELIMITER ;

-- Helper: find a student/course pair that is NOT enrolled yet.
-- Run this, then put the ids you get into @test_student and @test_course below.
SELECT s.student_id, c.course_id
FROM Student s
CROSS JOIN Course c
WHERE s.matric_no NOT LIKE 'CAP%'
  AND NOT EXISTS (SELECT 1 FROM Enrolment e
                  WHERE e.student_id = s.student_id AND e.course_id = c.course_id)
LIMIT 5;

-- Change these two ids to suit YOUR data (the sheet used 19 and 2)
SET @test_student = 19;
SET @test_course  = 2;

CALL enroll_student(@test_student, @test_course);  
CALL enroll_student(@test_student, @test_course);  

-- =====================================================================
-- PART 3: THE TRIGGER  trg_enrolment_capacity
-- Business rule: a course cannot have more than 40 students in a session.
-- BEFORE INSERT runs for every new row, however it is inserted.
-- NOTE: <=> is the NULL-safe equals. It makes the rule work even if
-- academic_session is NULL on rows inserted without a session
-- (with a plain = a NULL session would never match and the trigger
-- would silently never fire).
-- =====================================================================
DROP TRIGGER IF EXISTS trg_enrolment_capacity;
DELIMITER //
CREATE TRIGGER trg_enrolment_capacity
BEFORE INSERT ON Enrolment
FOR EACH ROW
BEGIN
    DECLARE current_count INT;

    -- How many students are already in this course for this session?
    SELECT COUNT(*) INTO current_count
    FROM Enrolment
    WHERE course_id = NEW.course_id
      AND academic_session <=> NEW.academic_session;

    -- 40 already enrolled means this would be the 41st, so reject it
    IF current_count >= 40 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Enrolment rejected: course has reached its maximum capacity of 40 students';
    END IF;
END //
DELIMITER ;

-- =====================================================================
-- PART 4: TESTING THE TRIGGER
-- =====================================================================

-- 1. Create 40 temporary test students (CAP0001 ... CAP0040)
SET SESSION cte_max_recursion_depth = 1000;
INSERT INTO Student (matric_no, full_name)
WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 40)
SELECT CONCAT('CAP', LPAD(n, 4, '0')), CONCAT('Capacity Test ', n) FROM seq;

-- 2. Fill course 3 up to exactly 40 students
SET @needed = 40 - (SELECT COUNT(*) FROM Enrolment WHERE course_id = 3);
PREPARE fill FROM
  'INSERT INTO Enrolment (student_id, course_id)
   SELECT student_id, 3 FROM Student
   WHERE matric_no LIKE ''CAP%'' ORDER BY student_id LIMIT ?';
EXECUTE fill USING @needed;
DEALLOCATE PREPARE fill;

SELECT COUNT(*) AS students_in_course_3 FROM Enrolment WHERE course_id = 3;  -- must be 40

-- One extra test student who is guaranteed NOT to be in course 3 yet.
INSERT INTO Student (matric_no, full_name) VALUES ('CAP0041', 'Capacity Test 41');
SET @extra_student = (SELECT student_id FROM Student WHERE matric_no = 'CAP0041');

-- 3. The 41st enrolment must be rejected by the trigger.
--    A variable is used because MySQL does not allow a subquery directly
--    inside CALL arguments.
CALL enroll_student(@extra_student, 3);


SELECT COUNT(*) AS students_in_course_3 FROM Enrolment WHERE course_id = 3;  -- still 40

-- 4. Remove the temporary test data.
--    Safe update mode (Error 1175) is switched off just for the deletes.
SET SQL_SAFE_UPDATES = 0;

DELETE FROM Enrolment
WHERE student_id IN (SELECT student_id FROM Student WHERE matric_no LIKE 'CAP%');

DELETE FROM Student WHERE matric_no LIKE 'CAP%';

SET SQL_SAFE_UPDATES = 1;

-- Final check: both should return 0
SELECT COUNT(*) AS cap_students_left FROM Student WHERE matric_no LIKE 'CAP%';
SELECT COUNT(*) AS cap_enrolments_left
FROM Enrolment WHERE student_id NOT IN (SELECT student_id FROM Student);
CALL enroll_student(@test_student, @test_course)
