# Inclusive Hire — Fair Salary Estimator

Inclusive Hire connects disabled job seekers to inclusive employers and mentors. This project
predicts an **expected fair annual salary** for a job seeker from their experience, education,
industry, employment type, hours, and disability/accommodation profile, powering a "fair offer
estimator" feature so both job seekers and employers have a data-grounded reference point during
salary negotiation.

## Dataset

U.S. Census Bureau, **2022 American Community Survey (ACS) 1-Year Public Use Microdata Sample
(PUMS)**, Oregon person-level records
([source](https://www2.census.gov/programs-surveys/acs/data/pums/2022/1-Year/csv_por.zip)) —
18,135 real employed adults, filtered to ages 18–70 with positive wage income. This is one of the
few public sources that records detailed functional disability indicators (hearing, vision,
cognitive, ambulatory, self-care difficulty) alongside wage income, education, industry, and
hours worked. See `summative/linear_regression/prepare_data.py` for the exact extraction and
`summative/linear_regression/multivariate.ipynb` for full feature-engineering rationale.

## API

- Public prediction API: `TODO: paste Render URL here` (e.g. `https://inclusive-hire-salary-api.onrender.com`)
- Swagger UI docs: `TODO: paste Render URL here/docs`

## Video Demo

- YouTube demo (≤7 min): `TODO: paste video link here`

## Repository Structure

```
linear_regression_model/
├── summative/
│   ├── linear_regression/
│   │   ├── multivariate.ipynb       # EDA, feature engineering, model comparison
│   │   ├── prepare_data.py          # raw PUMS -> filtered dataset extraction script
│   │   └── inclusive_hire_salary_data.csv
│   ├── API/
│   │   ├── prediction.py            # FastAPI app (/predict, /retrain, /)
│   │   ├── best_model.pkl           # saved best model (Random Forest)
│   │   ├── scaler.pkl               # fitted StandardScaler
│   │   ├── feature_columns.pkl      # exact training column order for encoding
│   │   ├── training_data.csv        # base data used by /retrain
│   │   └── requirements.txt
│   ├── FlutterApp/
│   │   └── inclusive_hire_predictor/  # single-page Flutter predictor app
│   ├── pyproject.toml
│   └── uv.lock
└── render.yaml
```

## Running the Notebook Locally

This project uses [`uv`](https://docs.astral.sh/uv/) for Python package/environment management.
The `uv` project (`pyproject.toml` / `uv.lock`) lives in `summative/`.

```bash
cd linear_regression_model/summative
uv sync
uv run jupyter notebook linear_regression/multivariate.ipynb
```

## Running the API Locally

```bash
cd linear_regression_model/summative/API
uv run uvicorn prediction:app --host 0.0.0.0 --port 8000
```

Then open `http://localhost:8000/docs` for the Swagger UI.

### Deploying to Render

1. Push this repository to GitHub.
2. On [Render](https://render.com), click **New > Web Service** and connect the GitHub repo.
3. Render will detect `render.yaml` at the repo root of `linear_regression_model/` (or manually
   set: root directory `summative/API`, build command `pip install -r requirements.txt`, start
   command `uvicorn prediction:app --host 0.0.0.0 --port $PORT`).
4. Choose the free plan and deploy. Render will give you a public URL like
   `https://inclusive-hire-salary-api.onrender.com` — paste it into this README and into
   `apiBaseUrl` in `summative/FlutterApp/inclusive_hire_predictor/lib/main.dart`.

## Running the Flutter App Locally

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install).

```bash
cd linear_regression_model/summative/FlutterApp/inclusive_hire_predictor
flutter pub get
# Update apiBaseUrl in lib/main.dart with your deployed Render URL first.
flutter run
```

Select a connected device/emulator/Chrome when prompted. The app is a single page with 9 input
fields matching the API's prediction inputs (experience years, education level, weekly hours,
weeks worked, disability status, accommodation type, employment type, industry sector, work
location), a **Predict** button, and a result/error display area. Categorical fields (education
level, disability status, accommodation type, employment type, industry sector, work location)
are dropdowns; numeric fields (experience years, weekly hours, weeks worked) are text inputs.

**Note on `work_location`:** this replaces an earlier `region` feature (Census PUMA codes,
Oregon-specific and not meaningful for this use case). PUMS has no real remote/on-site column,
so `work_location` is a **synthetic, documented** feature engineered from industry sector — see
the markdown cells in `multivariate.ipynb` right before/after the `work_location` cell for the
exact assumption and a sanity check of the result.
