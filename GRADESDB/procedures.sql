USE grades;

DELIMITER //

-- Ejemplo 1 (RF02): borra todas las notas del alumno con el DNI indicado
CREATE OR REPLACE PROCEDURE p_delete_student_grades(
    IN p_student_dni CHAR(9)
)
BEGIN
    DECLARE v_student_id INT;

    -- El DNI está en people; el id del alumno es el de la persona (herencia)
    SELECT student_id INTO v_student_id
    FROM people p
    JOIN students s ON s.student_id = p.person_id
    WHERE p.dni = p_student_dni;

    DELETE FROM grades WHERE student_id = v_student_id;
END //

-- Ejemplo 2: borra todos los datos sin borrar las tablas.
-- Primero las tablas que referencian a otras y después las referenciadas
CREATE OR REPLACE PROCEDURE p_delete_all_data()
BEGIN
    DELETE FROM grades;
    DELETE FROM teaching_loads;
    DELETE FROM students_groups;
    DELETE FROM students_subjects;
    DELETE FROM groups;
    DELETE FROM subjects;
    DELETE FROM students;
    DELETE FROM professors;
    DELETE FROM degrees;
    DELETE FROM people;
END //

-- Ejemplo 3: devuelve en p_average la nota media del alumno (NULL si no tiene notas)
CREATE OR REPLACE PROCEDURE p_student_average(
    IN p_student_id INT,
    OUT p_average DECIMAL(4,2)
)
BEGIN
    SELECT AVG(grade_value) INTO p_average
    FROM grades
    WHERE student_id = p_student_id;
END //

DELIMITER ;
DELIMITER //

-- Ejemplo 4: sube un 15 % las notas entre 4.5 y 8 de un grupo en una
-- convocatoria (sin pasar de 10) y muestra cuántas notas ha cambiado
CREATE OR REPLACE PROCEDURE p_boost_group_grades(
    IN p_group_id INT,
    IN p_exam_call VARCHAR(20)
)
BEGIN
    DECLARE v_affected_rows INT;
    DECLARE v_group_name VARCHAR(40);

    SELECT group_name INTO v_group_name
    FROM groups
    WHERE group_id = p_group_id;

    UPDATE grades
    -- LEAST devuelve el menor de los dos: la nota no pasa de 10
    SET grade_value = LEAST(grade_value * 1.15, 10.0)
    WHERE group_id = p_group_id
      AND exam_call = p_exam_call
      AND grade_value BETWEEN 4.5 AND 8.0;

    -- ROW_COUNT(): filas modificadas por la última sentencia (el UPDATE)
    SET v_affected_rows = ROW_COUNT();

    SELECT v_group_name AS group_name,
           v_affected_rows AS updated_grades;
END //

-- Ejemplo 5: asigna las matrículas de honor de un grupo en una convocatoria:
-- a las mejores notas a partir de 9, como máximo al 5 % de los alumnos del grupo
CREATE OR REPLACE PROCEDURE p_assign_honors(
    IN p_group_id INT,
    IN p_exam_call VARCHAR(20)
)
BEGIN
    DECLARE v_total_students INT;
    DECLARE v_max_honors INT;

    SELECT COUNT(*) INTO v_total_students
    FROM students_groups
    WHERE group_id = p_group_id;

    -- FLOOR redondea hacia abajo: con menos de 20 alumnos no hay matrículas
    SET v_max_honors = FLOOR(v_total_students * 0.05);

    IF v_max_honors = 0 THEN
        SELECT CONCAT('No se pueden asignar matrículas de honor: ',
                      'el 5% de ', v_total_students,
                      ' estudiantes matriculados es 0') AS mensaje;
    ELSE
        -- Se quitan las matrículas anteriores para volver a asignarlas
        UPDATE grades
        SET with_honors = 0
        WHERE group_id = p_group_id
          AND exam_call = p_exam_call;

        -- MariaDB no admite LIMIT en una subconsulta con IN: por eso las notas
        -- elegidas se calculan en una tabla derivada (selected_grades)
        UPDATE grades
        SET with_honors = 1
        WHERE grade_id IN (
            SELECT selected_grades.grade_id
            FROM (
                SELECT grade_id
                FROM grades
                WHERE group_id = p_group_id
                  AND exam_call = p_exam_call
                  AND grade_value >= 9.0
                ORDER BY grade_value DESC
                LIMIT v_max_honors
            ) AS selected_grades
        );
    END IF;
END //

DELIMITER ;

CREATE OR REPLACE PROCEDURE p_create_group_with_teaching_load(
    IN p_subject_id INT,
    IN p_group_name VARCHAR(40),
    IN p_activity VARCHAR(15),
    IN p_academic_year YEAR,
    IN p_professor_id INT,
    IN p_credits DECIMAL(4,1)
)
BEGIN
    DECLARE v_group_id INT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    INSERT INTO groups(subject_id, group_name, activity, academic_year)
    VALUES (p_subject_id, p_group_name, p_activity, p_academic_year);

    SET v_group_id = LAST_INSERT_ID();

    INSERT INTO teaching_loads(professor_id, group_id, credits)
    VALUES (p_professor_id, v_group_id, p_credits);

    COMMIT;
END //


CALL p_populate();
CALL p_delete_student_grades('10000016R');
CALL p_student_average(6, @media); SELECT @media;
CALL p_boost_group_grades(1, 'Segunda');
CALL p_assign_honors(1, 'Primera');
CALL p_create_group_with_teaching_load(12, 'T1', 'Teoría', 2024, 2, 3.0);
CALL p_create_group_with_teaching_load(12, 'L1', 'Laboratorio', 2024, 9999, 1.5);  -- debe dar error 1452
SELECT * FROM groups WHERE subject_id = 12;  -- solo T1, sin L1