SELECT DISTINCT
    -- [QBDEPENDENTPLANINITIAL] FIELDS
    NULL AS "PlanName"   -- placeholder – e.g. "CIGNA BASIC MEDICAL PLAN WITH HRA"

FROM "WorkAssignment_COBRA_V2" AS wa
JOIN "Employee_COBRA_V2" AS e
    ON wa."Employee" = e."Employee"

JOIN "Dependent_COBRA_V2" AS d
    ON d."Employee" = e."Employee"

WHERE
    wa."Active" = 1
    AND wa."Position" <> 3777

    -- Only keep true dependents (no null names)
    AND d."Dependent" IS NOT NULL
    AND NULLIF(TRIM(d."Name.GivenName"), '') IS NOT NULL
    AND NULLIF(TRIM(d."Name.FamilyName"), '') IS NOT NULL;