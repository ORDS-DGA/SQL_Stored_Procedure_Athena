/*Find max gpa at grade 12 for gpa at graduation*/

WITH gpatable AS (
SELECT master_person_index, 
    MAX(cumulative_gpa) AS gpa_grad_1
FROM usbe_t1v_student_enrollment_di
WHERE grade_level = '12'
GROUP BY master_person_index
)

/*fix utech first enroll date to 4 #s to use in the CASE/WHEN function*/
, utechtable AS (
SELECT master_person_index, 
    SUBSTR(u_first_date, 1, 4) AS u_enroll
    , u_first_date
FROM ustc_student_di
)


,

Table_3 AS (
/*Bringing it together */
SELECT DISTINCT 
    a.master_person_index
    , a.cohort_year
    , e.rurality_id
    , CASE WHEN b.low_income = '1' THEN 1 ELSE 2 END as school_lunch
    , b.race_merged race
    , c.maxcompositescore act
    , CASE WHEN d.gender = 'M' THEN 1 ELSE 2 END AS gender
    , gpatable.gpa_grad
    , CASE WHEN 
        s_inst = ANY ('3675', '3677', '3680', '3678', '3671', '3676', '4027', '63') 
        AND s_year = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2) 
        AND (u_enroll < a.cohort_year OR u_enroll > s_year OR u_enroll IS NULL) THEN 1

        WHEN s_inst = ANY ('3679', '5220', '5221')
        AND s_year = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2) 
        AND (u_enroll < a.cohort_year OR u_enroll > s_year OR u_enroll IS NULL) THEN 2
        
        WHEN u_enroll = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2) 
        AND (s_year < a.cohort_year OR s_year > u_enroll OR s_year IS NULL) THEN 3 

        WHEN s_inst = ANY ('3675', '3677', '3680', '3678', '3671', '3676', '4027', '63') 
        AND s_year = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2) 
        AND s_year = u_enroll THEN 4

        WHEN s_inst = ANY ('3679', '5220', '5221')
        AND s_year = ANY (a.cohort_year, a.cohort_year + 1, a.cohort_year + 2)
        AND s_year = u_enroll THEN 5

        ELSE 6 END AS postsecondary
         
    , row_number() OVER(partition by a.MASTER_PERSON_INDEX ORDER BY a.cohort_year)  as ustc_rn
        
/* These variables were included in SELECT to check my work, 
but not needed for final output. 
        , a.cohort_type (check that they are all federal 4 year)
        , a.hs_completion_status (check they are all 'GR')
        , b.grade_level (check grade level is 12 for cumulative_gpa)
        , b.low_income (check recode is correct for school_lunch)
        , d.gender (check recode is correct for gender)
        , u_enroll (UTech enrollment year - check CASE statement logic for postsecondary)
        , f.s_inst (USHE institution number - check CASE statement logic for postsecondary)
        , f.s_year (USHE enrollment year - check CASE statement logic for postsecondary)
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
ON 
    a.master_person_index = b.master_person_index
    
LEFT JOIN 
    usbe_t4v_act_studentscores_di c
ON 
    a.master_person_index = c.master_person_index

LEFT JOIN 
    usbe_t1v_student_master_di d
ON 
    a.master_person_index = d.master_person_index

LEFT JOIN
    usbe_school_list e
ON
    a.district_id = e.district_id   

/* Join USHE tables */    
LEFT JOIN 
    ushe_student_recover_updated_di f
ON 
    a.master_person_index = f.master_person_index

/* Join updated USBE graduating gpa table from above*/    
LEFT JOIN 
    gpatable
ON 
    a.master_person_index = gpatable.master_person_index 

/* Join updated UTech enrollment table from above*/  
LEFT JOIN 
    utechtable h
ON 
    a.master_person_index = h.master_person_index

 
/* Set foundational conditions of the cohort*/

WHERE 
    a.cohort_type = 'FEDERAL4YR'
    
    AND a.hs_completion_status = 'GR'
    
    AND a.cohort_year BETWEEN 2012 AND 2016 
    
    AND (f.s_reg_status = 'FH' OR f.s_reg_status = 'FF' OR f.s_reg_status IS NULL) 
    
    AND b.grade_level = '12'
    

ORDER by
    a.master_person_index
    )


SELECT * 
FROM Table_3
WHERE USTC_RN = 1
;