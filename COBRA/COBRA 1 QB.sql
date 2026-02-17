
WITH RankedContacts AS (
    SELECT
        c.*,
        ROW_NUMBER() OVER (
            PARTITION BY c."Employee"
            ORDER BY c."EffectiveDate" DESC
        ) AS rn
    FROM "EmployeeContactExport_COBRA_V2" AS c
)

SELECT DISTINCT
    -- [QB] FIELDS
    'COLORADO SPRINGS UTILITIES' AS "ClientName",
    'COLORADO SPRINGS UTILITIES' AS "ClientDivisionName",

    -- EMPLOYEE NAME
    NULLIF(TRIM(e."Name.GivenName"), '') AS "FirstName",
  
    NULLIF(TRIM(e."Name.FamilyName"), '') AS "LastName",

    -- EMPLOYEE IDENTIFIERS
    REPLACE(id."IdentificationNumberDisplay", '-', '') AS "SSN",

    -- EMPLOYEE ADDRESS
    NULLIF(TRIM(b."Employee.CSUAddress1"), '') AS "Address1",
    NULLIF(TRIM(b."Employee.CSUAddress2"), '') AS "Address2",
    NULLIF(TRIM(b."Employee.CSUCity"), '') AS "City",
    NULLIF(TRIM(b."Employee.CSUState"), '') AS "StateOrProvince",
    NULLIF(TRIM(b."Employee.CSUZip"), '') AS "PostalCode",
    NULLIF(TRIM(e."HomeCountry"), '') AS "Country",

    -- PREMIUM ADDRESS (deprecated – placeholders)
    'TRUE' AS "PremiumAddressSameAsPrimary",

    -- SEX
    CASE 
        WHEN e."Gender" = 3 THEN 'M'
        WHEN e."Gender" = 2 THEN 'F'
        ELSE 'U' 
    END AS "Sex",

    -- DOB
    date_format(CAST(e."Birthdate" AS date), 'MM/dd/yyyy') AS "DOB",

    -- TOBACCO USE (YES / NO / UNKNOWN)
    CASE 
        WHEN e."Smoker" = 1 THEN 'YES'
        WHEN e."Smoker" = 0 THEN 'NO'
        ELSE 'UNKNOWN' 
    END AS "TobaccoUse",

    -- EMPLOYEE TYPE (keep your FTE / PTE mapping)
    'UNKNOWN' AS "EmployeeType",

    -- PAYROLL TYPE (EXEMPT / NONEXEMPT / UNKNOWN)
    CASE 
        WHEN wa."ExemptFromOvertime" = 2 THEN 'EXEMPT'
        WHEN wa."ExemptFromOvertime" = 1 THEN 'NONEXEMPT'
        ELSE 'UNKNOWN'
    END AS "EmployeePayrollType",

    'COUPONBOOK' AS "PremiumCouponType",

    -- UsesHCTC – spec: hard-code FALSE
    'FALSE' AS "UsesHCTC",

    -- Active – spec says always TRUE for records sent
    'TRUE' AS "Active",

    'TRUE' AS "AllowMemberSSO"

FROM "WorkAssignment_COBRA_V2" AS wa
JOIN "Employee_COBRA_V2" AS e
    ON wa."Employee" = e."Employee"

LEFT JOIN "EmployeeIdentificationNumber_COBRA_V2" AS id
    ON e."Employee" = id."Employee"

LEFT JOIN RankedContacts AS rc
    ON e."Employee" = rc."Employee"
   AND rc.rn = 1

LEFT JOIN "EmployeeBenefit_COBRA_V2" AS b
    ON e."Employee" = b."Employee"

WHERE
    wa."Active" = 1
    AND wa."Position" <> 3777;
