
import pandas as pd
import csv

INPUT_CSV = "cobra_raw.csv"     # your input from Compass
OUTPUT_CSV = "cobra_out.csv"    # desired COBRA CSV


def fmt_ssn(ssn: str) -> str:
    """Return SSN as 9 digits (no dashes) when possible."""
    if not isinstance(ssn, str):
        ssn = "" if pd.isna(ssn) else str(ssn)
    s = ssn.replace("-", "").strip()
    if len(s) == 9 and s.isdigit():
        return s
    return ssn.strip()


def main():
    # 1) Read CSV, skipping 'sep=,' line
    df = pd.read_csv(INPUT_CSV, skiprows=1, dtype=str)
    df = df.fillna("")

    # Stable sort to keep deterministic ordering
    df = df.sort_values(
        by=["EmployeeID", "DependentSSN", "PlanName", "CoverageLevel"],
        kind="mergesort"
    )

    with open(OUTPUT_CSV, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)

        # Optional: Excel separator hint like your input
        writer.writerow(["sep=,"])

        # VERSION row
        writer.writerow(["[VERSION]", "1.2"])

        # Process one employee at a time
        for emp_id, emp_df in df.groupby("EmployeeID", sort=True):
            emp_df = emp_df.copy()
            emp_df = emp_df.sort_values(
                by=["PlanName", "DependentLastName", "DependentFirstName", "DependentSSN"],
                kind="mergesort"
            )
            p = emp_df.iloc[0]

            # ---------- [QB] ----------
            qb_row = [
                "[QB]",
                p["ClientName"],
                p["ClientDivisionName"],
                "",
                p["LastName"],
                "",
                p["FirstName"],
                fmt_ssn(p["SSN"]),
                "",

                "",  # Phone 1
                "",  # Phone 2
                "",  # filler

                p["Address1"],
                p["Address2"],
                p["City"],
                p["StateOrProvince"],
                p["PostalCode"],
                p["Country"],
                "TRUE" if p["PremiumAddressSameAsPrimary"].upper() == "TRUE" else "FALSE",

                "", "", "", "", "", "",

                p["Sex"],
                p["DOB"],
                p["TobaccoUse"],
                p["EmployeeType"],
                p["EmployeePayrollType"],
                p["SecondEventOriginalFDOC"],
                p["PremiumCouponType"],
                p["UsesHCTC"].lower() if p["UsesHCTC"] else "",
                p["Active"].lower() if p["Active"] else "",
                p["AllowMemberSSO"].lower() if p["AllowMemberSSO"] else "",
                "", ""
            ]

            writer.writerow(qb_row)

            # ---------- [QBEVENT] ----------
            event_row = [
                "[QBEVENT]",
                p["EventType"],                 # EventType
                p["EventDate"],                 # EventDate
                p["DependentEnrollmentDate"],   # FDOC / EnrollmentDate
                fmt_ssn(p["EmployeeSSN"]),      # EmployeeSSN (NO DASHES)
                p["EmployeeName"],              # EmployeeName
                "", "", ""                      # filler
            ]
            writer.writerow(event_row)

            # ---------- [QBPLANINITIAL] employee-level plans ----------
            emp_plans = (
                emp_df[emp_df["PlanName"] != ""]
                .loc[:, ["PlanName", "CoverageLevel"]]
                .drop_duplicates()
            )
            for _, row in emp_plans.iterrows():
                writer.writerow([
                    "[QBPLANINITIAL]",
                    row["PlanName"],
                    row["CoverageLevel"]
                ])

            # ---------- Dependents ----------
            deps = emp_df[emp_df["DependentSSN"] != ""]
            for dep_ssn, dep_df in deps.groupby("DependentSSN", sort=True):
                dep_df = dep_df.copy().sort_values(
                    by=["PlanName", "CoverageLevel"],
                    kind="mergesort"
                )
                d = dep_df.iloc[0]

                # [QBDEPENDENT]
                # Age REMOVED from output.
                # FIX: one address filler before Sex, and one placeholder between DOB and Disabled.
                qbdep_row = [
                    "[QBDEPENDENT]",
                    fmt_ssn(d["DependentSSN"]),      # Dependent SSN (NO DASHES)
                    d["DependentRelationship"],      # Relationship
                    "",                              # Title
                    d["DependentFirstName"],         # First Name
                    "",                              # Middle
                    d["DependentLastName"],          # Last Name
                    "", "", "",                      # filler ID/email/phone
                    "TRUE",                          # Address same as QB
                    p["Address1"],                   # Use employee address
                    p["Address2"],
                    p["City"],
                    p["StateOrProvince"],
                    p["PostalCode"],
                    p["Country"],
                    "",                              # address extra
                    d["DependentSex"],               # Sex
                    d["DependentDOB"],               # DOB
                    "",                              # << placeholder column (was Age; left blank)
                    d["IsDisabledDependent"]         # Disabled flag
                ]
                writer.writerow(qbdep_row)

                # [QBDEPENDENTPLANINITIAL] per dependent plan
                dep_plans = (
                    dep_df[dep_df["PlanName"] != ""]
                    .loc[:, ["PlanName"]]
                    .drop_duplicates()
                )
                for _, prow in dep_plans.iterrows():
                    writer.writerow([
                        "[QBDEPENDENTPLANINITIAL]",
                        prow["PlanName"]
                    ])


if __name__ == "__main__":
    main()
