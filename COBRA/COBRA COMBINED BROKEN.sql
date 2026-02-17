
WITH RankedContacts AS (
    SELECT
        c.*,
        ROW_NUMBER() OVER (
            PARTITION BY c."Employee"
            ORDER BY c."EffectiveDate" DESC
        ) AS rn
    FROM "EmployeeContactExport_COBRA_V2" AS c
),

-- Medical-only EnrollmentDate source (Status=6 + medical plans)
RankedMedicalBenefits AS (
    SELECT 
        b.*,
        ROW_NUMBER() OVER (
            PARTITION BY b."Employee"
            ORDER BY b."DateRange.Begin" DESC
        ) AS rn
    FROM "EmployeeBenefit_COBRA_V2" AS b
    WHERE b."Status" = 6
      AND b."BenefitPlan" IN ('BAS','BASN','CLA','CLAN','SAV','SAVN','SVN2','SAV2')
),

/* Most-recent MEDICAL end date per employee (for EAP/SMKR PlanEndDate) */
LatestMedicalEnd AS (
    SELECT
        b."Employee",
        b."DateRange.End" AS "MedicalEndDate",
        ROW_NUMBER() OVER (
            PARTITION BY b."Employee"
            ORDER BY
                COALESCE(CAST(b."DateRange.End" AS date), DATE '9999-12-31') DESC,
                CAST(b."DateRange.Begin" AS date) DESC
        ) AS rn
    FROM "EmployeeBenefit_COBRA_V2" b
    WHERE b."Status" = 6
      AND b."BenefitPlan" IN ('BAS','BASN','CLA','CLAN','SAV','SAVN','SVN2','SAV2')
),

/* Most-recent WAIVE MEDICAL end date per employee (fallback for EAP/SMKR PlanEndDate) */
LatestWaiveMedicalEnd AS (
    SELECT
        b."Employee",
        b."DateRange.End" AS "WaiveMedicalEndDate",
        ROW_NUMBER() OVER (
            PARTITION BY b."Employee"
            ORDER BY
                COALESCE(CAST(b."DateRange.End" AS date), DATE '9999-12-31') DESC,
                CAST(b."DateRange.Begin" AS date) DESC
        ) AS rn
    FROM "EmployeeBenefit_COBRA_V2" b
    WHERE b."Status" = 6
      AND UPPER(TRIM(b."BenefitPlan")) IN ('WMD', 'WAIVE MEDICAL')
),

/* Final per-employee end date used by synthetic plans (EAP + SMKR) */
SynthPlanEndDate AS (
    SELECT
        wa."Employee",
        COALESCE(m."MedicalEndDate", w."WaiveMedicalEndDate") AS "EndDate"
    FROM "WorkAssignment_COBRA_V2" wa
    LEFT JOIN (SELECT "Employee","MedicalEndDate" FROM LatestMedicalEnd WHERE rn = 1) m
        ON m."Employee" = wa."Employee"
    LEFT JOIN (SELECT "Employee","WaiveMedicalEndDate" FROM LatestWaiveMedicalEnd WHERE rn = 1) w
        ON w."Employee" = wa."Employee"
    WHERE wa."Active" = 1
      AND wa."Position" <> 3777
),

/* SMKR trigger: any Status=6 benefit row where Eligibility = 2 */
SmkrEligible AS (
    SELECT DISTINCT
        b."Employee"
    FROM "EmployeeBenefit_COBRA_V2" b
    WHERE b."Status" = 6
      AND b."Eligibility" = 2
),

/* Derive coverage level for SMKR from the employee’s most recent medical coverage */
SmkrCoverage AS (
    SELECT
        rm."Employee",
        CASE
            WHEN rm."CoverageOption" IN (3, 4) THEN 'EE+SPOUSE'
            WHEN rm."CoverageOption" IN (1, 2) THEN 'EE'
            ELSE 'EE'
        END AS "SmkrCoverageLevel"
    FROM RankedMedicalBenefits rm
    WHERE rm.rn = 1
),

/* One row per Employee + Carrier group (ANTHEM/CIGNA/DELTA + EAP + SMKR) */
RankedPlanByName AS (
    SELECT
        x."Employee",
        x."BenefitPlan",
        x."CoverageOption",
        x."DateRange.Begin",
        x."DateRange.End",
        x."PlanName",
        x."CoverageLevel",
        x."PlanCarrier",
        ROW_NUMBER() OVER (
            PARTITION BY x."Employee", x."PlanCarrier"
            ORDER BY
                x."SourceRank" ASC,
                COALESCE(CAST(x."DateRange.End" AS date), DATE '9999-12-31') DESC,
                CAST(x."DateRange.Begin" AS date) DESC
        ) AS rn
    FROM (
        --------------------------------------------------------------------
        -- REAL benefit rows (Status=6)
        --------------------------------------------------------------------
        SELECT
            b."Employee",
            b."BenefitPlan",
            b."CoverageOption",
            b."DateRange.Begin",
            b."DateRange.End",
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
            END AS "CoverageLevel",
            CASE
                WHEN b."BenefitPlan" IN ('VIS1', 'VIS2') THEN 'ANTHEM'
                WHEN b."BenefitPlan" IN ('BAS','BASN','CLA','CLAN','SAV','SAVN','SVN2','SAV2') THEN 'CIGNA'
                WHEN b."BenefitPlan" IN ('DEN5','DEN7','DEN6','DEN8') THEN 'DELTA'
                ELSE NULL
            END AS "PlanCarrier",
            1 AS "SourceRank"
        FROM "EmployeeBenefit_COBRA_V2" AS b
        WHERE b."Status" = 6

        UNION ALL

        --------------------------------------------------------------------
        -- FORCED EAP for EVERY employee (synthetic)
        --------------------------------------------------------------------
        SELECT
            sp."Employee",
            CAST(NULL AS VARCHAR)  AS "BenefitPlan",
            CAST(NULL AS INTEGER)  AS "CoverageOption",
            CAST(NULL AS date)     AS "DateRange.Begin",
            CAST(sp."EndDate" AS date) AS "DateRange.End",
            'EMPLOYEE ASSISTANCE PROGRAM (EAP)' AS "PlanName",
            'EE+ALL' AS "CoverageLevel",
            'EAP' AS "PlanCarrier",
            2 AS "SourceRank"
        FROM SynthPlanEndDate sp

        UNION ALL

        --------------------------------------------------------------------
        -- CONDITIONAL SMKR (synthetic): only when Eligibility = 2
        --------------------------------------------------------------------
        SELECT
            sp."Employee",
            CAST(NULL AS VARCHAR)  AS "BenefitPlan",
            CAST(NULL AS INTEGER)  AS "CoverageOption",
            CAST(NULL AS date)     AS "DateRange.Begin",
            CAST(sp."EndDate" AS date) AS "DateRange.End",
            'Tobacco Surcharge' AS "PlanName",
            COALESCE(sc."SmkrCoverageLevel", 'EE') AS "CoverageLevel",
            'SMKR' AS "PlanCarrier",
            3 AS "SourceRank"
        FROM SynthPlanEndDate sp
        INNER JOIN SmkrEligible se
            ON se."Employee" = sp."Employee"
        LEFT JOIN SmkrCoverage sc
            ON sc."Employee" = sp."Employee"
    ) x
    WHERE x."PlanCarrier" IS NOT NULL
),

/* Ineligible dependents: turned 26 in the last 21 days AND NOT disabled
   AND employee RelationshipStatus in (AR, AO, AS, LB) */
IneligibleDependents AS (
    SELECT DISTINCT
        d."Employee",
        d."Dependent"
    FROM "Dependent_COBRA_V2" d
    JOIN "Employee_COBRA_V2" e
        ON e."Employee" = d."Employee"
    WHERE d."Dependent" IS NOT NULL
      AND d."Birthdate" IS NOT NULL
      AND (d."Disabled" IS NULL OR d."Disabled" IN (0, 1))
      AND e."RelationshipStatus" IN ('AR','AO','AS','LB')
      AND (
            -- Case A: window does NOT cross year boundary (startMM <= endMM)
            (
                CAST(date_format(date_sub(CURRENT_DATE, 21), 'MMdd') AS int)
                    <= CAST(date_format(CURRENT_DATE, 'MMdd') AS int)
                AND CAST(date_format(CAST(d."Birthdate" AS date), 'MMdd') AS int)
                    BETWEEN CAST(date_format(date_sub(CURRENT_DATE, 21), 'MMdd') AS int)
                        AND CAST(date_format(CURRENT_DATE, 'MMdd') AS int)
                AND (CAST(date_format(CAST(d."Birthdate" AS date), 'yyyy') AS int) + 26)
                    = CAST(date_format(CURRENT_DATE, 'yyyy') AS int)
            )
            OR
            -- Case B: window DOES cross year boundary (startMM > endMM)
            (
                CAST(date_format(date_sub(CURRENT_DATE, 21), 'MMdd') AS int)
                    > CAST(date_format(CURRENT_DATE, 'MMdd') AS int)
                AND (
                    -- B1: Birthday in the "end of prior year" part (>= startMM)
                    (
                        CAST(date_format(CAST(d."Birthdate" AS date), 'MMdd') AS int)
                            >= CAST(date_format(date_sub(CURRENT_DATE, 21), 'MMdd') AS int)
                        AND (CAST(date_format(CAST(d."Birthdate" AS date), 'yyyy') AS int) + 26)
                            = CAST(date_format(date_sub(CURRENT_DATE, 21), 'yyyy') AS int)
                    )
                    OR
                    -- B2: Birthday in the "current year" part (<= endMM)
                    (
                        CAST(date_format(CAST(d."Birthdate" AS date), 'MMdd') AS int)
                            <= CAST(date_format(CURRENT_DATE, 'MMdd') AS int)
                        AND (CAST(date_format(CAST(d."Birthdate" AS date), 'yyyy') AS int) + 26)
                            = CAST(date_format(CURRENT_DATE, 'yyyy') AS int)
                    )
                )
            )
      )
),

/* Your original export as a CTE */
BaseExport AS (
    SELECT DISTINCT
        'COLORADO SPRINGS UTILITIES' AS "ClientName",
        'COLORADO SPRINGS UTILITIES' AS "ClientDivisionName",

        NULLIF(TRIM(e."Name.GivenName"), '') AS "FirstName",
        NULLIF(TRIM(e."Name.FamilyName"), '') AS "LastName",
        REPLACE(id."IdentificationNumberDisplay", '-', '') AS "SSN",

        NULLIF(TRIM(e."Employee.CSUAddress1"), '') AS "Address1",
        NULLIF(TRIM(e."Employee.CSUAddress2"), '') AS "Address2",
        NULLIF(TRIM(e."Employee.CSUCity"), '') AS "City",
        NULLIF(TRIM(e."Employee.CSUState"), '') AS "StateOrProvince",
        NULLIF(TRIM(e."Employee.CSUZip"), '') AS "PostalCode",
        NULLIF(TRIM(e."HomeCountry"), '') AS "Country",

        'TRUE' AS "PremiumAddressSameAsPrimary",

        CASE 
            WHEN e."Gender" = 3 THEN 'M'
            WHEN e."Gender" = 2 THEN 'F'
            ELSE 'U'
        END AS "Sex",

        date_format(CAST(e."Birthdate" AS date), 'MM/dd/yyyy') AS "DOB",

        CASE 
            WHEN e."Smoker" = 1 THEN 'YES'
            WHEN e."Smoker" = 0 THEN 'NO'
            ELSE 'UNKNOWN'
        END AS "TobaccoUse",

        'UNKNOWN' AS "EmployeeType",

        CASE 
            WHEN wa."ExemptFromOvertime" = 2 THEN 'EXEMPT'
            WHEN wa."ExemptFromOvertime" = 1 THEN 'NONEXEMPT'
            ELSE 'UNKNOWN'
        END AS "EmployeePayrollType",

        'COUPONBOOK' AS "PremiumCouponType",
        'FALSE' AS "UsesHCTC",
        'TRUE' AS "Active",
        'TRUE' AS "AllowMemberSSO",

        CASE
            WHEN ao."Employee" IS NOT NULL
                THEN 'INELIGIBLEDEPENDENT'
            WHEN e."RelationshipStatus" = 'DE' THEN 'DEATH'
            WHEN e."RelationshipStatus" IN ('RI', 'RN', 'RE') THEN 'RETIREMENT'
            WHEN e."RelationshipStatus" IN ('SI', 'SP') THEN 'TERMINATION'
            ELSE NULL
        END AS "EventType",

        CASE
            WHEN ao."Employee" IS NOT NULL
            THEN date_format(
                     LAST_DAY(
                         date_add('year', 26, CAST(d."Birthdate" AS date))
                     ),
                     'MM/dd/yyyy'
                 )
            ELSE date_format(
                     LAST_DAY(CAST(e."TerminationDate" AS date)),
                     'MM/dd/yyyy'
                 )
        END AS "EventDate",

        date_format(CAST(rm."DateRange.Begin" AS date), 'MM/dd/yyyy') AS "DependentEnrollmentDate",

        REPLACE(id."IdentificationNumberDisplay", '-', '') AS "EmployeeSSN",
        e."Employee" AS "EmployeeID",

        TRIM(
            CONCAT_WS(
                ' ',
                NULLIF(TRIM(e."Name.GivenName"), ''),
                NULLIF(TRIM(e."Name.MiddleName"), ''),
                NULLIF(TRIM(e."Name.FamilyName"), '')
            )
        ) AS "EmployeeName",

        '' AS "SecondEventOriginalFDOC",

        CASE
            WHEN bp."PlanName" = 'Tobacco Surcharge'
                 AND ao."Employee" IS NOT NULL
            THEN NULL

            WHEN bp."PlanName" = 'Tobacco Surcharge'
                 AND e."RelationshipStatus" IN ('SI','SP')
                 AND e."TerminationDate" IS NOT NULL
                 AND CAST(e."TerminationDate" AS date) >= date_sub(CURRENT_DATE, 21)
                 AND CAST(e."TerminationDate" AS date) <= CURRENT_DATE
                 AND bp."CoverageLevel" IN ('EE','EE+SPOUSE')
                 AND (
                     d."Dependent" IS NULL
                     OR d."Relationship" IN (
                         'SPOUSE',
                         'SPOUSE-EE',
                         'CU PRTNR',
                         'EX-SPOUSE'
                     )
                 )
            THEN bp."PlanName"

            WHEN bp."PlanName" = 'Tobacco Surcharge'
            THEN NULL

            ELSE bp."PlanName"
        END AS "PlanName",

        CASE
            WHEN bp."PlanName" = 'Tobacco Surcharge'
                 AND ao."Employee" IS NOT NULL
            THEN NULL

            WHEN bp."PlanName" = 'Tobacco Surcharge'
                 AND e."RelationshipStatus" IN ('SI','SP')
                 AND e."TerminationDate" IS NOT NULL
                 AND CAST(e."TerminationDate" AS date) >= date_sub(CURRENT_DATE, 21)
                 AND CAST(e."TerminationDate" AS date) <= CURRENT_DATE
                 AND bp."CoverageLevel" IN ('EE','EE+SPOUSE')
                 AND (
                     d."Dependent" IS NULL
                     OR d."Relationship" IN (
                         'SPOUSE',
                         'SPOUSE-EE',
                         'CU PRTNR',
                         'EX-SPOUSE'
                     )
                 )
            THEN bp."CoverageLevel"

            WHEN bp."PlanName" = 'Tobacco Surcharge'
            THEN NULL

            ELSE bp."CoverageLevel"
        END AS "CoverageLevel",

        CASE
            WHEN bp."PlanName" = 'Tobacco Surcharge'
                 AND ao."Employee" IS NOT NULL
            THEN NULL

            WHEN bp."PlanName" = 'Tobacco Surcharge'
                 AND e."RelationshipStatus" IN ('SI','SP')
                 AND e."TerminationDate" IS NOT NULL
                 AND CAST(e."TerminationDate" AS date) >= date_sub(CURRENT_DATE, 21)
                 AND CAST(e."TerminationDate" AS date) <= CURRENT_DATE
                 AND bp."CoverageLevel" IN ('EE','EE+SPOUSE')
                 AND (
                     d."Dependent" IS NULL
                     OR d."Relationship" IN (
                         'SPOUSE',
                         'SPOUSE-EE',
                         'CU PRTNR',
                         'EX-SPOUSE'
                     )
                 )
            THEN date_format(CAST(bp."DateRange.End" AS date), 'MM/dd/yyyy')

            WHEN bp."PlanName" = 'Tobacco Surcharge'
            THEN NULL

            ELSE date_format(CAST(bp."DateRange.End" AS date), 'MM/dd/yyyy')
        END AS "PlanEndDate",

        REPLACE(din."IdentificationNumberDisplay", '-', '') AS "DependentSSN",
        d."Relationship" AS "DependentRelationship",
        NULLIF(TRIM(d."Name.GivenName"), '') AS "DependentFirstName",
        NULLIF(TRIM(d."Name.FamilyName"), '') AS "DependentLastName",

        'TRUE' AS "DependentAddressSameAsQB",
        '' AS "DependentAddress1",
        '' AS "DependentAddress2",
        '' AS "DependentCity",
        '' AS "DependentStateOrProvince",
        '' AS "DependentPostalCode",
        '' AS "DependentCountry",

        CASE 
            WHEN d."DependentGender" = 3 THEN 'M'
            WHEN d."DependentGender" = 2 THEN 'F'
            ELSE 'U'
        END AS "DependentSex",

        date_format(CAST(d."Birthdate" AS date), 'MM/dd/yyyy') AS "DependentDOB",

        CAST(date_format(CURRENT_DATE, 'yyyy') AS int)
        - CAST(date_format(CAST(d."Birthdate" AS date), 'yyyy') AS int)
        - CASE
            WHEN date_format(CURRENT_DATE, 'MMdd') < date_format(CAST(d."Birthdate" AS date), 'MMdd')
              THEN 1
            ELSE 0
          END AS "DependentAge",

        NULL AS "IsDependentQMCSO",

        CASE
            WHEN d."Disabled" = 0 THEN 'FALSE'
            WHEN d."Disabled" = 1 THEN 'FALSE'
            WHEN d."Disabled" = 2 THEN 'TRUE'
            ELSE 'FALSE'
        END AS "IsDisabledDependent"

    FROM "WorkAssignment_COBRA_V2" AS wa
    JOIN "Employee_COBRA_V2" AS e
        ON wa."Employee" = e."Employee"

    LEFT JOIN "EmployeeIdentificationNumber_COBRA_V2" AS id
        ON e."Employee" = id."Employee"

    LEFT JOIN RankedContacts AS rc
        ON e."Employee" = rc."Employee"
       AND rc.rn = 1

    LEFT JOIN RankedMedicalBenefits AS rm
        ON rm."Employee" = e."Employee"
       AND rm.rn = 1

    LEFT JOIN RankedPlanByName AS bp
        ON bp."Employee" = e."Employee"
       AND bp.rn = 1

    LEFT JOIN "Dependent_COBRA_V2" AS d
        ON d."Employee" = e."Employee"

    LEFT JOIN "DependentIdentificationNumber_COBRA_V2" AS din
        ON din."Dependent" = d."Dependent"
       AND din."Employee"  = d."Employee"

    LEFT JOIN IneligibleDependents ao
        ON ao."Employee" = d."Employee"
       AND ao."Dependent" = d."Dependent"

    WHERE
        wa."Active" = 1
        AND wa."Position" <> 3777
        AND (
            (
                e."RelationshipStatus" IN ('SI', 'SP')
                AND e."TerminationDate" IS NOT NULL
                AND CAST(e."TerminationDate" AS date) >= date_sub(CURRENT_DATE, 21)
                AND CAST(e."TerminationDate" AS date) <= CURRENT_DATE
            )
            OR (
                e."RelationshipStatus" = 'DE'
                AND e."TerminationDate" IS NOT NULL
                AND CAST(e."TerminationDate" AS date) >= date_sub(CURRENT_DATE, 21)
                AND CAST(e."TerminationDate" AS date) <= CURRENT_DATE
            )
            OR (
                e."RelationshipStatus" IN ('RI','RN','RE')
                AND e."TerminationDate" IS NOT NULL
                AND CAST(e."TerminationDate" AS date) >= date_sub(CURRENT_DATE, 21)
                AND CAST(e."TerminationDate" AS date) <= CURRENT_DATE
            )
            OR ao."Employee" IS NOT NULL
        )
),

/* Rank rows per employee so we can blank header after the first */
Ranked AS (
    SELECT
        b.*,
        ROW_NUMBER() OVER (
            PARTITION BY b."EmployeeID"
            ORDER BY
                b."EmployeeID",
                b."PlanName",
                b."DependentLastName",
                b."DependentFirstName",
                b."DependentSSN"
        ) AS emp_rn
    FROM BaseExport b
)


/* Final output: blank ClientName..AllowMemberSSO for emp_rn > 1 */
SELECT
    CASE WHEN emp_rn = 1 THEN "ClientName"                 ELSE '' END AS "ClientName",
    CASE WHEN emp_rn = 1 THEN "ClientDivisionName"         ELSE '' END AS "ClientDivisionName",
    CASE WHEN emp_rn = 1 THEN "FirstName"                  ELSE '' END AS "FirstName",
    CASE WHEN emp_rn = 1 THEN "LastName"                   ELSE '' END AS "LastName",
    CASE WHEN emp_rn = 1 THEN "SSN"                        ELSE '' END AS "SSN",
    CASE WHEN emp_rn = 1 THEN "Address1"                   ELSE '' END AS "Address1",
    CASE WHEN emp_rn = 1 THEN "Address2"                   ELSE '' END AS "Address2",
    CASE WHEN emp_rn = 1 THEN "City"                       ELSE '' END AS "City",
    CASE WHEN emp_rn = 1 THEN "StateOrProvince"            ELSE '' END AS "StateOrProvince",
    CASE WHEN emp_rn = 1 THEN "PostalCode"                 ELSE '' END AS "PostalCode",
    CASE WHEN emp_rn = 1 THEN "Country"                    ELSE '' END AS "Country",
    CASE WHEN emp_rn = 1 THEN "PremiumAddressSameAsPrimary" ELSE '' END AS "PremiumAddressSameAsPrimary",
    CASE WHEN emp_rn = 1 THEN "Sex"                        ELSE '' END AS "Sex",
    CASE WHEN emp_rn = 1 THEN "DOB"                        ELSE '' END AS "DOB",
    CASE WHEN emp_rn = 1 THEN "TobaccoUse"                 ELSE '' END AS "TobaccoUse",
    CASE WHEN emp_rn = 1 THEN "EmployeeType"               ELSE '' END AS "EmployeeType",
    CASE WHEN emp_rn = 1 THEN "EmployeePayrollType"        ELSE '' END AS "EmployeePayrollType",
    CASE WHEN emp_rn = 1 THEN "PremiumCouponType"          ELSE '' END AS "PremiumCouponType",
    CASE WHEN emp_rn = 1 THEN "UsesHCTC"                   ELSE '' END AS "UsesHCTC",
    CASE WHEN emp_rn = 1 THEN "Active"                     ELSE '' END AS "Active",
    CASE WHEN emp_rn = 1 THEN "AllowMemberSSO"             ELSE '' END AS "AllowMemberSSO",

    -- Keep everything after AllowMemberSSO as-is
    "EventType",
    "EventDate",
    "DependentEnrollmentDate",
    "EmployeeSSN",
    "EmployeeID",
    "EmployeeName",
    "SecondEventOriginalFDOC",
    "PlanName",
    "CoverageLevel",
    "PlanEndDate",
    "DependentSSN",
    "DependentRelationship",
    "DependentFirstName",
    "DependentLastName",
    "DependentAddressSameAsQB",
    "DependentAddress1",
    "DependentAddress2",
    "DependentCity",
    "DependentStateOrProvince",
    "DependentPostalCode",
    "DependentCountry",
    "DependentSex",
    "DependentDOB",
    "DependentAge",
    "IsDependentQMCSO",
    "IsDisabledDependent"
FROM Ranked
ORDER BY "EmployeeID", emp_rn;
