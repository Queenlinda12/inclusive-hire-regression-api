"""
One-time data preparation script (not part of the graded pipeline).

Source: U.S. Census Bureau, 2022 American Community Survey (ACS) 1-Year
Public Use Microdata Sample (PUMS), Oregon person-level records.
Downloaded from: https://www2.census.gov/programs-surveys/acs/data/pums/2022/1-Year/csv_por.zip

This script only SELECTS the raw columns relevant to the Inclusive Hire
mission and filters to working-age, employed wage earners. All feature
engineering (encoding, scaling, derived features) happens inside
multivariate.ipynb, not here.
"""

import pandas as pd

RAW_PATH = "../../_pums_raw/psam_p41.csv"
OUT_PATH = "inclusive_hire_salary_data.csv"

COLUMNS = [
    "AGEP",    # age
    "SCHL",    # educational attainment (ordinal code)
    "WAGP",    # wages/salary income, past 12 months
    "ADJINC",  # income adjustment factor (inflation to 2022 dollars)
    "DIS",     # disability indicator (1=yes, 2=no)
    "DDRS",    # self-care difficulty
    "DEAR",    # hearing difficulty
    "DEYE",    # vision difficulty
    "DOUT",    # independent living difficulty
    "DPHY",    # ambulatory/physical difficulty
    "DREM",    # cognitive difficulty
    "ESR",     # employment status recode
    "COW",     # class of worker
    "WKHP",    # usual hours worked per week
    "WKWN",    # weeks worked past 12 months
    "PUMA",    # Public Use Microdata Area (sub-state region)
    "NAICSP",  # industry (NAICS code, string)
    "PWGTP",   # person weight (survey weight, kept for reference only)
]

df = pd.read_csv(RAW_PATH, usecols=COLUMNS, dtype={"NAICSP": "string"})

# Employed civilians only (ESR: 1=employed at work, 2=employed not at work,
# 4/5 = armed forces at/not at work). Keep 1 and 2 (civilian employed).
df = df[df["ESR"].isin([1, 2])]

# Positive wage income only -- we are predicting salary, not zero-income cases.
df = df[df["WAGP"] > 0]

# Working-age adults.
df = df[(df["AGEP"] >= 18) & (df["AGEP"] <= 70)]

# Drop rows with missing disability-detail flags (small number of allocations).
df = df.dropna(subset=["DDRS", "DEAR", "DEYE", "DOUT", "DPHY", "DREM", "NAICSP"])

df.to_csv(OUT_PATH, index=False)
print(f"Wrote {len(df)} rows, {df.shape[1]} columns to {OUT_PATH}")
