WITH RankedBenefits AS (
    SELECT 
        b.*,
        ROW_NUMBER() OVER (
            PARTITION BY b."Employee"
            ORDER BY b."DateRange.Begin" DESC
        ) AS rn
    FROM "EmployeeBenefit_COBRA_V2" AS b
)

SELECT DISTINCT
    -- [QBEVENT] FIELDS
    CASE
        WHEN e."RelationshipStatus" = 'DE' THEN 'DEATH'
        WHEN e."RelationshipStatus" IN ('RI', 'RN', 'RE') THEN 'RETIREMENT'
        WHEN e."RelationshipStatus" IN ('SI', 'SP') THEN 'TERMINATION'
        ELSE NULL
    END AS "EventType",

    -- Event Date = LAST DAY OF TERMINATION MONTH
    date_format(
        LAST_DAY(CAST(e."TerminationDate" AS date)),
        'MM/dd/yyyy'
    ) AS "EventDate",

    -- MOST RECENT Enrollment Date (DateRange.Begin)
    date_format(CAST(rb."DateRange.Begin" AS date), 'MM/dd/yyyy') AS "EnrollmentDate",

    -- Clean Employee SSN
    REPLACE(id."IdentificationNumberDisplay", '-', '') AS "EmployeeSSN",

    -- Employee ID
    e."Employee" AS "EmployeeID",

    -- Employee Name
    TRIM(
        CONCAT_WS(
            ' ',
            NULLIF(TRIM(e."Name.GivenName"), ''),
            NULLIF(TRIM(e."Name.MiddleName"), ''),
            NULLIF(TRIM(e."Name.FamilyName"), '')
        )
    ) AS "EmployeeName",

    '' AS "SecondEventOriginalFDOC"

FROM "WorkAssignment_COBRA_V2" AS wa
JOIN "Employee_COBRA_V2" AS e
    ON wa."Employee" = e."Employee"

LEFT JOIN "EmployeeIdentificationNumber_COBRA_V2" AS id
    ON e."Employee" = id."Employee"

LEFT JOIN RankedBenefits AS rb
    ON rb."Employee" = e."Employee"
   AND rb.rn = 1

WHERE
    wa."Active" = 1
    AND wa."Position" <> 3777
    AND e."TerminationDate" >= CAST('2026-01-08' AS date);   -- last 21 days filter