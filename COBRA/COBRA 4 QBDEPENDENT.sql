SELECT DISTINCT
    -- [QBDEPENDENT] FIELDS

    -- Clean dependent SSN
    REPLACE(din."IdentificationNumberDisplay", '-', '') AS "SSN",

    d."Relationship" AS "Relationship",

    NULL AS "Salutation",

    -- DEPENDENT NAME
    NULLIF(TRIM(d."Name.GivenName"), '') AS "FirstName",
    CASE 
        WHEN d."Name.MiddleName" IS NULL 
             OR TRIM(d."Name.MiddleName") = '' 
            THEN NULL 
        ELSE UPPER(SUBSTRING(TRIM(d."Name.MiddleName"), 1, 1)) 
    END AS "MiddleInitial",
    NULLIF(TRIM(d."Name.FamilyName"), '') AS "LastName",

    -- DEPENDENT CONTACT
    NULLIF(TRIM(d."EmailAddress"), '') AS "Email",
    NULLIF(TRIM(d."HomePhone.SubscriberNumber"), '') AS "Phone",
    NULL AS "Phone2",

    -- ADDRESS FLAGS / FIELDS
    NULL AS "AddressSameAsQB",
    d."Address.DeliveryAddress.AddressLine1" AS "Address1",
    d."Address.DeliveryAddress.AddressLine2" AS "Address2",
    d."Address.Municipality"                 AS "City",
    d."Address.StateProvince"                AS "StateOrProvince",
    d."Address.PostalCode"                   AS "PostalCode",
    d."Address.Country"                      AS "Country",

    -- ENROLLMENT DATE – still unknown
    NULL AS "EnrollmentDate",

    -- SEX
    CASE 
        WHEN d."DependentGender" = 3 THEN 'M'
        WHEN d."DependentGender" = 2 THEN 'F'
        ELSE 'U' 
    END AS "Sex",

    -- DOB
    date_format(CAST(d."Birthdate" AS date), 'MM/dd/yyyy') AS "DOB",

    -- DEPENDENT AGE (based on Birthdate)
    CAST(date_format(CURRENT_DATE, 'yyyy') AS int)
    - CAST(date_format(CAST(d."Birthdate" AS date), 'yyyy') AS int)
    - CASE
        WHEN date_format(CURRENT_DATE, 'MMdd') 
             < date_format(CAST(d."Birthdate" AS date), 'MMdd')
          THEN 1
        ELSE 0
      END AS "DependentAge",

    -- QMCSO – placeholder
    NULL AS "IsQMCSO",

    -- DISABLED FLAG
    CASE 
        WHEN d."Disabled" = 1 THEN 'TRUE'
        WHEN d."Disabled" = 0 THEN 'FALSE'
        ELSE NULL 
    END AS "IsDisabledDependent"

FROM "WorkAssignment_COBRA_V2" AS wa
JOIN "Employee_COBRA_V2" AS e
    ON wa."Employee" = e."Employee"

LEFT JOIN "Dependent_COBRA_V2" AS d
    ON d."Employee" = e."Employee"

LEFT JOIN "DependentIdentificationNumber_COBRA_V2" AS din
    ON din."Dependent" = d."Dependent"
   AND din."Employee"  = d."Employee"

WHERE
    wa."Active" = 1
    AND wa."Position" <> 3777

    -- Only keep true dependents (no null names)
    AND d."Dependent" IS NOT NULL
    AND NULLIF(TRIM(d."Name.GivenName"), '') IS NOT NULL
    AND NULLIF(TRIM(d."Name.FamilyName"), '') IS NOT NULL

    -- Only dependents with age = 26
    AND (
        CAST(date_format(CURRENT_DATE, 'yyyy') AS int)
        - CAST(date_format(CAST(d."Birthdate" AS date), 'yyyy') AS int)
        - CASE
            WHEN date_format(CURRENT_DATE, 'MMdd') 
                 < date_format(CAST(d."Birthdate" AS date), 'MMdd')
              THEN 1
            ELSE 0
          END
    ) = 26

    -- Exclude disabled dependents
    AND (d."Disabled" IS NULL OR d."Disabled" <> 1)

    -- Exclude spouse / partner type relationships
    AND d."Relationship" NOT IN (
        'SPOUSE',
        'SPOUSE-EE',
        'CU PRTNR',
        'DEC SPOUSE',
        'EX-SPOUSE'
    );