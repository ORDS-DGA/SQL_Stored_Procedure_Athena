/*Find max gpa at grade 12 for gpa at graduation*/

WITH gpatable AS (
    SELECT 
        master_person_index 
        , MAX(cumulative_gpa) AS gpa_grad
    FROM 
        usbe_t1v_student_enrollment_di
    WHERE 
        grade_level = '12'
    GROUP BY 
        master_person_index
    )

/*fix UTech first enroll date to 4 #s 
and remove UTech enrollments prior to USBE h.s. graduation year
and put in ascending order*/

, utechtable AS (
    SELECT 
        a.master_person_index
        , a.cohort_year
        , SUBSTR(u_first_date, 1, 4) AS utech
        , u_first_date
    FROM 
        ustc_student_di h
    LEFT JOIN 
        usbe_t1v_hs_cohort_completion_status_di a
        ON a.master_person_index = h.master_person_index
    WHERE 
        SUBSTR(u_first_date, 1, 4) >= a.cohort_year
    ORDER BY 
        a.master_person_index
        , a.cohort_year, utech ASC
        , u_first_date
    )

/*Remove USHE enrollments prior to USBE h.s. graduation year
and put in ascending order*/

, ushetable AS (
    SELECT 
        a.master_person_index
        , a.cohort_year 
        , s_year as ushe
        , s_year
    FROM 
        ushe_student_recover_updated_di f
    LEFT JOIN 
        usbe_t1v_hs_cohort_completion_status_di a
        ON a.master_person_index = f.master_person_index
    WHERE 
        s_year >= a.cohort_year
    ORDER BY 
        a.master_person_index
        , a.cohort_year
        , ushe ASC
        , s_year
    )

/*Bringing it together */

, basetable AS (
    SELECT DISTINCT 
        a.master_person_index
        , e.rurality_id
        , b.low_income school_lunch
        , b.race_merged race
        , CASE WHEN c.maxcompositescore IS NULL THEN 'N/A' ELSE to_char(c.maxcompositescore) END AS act
        , CASE WHEN d.gender = 'M' THEN 1 ELSE 0 END AS gender
        , g.gpa_grad 
        , a.cohort_year hs_grad_year
        , i.s_year
        , h.utech 
        , i.ushe
/*Categorizing the enrollment types: Make sure the very first enrollment after 
h.s. graduation considers enrollments from USHE and UTech combined. 

Below in the first CASE section, it asks if the student's USHE enrollment is 
at a 4-year school... 
    
AND if their USHE enrollment year is the same year, 1 year, or 2 years beyond 
the h.s. grad year (cohort_year)...

AND to consider if the student also has a UTech enrollment year. If the 
UTech enrollment is before the h.s. year, or occured after the USHE 
enrollment year, or there is no UTech enrollment year for the student (null) 
then all these instances indicate that the USHE enrollment was still the FIRST 
enrollment for the student, and to categorize this record as 1 (4-year 
institution enrollmment outcome). */

    , CASE WHEN 
        s_inst = ANY ('3675', '3677', '3680', '3678', '3671', '3676', '4027', '63') 
        AND ushe = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2) 
        AND (utech < a.cohort_year OR utech > ushe OR utech IS NULL) THEN 1

        WHEN s_inst = ANY ('3679', '5220', '5221')
        AND ushe = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2) 
        AND (utech < a.cohort_year OR utech > ushe OR utech IS NULL) THEN 2
        
        WHEN utech = ANY (a.cohort_year, a.cohort_year + 1,a. cohort_year + 2) 
        AND (ushe < a.cohort_year OR ushe > utech OR ushe IS NULL) THEN 3 

        WHEN s_inst = ANY ('3675', '3677', '3680', '3678', '3671', '3676', '4027', '63') 
        AND ushe = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2) 
        AND ushe = utech THEN 4

        WHEN s_inst = ANY ('3679', '5220', '5221')
        AND ushe = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2)
        AND ushe = utech THEN 5

        ELSE 6 END AS postsecondary
        
/* Add below to remove duplicates and to rank in the right year order */ 
       
    , row_number() OVER(PARTITION BY a.master_person_index ORDER BY utech ASC) as utech_order
    , row_number() OVER(PARTITION BY a.master_person_index ORDER BY ushe ASC) as ushe_order
      
/* These variables were included in SELECT to check my work, 
but not needed for final output. 
        , a.cohort_type (check that they are all federal 4 year)
        , a.hs_completion_status (check they are all 'GR')
        , b.grade_level (check grade level is 12 for cumulative_gpa)
        , d.gender (check recode is correct for gender)
        , u_enroll (UTech enrollment year - check CASE statement logic for postsecondary)
        , f.s_inst (USHE institution number - check CASE statement logic for postsecondary)
        , i.s_year (USHE enrollment year - check CASE statement logic for postsecondary)
        , f.s_reg_status (check USHE first-time status is marked 'FF', 'FH', or null)
        , a.district_id (check this matches e.district_id)
        , e.district_id (check this matches a.district_id)
        , e.county (check this makes sense with district_id and rurality)
        , e.rurality (check this makes sense with other location variables) 
    */

FROM 
    usbe_t1v_hs_cohort_completion_status_di a
/* Join various USBE tables */
LEFT JOIN 
    usbe_t1v_student_enrollment_di b
    ON a.master_person_index = b.master_person_index
LEFT JOIN 
    usbe_t4v_act_studentscores_di c
    ON a.master_person_index = c.master_person_index
LEFT JOIN 
    usbe_t1v_student_master_di d
    ON a.master_person_index = d.master_person_index
LEFT JOIN
    usbe_school_list e
    ON a.district_id = e.district_id   
/* Join USHE tables */    
LEFT JOIN 
    ushe_student_recover_updated_di f
    ON a.master_person_index = f.master_person_index
/* Join updated USBE graduating gpa table from above*/    
LEFT JOIN 
    gpatable g
    ON a.master_person_index = g.master_person_index 
/* Join updated UTech enrollment table from above*/  
LEFT JOIN 
    utechtable h
    ON a.master_person_index = h.master_person_index
LEFT JOIN 
    ushetable i
    ON a.master_person_index = i.master_person_index
    
/* Set foundational conditions of the cohort*/
WHERE 
    a.cohort_type = 'FEDERAL4YR'
    AND a.hs_completion_status = 'GR'
    AND a.cohort_year BETWEEN 2012 AND 2016 
    AND (f.s_reg_status = 'FH' OR f.s_reg_status = 'FF' OR f.s_reg_status IS NULL) 
  /*  AND b.grade_level = '12'*/
ORDER by
    a.master_person_index
    )
    
/*Final select statement to run with all code above and only taking the 1st
earliest applicable enrollment row of record */
SELECT grade_level, rurality_id, school_lunch, race, gender, act, gpa_grad, postsecondary
FROM basetable
WHERE utech_order = 1
AND ushe_order = 1
AND rurality_id IS NOT NULL
;