"""
Inclusive Hire - Salary Prediction API

Serves the best-performing regression model (Random Forest, selected in
summative/linear_regression/multivariate.ipynb) behind a small FastAPI
service so the Flutter app can request a "fair offer" salary estimate.
"""

import os
from typing import Literal

import joblib
import pandas as pd
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field
from sklearn.ensemble import RandomForestRegressor
from sklearn.metrics import mean_squared_error, r2_score
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
MODEL_PATH = os.path.join(BASE_DIR, "best_model.pkl")
SCALER_PATH = os.path.join(BASE_DIR, "scaler.pkl")
FEATURE_COLUMNS_PATH = os.path.join(BASE_DIR, "feature_columns.pkl")
TRAINING_DATA_PATH = os.path.join(BASE_DIR, "training_data.csv")

NUMERIC_COLUMNS = ["experience_years", "education_level", "weekly_hours", "weeks_worked"]
CATEGORICAL_COLUMNS = ["accommodation_type", "employment_type", "industry_sector"]
WORK_LOCATION_TO_NUMERIC = {"On-Field": 0, "Remote": 1}

app = FastAPI(
    title="Inclusive Hire — Salary Prediction API",
    description=(
        "Predicts an expected fair annual salary for a job seeker based on "
        "experience, education, industry, employment type, hours, and "
        "disability/accommodation profile. Supports the Inclusive Hire "
        "mission of connecting disabled job seekers with inclusive employers."
    ),
    version="1.0.0",
)

# ---------------------------------------------------------------------------
# CORS
#
# We do NOT use allow_origins=["*"]. This API returns a salary estimate tied
# to a specific individual's inputs, so we restrict which front-ends may call
# it cross-origin, rather than allowing any website on the internet to embed
# it. Allowed origins are the deployed Inclusive Hire web app and the local
# dev servers used while building it (Flutter web dev server + a generic
# localhost React/Next dev port); a real production deployment would replace
# these placeholders with the actual production domain(s).
#
# Methods are restricted to GET (health checks, docs) and POST (the actual
# prediction/retrain calls) — this API has no PUT/DELETE/PATCH routes, so
# there is no reason to allow them cross-origin.
#
# Headers are restricted to Content-Type (required for JSON POST bodies) and
# Authorization (reserved for when this API adds auth in front of /retrain).
#
# allow_credentials=True because the web app may eventually need to send a
# session cookie / auth header for the retrain endpoint; combining this with
# a wildcard origin is disallowed by browsers anyway, which is another reason
# explicit origins are required here, not "*".
# ---------------------------------------------------------------------------
ALLOWED_ORIGINS = [
    "https://inclusive-hire.app",
    "http://localhost:3000",
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=ALLOWED_ORIGINS,
    allow_credentials=True,
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type", "Authorization"],
)

model = joblib.load(MODEL_PATH)
scaler = joblib.load(SCALER_PATH)
feature_columns = joblib.load(FEATURE_COLUMNS_PATH)


ACCOMMODATION_TYPES = Literal[
    "None", "Hearing", "Vision", "Ambulatory", "Cognitive",
    "SelfCare_IndependentLiving", "Multiple",
]
EMPLOYMENT_TYPES = Literal[
    "Private_for_profit", "Private_nonprofit", "Local_government",
    "State_government", "Federal_government", "Self_employed_inc",
    "Self_employed_not_inc", "Without_pay_family_business",
]
INDUSTRY_SECTORS = Literal[
    "Agriculture_Forestry_Fishing", "Mining_Extraction", "Utilities",
    "Construction", "Manufacturing", "Wholesale_Trade", "Retail_Trade",
    "Transportation_Warehousing", "Information", "Finance_Insurance",
    "Real_Estate", "Professional_Scientific_Technical",
    "Management_of_Companies", "Administrative_Support_Waste_Mgmt",
    "Educational_Services", "Health_Care_Social_Assistance",
    "Arts_Entertainment_Recreation", "Accommodation_Food_Services",
    "Other_Services", "Public_Administration", "Other_Not_Classified",
]
WORK_LOCATIONS = Literal["Remote", "On-Field"]


class PredictionInput(BaseModel):
    experience_years: float = Field(
        ..., ge=0, le=64,
        description="Years of work experience (derived range observed in training data: 0-64).",
    )
    education_level: int = Field(
        ..., ge=0, le=4,
        description="0=Less than high school, 1=High school grad, 2=Some college/Associate's, "
                    "3=Bachelor's, 4=Graduate/professional degree.",
    )
    weekly_hours: float = Field(..., ge=1, le=99, description="Usual hours worked per week (1-99).")
    weeks_worked: float = Field(..., ge=1, le=52, description="Weeks worked in the past 12 months (1-52).")
    disability_status: int = Field(..., ge=0, le=1, description="0=No disability, 1=Has a disability.")
    accommodation_type: ACCOMMODATION_TYPES = Field(
        ..., description="Primary accommodation/support need, if any.",
    )
    employment_type: EMPLOYMENT_TYPES = Field(..., description="Class of worker / employment arrangement.")
    industry_sector: INDUSTRY_SECTORS = Field(..., description="Broad industry sector of the job.")
    work_location: WORK_LOCATIONS = Field(..., description="Whether the role is Remote or On-Field (on-site).")


class PredictionOutput(BaseModel):
    predicted_salary: float
    currency: str = "USD"
    model_used: str = "Random Forest Regressor"


class RetrainRow(PredictionInput):
    actual_salary: float = Field(..., gt=0, description="Observed/true annual salary for this record.")


class RetrainRequest(BaseModel):
    rows: list[RetrainRow] = Field(..., min_length=1)


def build_feature_row(payload: PredictionInput) -> pd.DataFrame:
    row = {col: 0 for col in feature_columns}
    numeric_values = {
        "experience_years": payload.experience_years,
        "education_level": payload.education_level,
        "weekly_hours": payload.weekly_hours,
        "weeks_worked": payload.weeks_worked,
    }
    scaled = scaler.transform(pd.DataFrame([numeric_values])[NUMERIC_COLUMNS])[0]
    for col, value in zip(NUMERIC_COLUMNS, scaled):
        row[col] = value
    row["disability_status"] = payload.disability_status
    row["work_location"] = WORK_LOCATION_TO_NUMERIC[payload.work_location]

    for field_name, value in [
        ("accommodation_type", payload.accommodation_type),
        ("employment_type", payload.employment_type),
        ("industry_sector", payload.industry_sector),
    ]:
        dummy_col = f"{field_name}_{value}"
        if dummy_col in row:
            row[dummy_col] = 1
        # if dummy_col isn't in feature_columns, `value` is the baseline
        # category that was dropped during one-hot encoding (drop_first=True)
        # -- leaving every dummy for that field at 0 is the correct encoding.

    return pd.DataFrame([row])[feature_columns]


@app.get("/")
def health_check():
    return {"status": "ok", "service": "Inclusive Hire Salary Prediction API"}


@app.post("/predict", response_model=PredictionOutput)
def predict(payload: PredictionInput):
    features = build_feature_row(payload)
    prediction = float(model.predict(features)[0])
    return PredictionOutput(predicted_salary=round(prediction, 2))


@app.post("/retrain")
def retrain(payload: RetrainRequest):
    """
    Appends newly-submitted labeled rows to the training set, retrains a
    Random Forest on the combined data, and overwrites best_model.pkl /
    scaler.pkl / training_data.csv only if the retrained model performs at
    least as well as the currently-deployed model on a held-out split.
    """
    global model, scaler

    if not os.path.exists(TRAINING_DATA_PATH):
        raise HTTPException(status_code=500, detail="Base training data not found on server.")

    try:
        existing = pd.read_csv(TRAINING_DATA_PATH)
        new_rows = pd.DataFrame([row.model_dump() for row in payload.rows])
        new_rows = new_rows.rename(columns={"actual_salary": "adjusted_wage_income"})
        # training_data.csv stores work_location as numeric 0/1 (matching the
        # notebook's engineered column); incoming rows carry the human-readable
        # "Remote"/"On-Field" label via the shared PredictionInput schema.
        new_rows["work_location"] = new_rows["work_location"].map(WORK_LOCATION_TO_NUMERIC)
        combined = pd.concat([existing, new_rows], ignore_index=True)
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"Could not parse/merge new data: {exc}")

    encoded = pd.get_dummies(combined, columns=CATEGORICAL_COLUMNS, drop_first=True)
    bool_cols = encoded.select_dtypes(include="bool").columns
    encoded[bool_cols] = encoded[bool_cols].astype(int)

    for col in feature_columns:
        if col not in encoded.columns:
            encoded[col] = 0
    X = encoded[feature_columns]
    y = encoded["adjusted_wage_income"]

    X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)

    new_scaler = StandardScaler()
    X_train_scaled = X_train.copy()
    X_test_scaled = X_test.copy()
    X_train_scaled[NUMERIC_COLUMNS] = new_scaler.fit_transform(X_train[NUMERIC_COLUMNS])
    X_test_scaled[NUMERIC_COLUMNS] = new_scaler.transform(X_test[NUMERIC_COLUMNS])

    new_model = RandomForestRegressor(
        n_estimators=150, max_depth=10, min_samples_leaf=5, random_state=42, n_jobs=-1,
    )
    new_model.fit(X_train_scaled, y_train)
    new_test_rmse = mean_squared_error(y_test, new_model.predict(X_test_scaled)) ** 0.5
    new_test_r2 = r2_score(y_test, new_model.predict(X_test_scaled))

    current_test_rmse = mean_squared_error(y_test, model.predict(X_test_scaled)) ** 0.5

    improved = new_test_rmse <= current_test_rmse
    if improved:
        joblib.dump(new_model, MODEL_PATH)
        joblib.dump(new_scaler, SCALER_PATH)
        combined.to_csv(TRAINING_DATA_PATH, index=False)
        model = new_model
        scaler = new_scaler

    return {
        "rows_added": len(new_rows),
        "total_rows": len(combined),
        "new_model_test_rmse": round(new_test_rmse, 2),
        "new_model_test_r2": round(new_test_r2, 4),
        "previous_model_test_rmse": round(current_test_rmse, 2),
        "model_updated": improved,
    }


if __name__ == "__main__":
    import uvicorn

    uvicorn.run("prediction:app", host="0.0.0.0", port=int(os.environ.get("PORT", 8000)), reload=True)
