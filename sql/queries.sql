-- =====================================================================
--  Used Car Pricing - SQL market analysis (SQLite)
--  Schema (built in notebooks/01_sql_analysis.ipynb):
--    models   (model_id PK, brand, model)
--    listings (listing_id PK, model_id FK -> models, name, year, selling_price,
--              km_driven, fuel, seller_type, transmission, owner, mileage,
--              engine, max_power, torque, seats)
--  Data was scraped around 2020, so car age = 2020 - year.
-- =====================================================================

-- Q1. Listings and average price per brand (brands with 50+ listings)
SELECT m.brand,
       COUNT(*)                     AS listings,
       ROUND(AVG(l.selling_price))  AS avg_price,
       MIN(l.selling_price)         AS min_price,
       MAX(l.selling_price)         AS max_price
FROM listings l
JOIN models m ON l.model_id = m.model_id
GROUP BY m.brand
HAVING COUNT(*) >= 50
ORDER BY avg_price DESC;

-- Q2. Each brand's share of all listings (top 10)
SELECT brand,
       n                                       AS listings,
       ROUND(100.0 * n / SUM(n) OVER (), 1)    AS pct_of_market
FROM (
    SELECT m.brand, COUNT(*) AS n
    FROM listings l
    JOIN models m ON l.model_id = m.model_id
    GROUP BY m.brand
)
ORDER BY n DESC
LIMIT 10;

-- Q3. Three most expensive models within each fuel type (models with 5+ listings)
WITH model_prices AS (
    SELECT l.fuel,
           m.brand || ' ' || m.model   AS car,
           COUNT(*)                    AS n,
           ROUND(AVG(l.selling_price)) AS avg_price
    FROM listings l
    JOIN models m ON l.model_id = m.model_id
    GROUP BY l.fuel, m.model_id
    HAVING COUNT(*) >= 5
),
ranked AS (
    SELECT *, RANK() OVER (PARTITION BY fuel ORDER BY avg_price DESC) AS price_rank
    FROM model_prices
)
SELECT fuel, price_rank, car, n, avg_price
FROM ranked
WHERE price_rank <= 3
ORDER BY fuel, price_rank;

-- Q4. Depreciation curve of one popular model (Maruti Swift), year by year
--     Fixing the model compares like with like (no brand-mix effect).
--     The Swift Dzire is a different body type (sedan), so it is excluded.
WITH by_age AS (
    SELECT 2020 - l.year               AS car_age,
           COUNT(*)                    AS n,
           ROUND(AVG(l.selling_price)) AS avg_price
    FROM listings l
    JOIN models m ON l.model_id = m.model_id
    WHERE m.brand = 'Maruti' AND m.model = 'Swift'
      AND l.name NOT LIKE '%Dzire%'
    GROUP BY car_age
    HAVING COUNT(*) >= 10
)
SELECT car_age, n, avg_price,
       ROUND(100.0 * (avg_price - LAG(avg_price) OVER (ORDER BY car_age))
             / LAG(avg_price) OVER (ORDER BY car_age), 1) AS pct_change_vs_prev_year
FROM by_age
ORDER BY car_age;

-- Q5. Dealer vs individual sellers, by age band
SELECT CASE
           WHEN 2020 - year <= 3 THEN '1) 0-3 yrs'
           WHEN 2020 - year <= 7 THEN '2) 4-7 yrs'
           ELSE                       '3) 8+ yrs'
       END                         AS age_band,
       seller_type,
       COUNT(*)                    AS listings,
       ROUND(AVG(selling_price))   AS avg_price
FROM listings
GROUP BY age_band, seller_type
ORDER BY age_band, seller_type;

-- Q6. Does each extra previous owner lower the price? (cars aged 4-7 years only)
SELECT owner,
       COUNT(*)                    AS listings,
       ROUND(AVG(selling_price))   AS avg_price,
       ROUND(AVG(km_driven))       AS avg_km
FROM listings
WHERE 2020 - year BETWEEN 4 AND 7
  AND owner <> 'Test Drive Car'
GROUP BY owner
ORDER BY avg_price DESC;

-- Q7. Brands priced above the overall market average (subquery)
SELECT m.brand,
       COUNT(*)                    AS listings,
       ROUND(AVG(l.selling_price)) AS avg_price
FROM listings l
JOIN models m ON l.model_id = m.model_id
GROUP BY m.brand
HAVING AVG(l.selling_price) > (SELECT AVG(selling_price) FROM listings)
   AND COUNT(*) >= 20
ORDER BY avg_price DESC;

-- Q8. Share of automatic cars per brand (brands with 50+ listings)
SELECT m.brand,
       COUNT(*) AS listings,
       ROUND(100.0 * SUM(CASE WHEN l.transmission = 'Automatic' THEN 1 ELSE 0 END)
             / COUNT(*), 1) AS pct_automatic
FROM listings l
JOIN models m ON l.model_id = m.model_id
GROUP BY m.brand
HAVING COUNT(*) >= 50
ORDER BY pct_automatic DESC;
