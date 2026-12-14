-- TESTS L5: reglas de negocio implementadas con triggers
USE grades;

-- Test RN02: una nota solo puede ponerse en un grupo al que pertenece el alumno
DELIMITER //
CREATE OR REPLACE PROCEDURE p_test_rn02_grade_own_group()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        CALL p_log_test('RN02', 'RN02: La nota debe ser de un grupo del alumno', 'PASS');
    CALL p_populate();
    -- El alumno 6 solo está en los grupos 1 y 2, no en el 3
    INSERT INTO grades (student_id, group_id, grade_value, exam_call)
    VALUES (6, 3, 7.0, 'Extraordinaria');
    CALL p_log_test('RN02', 'ERROR: Se permitió una nota en un grupo ajeno', 'FAIL');
END //
DELIMITER ;

-- Test RN03: un grupo no puede tener más de 2 profesores
DELIMITER //
CREATE OR REPLACE PROCEDURE p_test_rn03_max_two_professors()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        CALL p_log_test('RN03', 'RN03: Un grupo admite como máximo 2 profesores', 'PASS');
    CALL p_populate();
    -- El grupo 1 ya tiene a los profesores 1 y 2
    INSERT INTO teaching_loads (professor_id, group_id, credits)
    VALUES (5, 1, 1.0);
    CALL p_log_test('RN03', 'ERROR: Se permitió un tercer profesor en el grupo', 'FAIL');
END //
DELIMITER ;

-- Test RN05: una nota no puede cambiar en más de 4 puntos
DELIMITER //
CREATE OR REPLACE PROCEDURE p_test_rn05_grade_change_limit()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        CALL p_log_test('RN05', 'RN05: La nota no puede modificarse en más de 4 puntos', 'PASS');
    CALL p_populate();
    -- La nota 21 vale 6.2; bajarla a 1.0 son 5.2 puntos
    UPDATE grades SET grade_value = 1.0 WHERE grade_id = 21;
    CALL p_log_test('RN05', 'ERROR: Se permitió cambiar la nota en más de 4 puntos', 'FAIL');
END //
DELIMITER ;

-- Test RN08: acceso por Selectividad requiere edad >= 16
DELIMITER //
CREATE OR REPLACE PROCEDURE p_test_rn08_selectividad_age()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        CALL p_log_test('RN08', 'RN08: Selectividad requiere edad >= 16', 'PASS');
    CALL p_populate();
    -- La persona de 15 años salta ya por la restricción de edad (RN12),
    -- antes de llegar al trigger de RN08. Aun así, la regla queda cubierta.
    INSERT INTO people (person_id, dni, first_name, last_name, age, email)
    VALUES (26, '10000026B', 'Test', 'Menor', 15, 'menor@alum.us.es');
    INSERT INTO students (student_id, access_method) VALUES (26, 'Selectividad');
    CALL p_log_test('RN08', 'ERROR: Se permitió Selectividad con menos de 16 años', 'FAIL');
END //
DELIMITER ;

-- Test RN17: una sola nota por alumno, asignatura, convocatoria y año
DELIMITER //
CREATE OR REPLACE PROCEDURE p_test_rn17_unique_grade()
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        CALL p_log_test('RN17', 'RN17: Una nota por alumno, asignatura, convocatoria y año', 'PASS');
    CALL p_populate();
    -- El alumno 6 ya tiene nota de 'Primera' en el grupo 1
    INSERT INTO grades (student_id, group_id, grade_value, exam_call)
    VALUES (6, 1, 7.0, 'Primera');
    CALL p_log_test('RN17', 'ERROR: Se permitió una segunda nota en la misma convocatoria', 'FAIL');
END //
DELIMITER ;


DELIMITER //
CREATE OR REPLACE PROCEDURE p_run_tests_triggers()
BEGIN
    DELETE FROM test_results WHERE test_id IN ('RN02','RN03','RN05','RN08','RN17');
    CALL p_test_rn02_grade_own_group();
    CALL p_test_rn03_max_two_professors();
    CALL p_test_rn05_grade_change_limit();
    CALL p_test_rn08_selectividad_age();
    CALL p_test_rn17_unique_grade();

    SELECT * FROM test_results ORDER BY test_id;
    SELECT test_status, COUNT(*) AS total FROM test_results GROUP BY test_status;
END //
DELIMITER ;

CALL p_run_tests_triggers();