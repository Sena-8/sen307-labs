USE sen307_11274;
-- ---------------------------------------------------------------------------- 
-- Task 1: Count students enrolled in each course (including 0 enrolments) 
-- Why COUNT(e.student_id) gives 0 for empty courses: 
-- A LEFT JOIN keeps all Course rows. For a course with no matching Enrolment 
-- rows, all columns from Enrolment (including e.student_id) are NULL. 
-- COUNT(column_name) ignores NULL values, returning 0 rather than counting 
-- the NULL-padded join row (which COUNT(*) would count as 1). 
-- ---------------------------------------------------------------------------- 
SELECT  
    c.course_title, 
    COUNT(e.student_id) AS total_students 
FROM Course c 
LEFT JOIN Enrolment e  
    ON c.course_id = e.course_id 
GROUP BY  
    c.course_id,  
    c.course_title 
ORDER BY  
    total_students DESC;
    
    -- ---------------------------------------------------------------------------- 
    -- Task 2: Courses with more than a given number of students using HAVING 
    -- Thresholds tested: 3, 5, and 7 
    -- ---------------------------------------------------------------------------- 
 -- Threshold > 3 
SELECT  
    c.course_title, 
    COUNT(e.student_id) AS total_students 
FROM Course c 
LEFT JOIN Enrolment e  
    ON c.course_id = e.course_id 
GROUP BY  
    c.course_id,  
    c.course_title 
HAVING COUNT(e.student_id) > 3 
ORDER BY total_students DESC; 
 -- Threshold > 5 (matches worked example) 
SELECT  
    c.course_title, 
    COUNT(e.student_id) AS total_students 
FROM Course c 
LEFT JOIN Enrolment e  
    ON c.course_id = e.course_id 
GROUP BY  
    c.course_id,  
    c.course_title 
HAVING COUNT(e.student_id) > 5 
ORDER BY total_students DESC; 
 -- Threshold > 7 
SELECT  
    c.course_title, 
    COUNT(e.student_id) AS total_students 
FROM Course c 
LEFT JOIN Enrolment e  
    ON c.course_id = e.course_id 
GROUP BY  
    c.course_id,  
    c.course_title 
HAVING COUNT(e.student_id) > 7 
ORDER BY total_students DESC;

-- ---------------------------------------------------------------------------- 
-- Task 3: Average number of courses taken per student (including 0 courses) 
-- ---------------------------------------------------------------------------- 
SELECT  
    ROUND(AVG(course_count), 2) AS avg_courses_per_student 
FROM ( 
    SELECT  
        s.student_id, 
        COUNT(e.course_id) AS course_count 
    FROM Student s 
    LEFT JOIN Enrolment e  
        ON s.student_id = e.student_id 
    GROUP BY s.student_id 
) AS per_student;

-- ---------------------------------------------------------------------------- 
-- Task 4 (Non-correlated subquery): Students not enrolled in any course 
-- Comparison with Week 7, Task 3: 
-- Both find unenrolled students. NOT IN runs the subquery once to build a 
-- list of enrolled student_ids (watch out for NULLs in Enrolment.student_id, 
-- as NOT IN with a NULL returns no rows—add `WHERE student_id IS NOT NULL` 
-- if needed), whereas a LEFT JOIN ... WHERE e.student_id IS NULL achieves the same result via a join/anti-join pattern. 
-- ---------------------------------------------------------------------------- 
SELECT  
    s.student_id, 
    s.full_name 
FROM Student s 
WHERE s.student_id NOT IN ( 
    SELECT e.student_id 
    FROM Enrolment e 
    WHERE e.student_id IS NOT NULL 
);

-- ---------------------------------------------------------------------------- 
-- Task 5 (Correlated subquery): Top-enrolled student(s) per department 
-- Ties are allowed because we compare against the max count in the department. 
-- ---------------------------------------------------------------------------- 
SELECT  
    d.dept_name, 
    s.full_name, 
    ( 
        SELECT COUNT(*) 
        FROM Enrolment e 
        WHERE e.student_id = s.student_id 
    ) AS courses 
FROM Student s 
JOIN Department d  
    ON s.dept_id = d.dept_id 
WHERE ( 
    SELECT COUNT(*) 
    FROM Enrolment e 
    WHERE e.student_id = s.student_id 
) = ( 
    SELECT MAX(dept_student_courses) 
    FROM ( 
        SELECT COUNT(*) AS dept_student_courses 
        FROM Student s2 
        JOIN Enrolment e2  
            ON s2.student_id = e2.student_id 
        WHERE s2.dept_id = s.dept_id 
        GROUP BY s2.student_id 
    ) AS dept_counts 
) 
ORDER BY d.dept_name, s.full_name;