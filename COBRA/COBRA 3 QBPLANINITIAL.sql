SELECT DISTINCT
    -- [QBPLANINITIAL] FIELDS
    CASE
        WHEN b."BenefitPlan" IN ('VIS1', 'VIS2') THEN 'ANTHEM BLUE VIEW VISION PLAN'
        WHEN b."BenefitPlan" IN ('BAS', 'BASN') THEN 'CIGNA BASIC MEDICAL PLAN WITH HRA'
        WHEN b."BenefitPlan" IN ('CLA', 'CLAN') THEN 'CIGNA CLASSIC MEDICAL PLAN WITH HRA'
        WHEN b."BenefitPlan" IN ('SAV', 'SAVN', 'SVN2', 'SAV2') THEN 'CIGNA SAVER MEDICAL PLAN'
        WHEN b."BenefitPlan" IN ('DEN5', 'DEN7') THEN 'DELTA DENTAL BUY-UP PLAN #7714'
        WHEN b."BenefitPlan" IN ('DEN6', 'DEN8') THEN 'DELTA STANDARD DENTAL PLAN #7716'
        ELSE NULL
    END AS "PlanName",

    CASE
        WHEN b."CoverageOption" = 1 THEN 'EE'
        WHEN b."CoverageOption" = 2 THEN 'EE+CHILDREN'
        WHEN b."CoverageOption" = 3 THEN 'EE+SPOUSE'
        WHEN b."CoverageOption" = 4 THEN 'EE+FAMILY'
        ELSE NULL
    END AS "CoverageLevel"

FROM "WorkAssignment_COBRA_V2" AS wa
JOIN "Employee_COBRA_V2" AS e
    ON wa."Employee" = e."Employee"

LEFT JOIN "EmployeeBenefit_COBRA_V2" AS b
    ON b."Employee" = e."Employee"

WHERE
    wa."Active" = 1
    AND wa."Position" <> 3777;