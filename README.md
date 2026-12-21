# Used Car Price Analysis & Prediction

**What decides a used car's price, and can we predict a fair one?**

Used-car platforms have to price every listing: too high and the car sits unsold, too low and they lose money.
This project analyses **6,700+ real Indian used-car listings from CarDekho** with SQL, exploratory analysis and statistical tests,
then builds a regression model that estimates a fair price and flags over- and under-priced listings.

![Predicted vs actual price](reports/figures/09_predicted_vs_actual.png)

---

## Key results

| | Result |
|---|---|
| **Depreciation** | A Maruti Swift loses **9.0% of its value per year** (95% CI 8.5-9.6%). Across 17 popular models the rate ranges from 8.6% (Hyundai Grand i10) to 14.8% (Honda City). |
| **Confounding** | Automatics are listed **157% higher** than manual cars overall, but only **29% higher** (95% CI 20-38%) when comparing the same brands at a similar age. Most of the gap comes from automatics being newer, more powerful and more often luxury brands. |
| **Model accuracy** | Tuned Gradient Boosting: **R² = 0.92**, **median error 11.7%**, **73% of cars priced within 20%** on a held-out test set (Linear Regression: 15.1% median error). |
| **Price drivers** | Car age (47%) and power (31%) account for almost 80% of the model's decisions, and the Linear Regression agrees on the same top three features. Holding everything else fixed: **−10.7% per year of age**, **+8.7% per 10 bhp**, **−5.9% per extra owner**. |
| **Weak spots** | Luxury brands (23% median error, under 2% of the data) and cars under ₹3 lakh (15%). |
| **Business use** | A fair-price checker flags 16% of listings as overpriced and 12% as possible bargains. The most extreme flags tend to be data-entry errors. |
| **Market segments** | K-Means finds 4 segments: old budget cars, high-mileage diesels, young mainstream cars, and premium & powerful cars. |

---

## Data

- **Source:** [Vehicle dataset from CarDekho](https://www.kaggle.com/datasets/nehalbirla/vehicle-dataset-from-cardekho) on Kaggle, file `Car details v3.csv`
- **Size:** 8,128 listings and 13 columns (name, year, price, km driven, fuel, seller type, transmission, owners, mileage, engine, power, torque, seats)
- **After cleaning:** 6,710 listings (1,202 exact duplicates removed, plus implausible and incomplete rows)
- Prices are **asking prices** in ₹, scraped around 2020

## Approach

| Step | Notebook | What it does |
|---|---|---|
| 1 | [`01_sql_analysis`](notebooks/01_sql_analysis.ipynb) | Normalizes the flat CSV into `models` and `listings` tables in SQLite, then answers 8 business questions with joins, CTEs, window functions (`RANK`, `LAG`, `SUM OVER`), subqueries and `CASE WHEN`. Queries are in [`sql/queries.sql`](sql/queries.sql). |
| 2 | [`02_cleaning_eda`](notebooks/02_cleaning_eda.ipynb) | Removes duplicates and implausible values, turns text columns (`"1248 CC"`, `"74 bhp"`, `"23.4 kmpl"`) into numbers, creates features (car age, owner rank, log price) and explores price drivers with 7 charts. |
| 3 | [`03_statistics`](notebooks/03_statistics.ipynb) | Depreciation rate with confidence intervals, Welch's t-test (automatic vs manual, raw and controlled), one-way ANOVA with Levene's check (fuel type), chi-square test (seller type × transmission). |
| 4 | [`04_price_model`](notebooks/04_price_model.ipynb) | Scikit-learn pipeline (imputation, scaling, one-hot encoding) comparing a median baseline, Linear Regression, Random Forest and Gradient Boosting with 5-fold CV; randomized-search tuning; one-time test evaluation; residual analysis by price band and brand; Linear Regression coefficients as % effects; linear-vs-tree comparison and trade-off; fair-price checker. |
| 5 | [`05_market_segments`](notebooks/05_market_segments.ipynb) | *(Optional extension)* K-Means clustering on power, age, km driven and log price, with k chosen by the elbow method and each segment described in business terms. |

## Highlights

### 1 · How fast do cars lose value?

![Swift depreciation](reports/figures/08_swift_depreciation.png)

On the log scale, the slope of price against age is a constant yearly percentage loss: **−9.0% per year** for the Swift.
Sedans (Honda City 14.8%, Hyundai Verna 14.1%) lose value fastest, while small hatchbacks and the Mahindra Bolero hold value best.

### 2 · Do automatics really cost more?

| Comparison | Price gap (automatic vs manual) | 95% CI |
|---|---|---|
| All cars | +157% | 140% to 175% |
| Maruti + Hyundai, aged 2-6 years | **+29%** | 20% to 38% |

Automatics are younger (median 4 vs 6 years), more powerful (126 vs 82 bhp) and 24.5% luxury brands (vs 0% of manuals).
Controlling for brand and age removes most of the gap. The same pattern shows up in the dealer-vs-individual comparison:
dealers list far more automatics (25.7% vs 6.5%), which inflates their average prices.

### 3 · Price model

| Model (test set) | R² (log) | R² (₹) | MAE | Median % error | Within 20% |
|---|---|---|---|---|---|
| Median baseline | −0.01 | −0.04 | ₹267,596 | 40.9% | 21.7% |
| Linear Regression | 0.88 | 0.84 | ₹97,593 | 15.1% | 61.5% |
| **Gradient Boosting (tuned)** | **0.92** | **0.91** | **₹74,724** | **11.7%** | **72.7%** |

- The target is `log(price)`, so errors are proportional: a ₹50k miss on a ₹3 lakh car counts more than on a ₹30 lakh car.
- Preprocessing lives inside the pipeline, so it is learned from training folds only, with no leakage. Duplicates were removed before splitting.
- The test set was used once, after model selection and tuning on the training set.

![Feature importance](reports/figures/10_feature_importance.png)

**What the Linear Regression says** (each effect holds all other features fixed):

| Change | Effect on price |
|---|---|
| +1 year of age | −10.7% |
| +10 bhp of power | +8.7% |
| +1 previous owner | −5.9% |
| +10,000 km driven | −0.8% |
| Automatic vs manual | **+6.0%** |
| Diesel vs petrol | +29.4% |

The automatic premium shrinks from **157% (raw) → 29% (same brands and age) → 6% (everything held fixed)**: the confounding story from three angles.

**Linear vs tree models, the trade-off:** Linear Regression is less accurate (15.1% vs 11.7% median error) because it assumes every feature has a constant, additive effect,
for example the same yearly depreciation for every brand. In return, each coefficient reads directly as a % effect on price. Gradient Boosting learns non-linear effects and interactions
and is more accurate, but it can only be explained through importances. Both models rank **age, power and engine size** as the top three drivers.
In practice: use Gradient Boosting to set the price, and Linear Regression to explain it.

### 4 · Fair-price checker

Each listing's asking price is compared with the model's estimate: more than 20% above it is **overpriced**, more than 20% below is a **possible bargain**.
On the test set, 72% of listings were fair, 16% overpriced and 12% possible bargains.
The biggest outliers (for example, a 2020 Volkswagen Polo listed at ₹2.6 lakh) look like data-entry mistakes,
so the checker also works as a **quality check before a listing goes live**.

### 5 · Market segments (K-Means)

| Segment | Listings | Median price | Profile |
|---|---|---|---|
| Old budget cars | 1,459 | ₹1.55 lakh | 10 years old, 67 bhp, mostly petrol |
| High-mileage diesels | 1,549 | ₹3.85 lakh | 8 years old, 120k km, 85% diesel |
| Young mainstream cars | 3,009 | ₹5.2 lakh | 4 years old, 40k km |
| Premium & powerful | 692 | ₹11.5 lakh | 142 bhp, 42% automatic, mostly SUVs |

![Segments](reports/figures/12_kmeans_segments.png)

## Limitations & next steps

- **Asking prices, not sale prices,** from one website around 2020. Market prices have changed since.
- **No condition data** (accidents, service history, inspection score). This is the main reason for errors on old budget cars.
- **Few luxury cars** (under 2% of listings). A separate luxury model or more data would help.
- Depreciation is measured **cross-sectionally** (different cars at different ages), not by tracking the same car over time.
- **Next:** add condition features, try a time-based validation on newer data, and serve the model behind a simple API or app.

## How to run

```bash
git clone <this repo>
cd used-car-pricing
python -m venv .venv
.venv\Scripts\activate          # Windows  (macOS/Linux: source .venv/bin/activate)
pip install -r requirements.txt
```

1. Download `Car details v3.csv` from the [Kaggle dataset](https://www.kaggle.com/datasets/nehalbirla/vehicle-dataset-from-cardekho) into `data/`.
2. Run the notebooks in order: `01` → `02` → `03` → `04` → `05`. Notebook 02 writes `data/cars_clean.csv`, which notebooks 03-05 use.

## Project structure

```
used-car-pricing/
├── data/                  # raw CSV (download from Kaggle) + generated files (git-ignored)
├── models/                # trained pipeline, created by notebook 04 (git-ignored)
├── notebooks/
│   ├── 01_sql_analysis.ipynb
│   ├── 02_cleaning_eda.ipynb
│   ├── 03_statistics.ipynb
│   ├── 04_price_model.ipynb
│   └── 05_market_segments.ipynb
├── reports/figures/       # all charts
├── sql/queries.sql        # the 8 business queries
├── requirements.txt
├── PROJECT_GUIDE.md       # full map of the project: every file, notebook section and result
└── README.md
```

**Tools:** Python, SQL (SQLite), Pandas, NumPy, Matplotlib, Seaborn, SciPy, Scikit-learn
