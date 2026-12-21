# Project Guide: Used Car Price Analysis & Prediction

This guide explains **what the project does, where every file is, and where to find every result**.
For a short results summary, see [`README.md`](README.md).

---

## 1. The project in one minute

Used-car platforms have to put a price on every listing. If the price is too high the car doesn't sell; if it's too low the platform loses money.
This project uses **real CarDekho listings from India** to answer three questions:

| # | Question | Skill used | Answer |
|---|---|---|---|
| 1 | What does the used-car market look like? | SQL + exploratory analysis | Maruti and Hyundai make up about half of all listings. Age and power drive price the most. |
| 2 | Do claims like "automatics cost more" hold up? | Statistical tests | Raw gap 157%. Same brands and age: 29%. Everything else held fixed: only 6%. Most of the gap is **confounding**. |
| 3 | Can we predict a fair price? | Machine learning (regression) | Yes. Tuned Gradient Boosting: **R² = 0.92**, **11.7% median error**, 73% of cars priced within 20%. |

Two extras build on these:
- a **fair-price checker** that flags overpriced listings, possible bargains and likely data-entry errors
- **K-Means market segments**: four groups of cars with clear business descriptions

---

## 2. Where everything is

```
used-car-pricing/
│
├── README.md                  ← short summary of results (what recruiters read first)
├── PROJECT_GUIDE.md           ← this file: full map of the project
├── requirements.txt           ← Python packages and versions
├── .gitignore                 ← keeps data, the model and .venv out of Git
│
├── data/
│   ├── Car details v3.csv     ← RAW data: 8,128 listings (downloaded, not in Git)
│   ├── cars.db                ← SQLite database built by notebook 01 (not in Git)
│   └── cars_clean.csv         ← CLEAN data: 6,710 listings, made by notebook 02 (not in Git)
│
├── sql/
│   └── queries.sql            ← the 8 business SQL queries (run by notebook 01)
│
├── notebooks/                 ← the analysis; run in order 01 → 05
│   ├── 01_sql_analysis.ipynb
│   ├── 02_cleaning_eda.ipynb
│   ├── 03_statistics.ipynb
│   ├── 04_price_model.ipynb
│   └── 05_market_segments.ipynb
│
├── reports/figures/           ← all 12 charts, saved as PNG by the notebooks
│
├── models/
│   └── price_model.joblib     ← final trained pipeline, saved by notebook 04 (not in Git)
│
└── .venv/                     ← Python environment with all packages (not in Git)
```

"Not in Git" means `.gitignore` excludes the file. Data files and the model are recreated by running the notebooks, and the raw CSV comes from Kaggle.

---

## 3. How the pieces connect

```
 Car details v3.csv (raw, 8,128 rows)
        │
        ├──► 01_sql_analysis ──► cars.db (SQLite) ──► 8 SQL queries (sql/queries.sql)
        │
        └──► 02_cleaning_eda ──► cars_clean.csv (6,710 rows) + charts 01–07
                                       │
                 ┌─────────────────────┼─────────────────────┐
                 ▼                     ▼                     ▼
          03_statistics         04_price_model        05_market_segments
          charts 08             charts 09–10          charts 11–12
                                price_model.joblib
```

- Notebook **01** reads the raw CSV on its own (it removes duplicates itself).
- Notebook **02** does the full cleaning and saves `cars_clean.csv`.
- Notebooks **03, 04 and 05** all read `cars_clean.csv`, so **run 02 before them**.

---

## 4. Notebook-by-notebook walkthrough

### 01 · SQL market analysis — [`notebooks/01_sql_analysis.ipynb`](notebooks/01_sql_analysis.ipynb)

**Purpose:** understand the market with SQL before any modelling.

| Section | What happens |
|---|---|
| Load | Reads the raw CSV and removes **1,202 exact duplicate rows** (8,128 → 6,926). |
| Normalize | Splits the flat table into **`models`** (212 rows: brand + model) and **`listings`** (6,926 rows, linked by `model_id`), then loads both into SQLite. Handles two-word brands (Land Rover) and models (Grand i10, Wagon R). |
| Q1–Q8 | Runs each query from `sql/queries.sql` and explains the result under it. |

| Query | Business question | SQL technique | Key finding |
|---|---|---|---|
| Q1 | Average price per brand | `JOIN`, `GROUP BY`, `HAVING` | Toyota highest of mass brands (₹8.9L); Maruti ₹3.9L |
| Q2 | Market share by brand | `SUM() OVER ()` | Maruti 31% + Hyundai 18% ≈ half the market |
| Q3 | Top 3 models per fuel type | `RANK() OVER (PARTITION BY fuel)` | Diesel top = luxury (Jaguar XF, BMW 5); petrol top = Creta |
| Q4 | Swift depreciation by year | CTE + `LAG()` | Price roughly halves from age 1 to age 10 |
| Q5 | Dealer vs individual, by age band | `CASE WHEN` | Dealers higher in every band (partly because they sell pricier cars) |
| Q6 | Effect of previous owners | `WHERE` + `GROUP BY` | ₹5.8L → ₹5.3L → ₹4.7L → ₹3.9L per extra owner |
| Q7 | Brands above market average | Subquery | 8 brands above about ₹5.2L |
| Q8 | % automatic per brand | Conditional aggregation | Only about 8% automatic overall; Skoda 27% |

---

### 02 · Cleaning, features and EDA — [`notebooks/02_cleaning_eda.ipynb`](notebooks/02_cleaning_eda.ipynb)

**Purpose:** turn messy text data into a clean numeric table, then explore what drives price.

**Cleaning steps (8,128 → 6,710 rows):**

| Step | Rows left | Why |
|---|---|---|
| Raw | 8,128 | |
| Remove exact duplicates | 6,926 | The same car in train and test would inflate scores (leakage) |
| Remove "Test Drive Car" | 6,921 | Not a real used car; only 5 rows |
| Remove km driven > 500,000 | 6,918 | 3 impossible values (up to 2.36 million km) |
| Remove rows missing all specs | 6,710 | About 3% of rows had no engine, power, mileage or seats |

**Columns created:**

| New column | Built from | Notes |
|---|---|---|
| `engine_cc` | `"1248 CC"` → 1248 | |
| `power_bhp` | `"74 bhp"` → 74 | `0` or blank → missing |
| `mileage_num` | `"23.4 kmpl"` → 23.4 | km/kg (gas cars) and 0 → missing, because the units differ |
| `brand`, `model` | first and second word of `name` | |
| `car_age` | `2020 − year` | Data was scraped around 2020 |
| `fuel_group` | CNG + LPG merged | Too rare on their own |
| `seller_type` | Trustmark Dealer → Dealer | Trustmark is CarDekho's certified-dealer label |
| `owner_rank` | First=1 … Fourth+=4 | Ordinal encoding |
| `log_price` | `log(selling_price)` | Fixes skew (5.4 → −0.2) |
| *(dropped)* `torque` | | Too many inconsistent formats |

**EDA charts:** see section 5. The notebook ends with **"5 key findings"** and limitations.

---

### 03 · Statistical tests — [`notebooks/03_statistics.ipynb`](notebooks/03_statistics.ipynb)

**Purpose:** test claims properly, with hypotheses, p-values, confidence intervals and assumption checks. Every test uses `log(price)`.

| Test | Method | Result |
|---|---|---|
| 1. How fast do cars lose value? | Linear regression of log price on age, with a 95% CI for the slope | Swift: **9.0%/year** (CI 8.5–9.6%). 17 popular models: 8.6% (Grand i10) to 14.8% (Honda City). |
| 2. Are automatics more expensive? | Welch's t-test, raw and controlled | Raw **+157%** → same brands (Maruti/Hyundai) aged 2–6: **+29%** (CI 20–38%). Automatics are newer, more powerful and more often luxury brands. |
| 3. Does price differ by fuel? | One-way ANOVA + Levene's test | Yes (F = 494). Levene rejects equal variances, so treat it with care. Diesels are also bigger cars. |
| 4. Seller type × transmission? | Chi-square test of independence | Linked: **25.7%** of dealer listings are automatic vs **6.5%** of individual listings. |

The notebook ends with a **summary table** and a lesson for the model.

---

### 04 · Price prediction model — [`notebooks/04_price_model.ipynb`](notebooks/04_price_model.ipynb)

**Purpose:** predict a fair price, understand the model, and turn it into a business tool.

| Section | What happens | Key result |
|---|---|---|
| Setup | Features: 7 numeric + 4 categorical; target `log_price`; 80/20 split (5,368 / 1,342) | |
| Pipeline | Median imputation + scaling (numeric), one-hot encoding with rare brands grouped (categorical) | Fitted inside cross-validation, so no leakage |
| Model comparison | Baseline vs Linear Regression vs Random Forest vs Gradient Boosting, 5-fold CV | Baseline R² ≈ 0 · Linear 0.89 · RF 0.91 · GB 0.91 |
| Tuning | `RandomizedSearchCV` (25 combinations × 5 folds) on Gradient Boosting | CV MAE (log) 0.168 → **0.151** |
| Test evaluation | Test set used **once** | **R² 0.92**, MAE ₹74.7k, **median error 11.7%**, 73% within 20% |
| Residual analysis | Error by price band, luxury vs mass-market, and by brand | Worst: luxury brands (23%), cars under ₹3L (15%), Ford/Tata/Chevrolet (16–17%) |
| Feature importance | Gradient Boosting importances | Age 47%, power 31%, engine 9% |
| Linear coefficients | Each coefficient converted to a % effect on price | −10.7%/year, +8.7%/10 bhp, −5.9%/owner, **automatic only +6%** |
| Do the models agree? | Linear standardized coefficients vs GB importance | Same top 3 in the same order: age, power, engine |
| Trade-off | Table: Linear vs tree models | Gradient Boosting sets the price; Linear Regression explains it |
| Fair-price checker | Asking price vs model price (±20%) | 72% fair · 16% overpriced · 12% possible bargains; extreme flags often look like data-entry errors |
| Save | Writes `models/price_model.joblib` | |

---

### 05 · Market segments (optional extension) — [`notebooks/05_market_segments.ipynb`](notebooks/05_market_segments.ipynb)

**Purpose:** find natural groups of cars without labels.

- **Features:** power, age, km driven, log price, all scaled so each counts equally
- **Choosing k:** elbow method; the gains flatten after **k = 4**

| Segment | Listings | Median price | Profile |
|---|---|---|---|
| Old budget cars | 1,459 | ₹1.55L | 10 years old, 67 bhp, mostly petrol |
| High-mileage diesels | 1,549 | ₹3.85L | 8 years old, 120k km, 85% diesel |
| Young mainstream cars | 3,009 | ₹5.2L | 4 years old, 40k km |
| Premium & powerful | 692 | ₹11.5L | 142 bhp, 42% automatic, mostly SUVs |

---

## 5. Chart index — [`reports/figures/`](reports/figures/)

| File | Made in | Shows |
|---|---|---|
| `01_price_distribution.png` | 02 | Raw price is skewed; log price is symmetric |
| `02_price_vs_age.png` | 02 | Price falls with age (scatter + median line) |
| `03_price_vs_km.png` | 02 | Weak link between km driven and price |
| `04_price_by_category.png` | 02 | Box plots by fuel, transmission, seller type |
| `05_power_vs_price.png` | 02 | More power, higher price; automatics are more powerful |
| `06_correlation_heatmap.png` | 02 | Age (−0.71) and power (+0.65) correlate most with price |
| `07_price_by_brand.png` | 02 | Median price per brand |
| `08_swift_depreciation.png` | 03 | Swift listings with the −9.0%/year fitted curve |
| `09_predicted_vs_actual.png` | 04 | Model accuracy, plus error by price band |
| `10_feature_importance.png` | 04 | What the model relies on |
| `11_kmeans_elbow.png` | 05 | Choosing the number of clusters |
| `12_kmeans_segments.png` | 05 | The 4 market segments on age vs price |

---

## 6. "Where do I find…?" (interview quick reference)

| If asked about… | Look at |
|---|---|
| Why you normalized the data / what joins you used | Notebook 01, "Normalize into two tables" + `sql/queries.sql` |
| A window-function example | Q2 (`SUM OVER`), Q3 (`RANK`), Q4 (`LAG`) |
| How you handled missing values and outliers | Notebook 02, "Cleaning decisions" table |
| Why you used log(price) | Notebook 02, EDA 1 (skewness 5.4 → −0.2) and the notebook 04 intro |
| How fast cars depreciate | Notebook 03, Test 1 |
| Confounding / correlation vs causation | Notebook 03 Test 2 + notebook 04 "Reading the Linear Regression" (157% → 29% → 6%) |
| ANOVA assumptions | Notebook 03, Test 3 (Levene's test) |
| Why not just report accuracy or R² | Notebook 04, test results (MAE in ₹, median % error, within 20%) |
| Data leakage | Duplicates removed before the split (02); preprocessing inside the pipeline (04); test set used once (04) |
| Why Gradient Boosting over Linear Regression | Notebook 04, "Trade-off" table |
| Where the model fails, and how to improve it | Notebook 04, "Where does the model go wrong?" |
| Business value | Notebook 04, fair-price checker; notebook 05, segments |
| Limitations | Notebook 02 findings + README "Limitations & next steps" |

---

## 7. Key decisions and why

| Decision | Reason |
|---|---|
| Car age = 2020 − year | The data was collected around 2020; using today's year would add the same offset to every car |
| Remove duplicates **before** splitting | Otherwise identical cars land in both train and test, which is leakage |
| Model `log(price)` | Removes skew; errors become percentages, which is fair across cheap and expensive cars |
| Run tests on log prices | t-tests and ANOVA behave badly on heavily skewed data |
| Controlled comparison for automatics | Raw comparisons mix in age, power and brand (confounding) |
| Drop `name`, `model` and `torque` as features | Too many unique values (overfitting) or too messy to parse reliably |
| Preprocessing inside a `Pipeline` | Imputation and scaling are learned from training folds only |
| Baseline model first | Gives a floor that every real model must clearly beat |
| Report MAE in ₹ and median % error | R² alone means little to a business audience |
| Test set used once | Using it during tuning would make the score optimistic |

---

## 8. How to run

Quick version (full instructions in [`README.md`](README.md)):

1. Open the `used-car-pricing` folder in VS Code or Jupyter.
2. Select the **`.venv`** Python environment as the kernel.
3. Run the notebooks in order: **01 → 02 → 03 → 04 → 05**. Notebook 04 takes about a minute.

The notebooks are saved **with their outputs**, so you can read every result without running anything.

---

## 9. Concepts used

| Area | Concepts |
|---|---|
| SQL | Primary/foreign keys, normalization, joins, `GROUP BY`/`HAVING`, `CASE WHEN`, subqueries, CTEs, window functions (`RANK`, `LAG`, `SUM OVER`) |
| Pandas & EDA | Duplicates, missing values, outliers, regex text extraction, feature creation, groupby/aggregation, univariate/bivariate/multivariate plots |
| Statistics | Skewness, log transform, correlation vs causation, confounding, hypothesis testing, p-values, confidence intervals, Welch's t-test, ANOVA, Levene's test, chi-square, CLT |
| Machine learning | Regression, train/test split, baseline, pipelines, `ColumnTransformer`, one-hot/ordinal encoding, imputation, scaling, K-fold CV, Linear Regression, Random Forest, Gradient Boosting, hyperparameter tuning, R²/MAE/RMSE, residual analysis, feature importance, leakage prevention, K-Means, elbow method |

---

## 10. Limitations

- **Asking prices, not final sale prices,** from one website around 2020.
- **No condition data** (accidents, service history). This is the main cause of errors on old budget cars.
- **Few luxury cars** (under 2% of listings), so luxury predictions are the weakest.
- **Cross-sectional data:** depreciation compares different cars of different ages, not the same car tracked over time.
- **Observational data:** the tests show associations, not proof of cause.
