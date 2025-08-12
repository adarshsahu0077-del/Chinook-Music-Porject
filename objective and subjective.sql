use chinook;

-- Q1. Find the top-selling tracks and top artist in the USA and identify their most famous genres.

select t.name as track_name ,ar.name as artist_name, g.name as genre, sum(il.quantity) as unit_sold from track t
join album  al on al.album_id = t.album_id
join artist ar on al.artist_id = ar.artist_id
join genre g on g.genre_id = t.genre_id
join invoice_line il on il.track_id = t.track_id
join invoice i on i.invoice_id = il.invoice_id
join customer c on i.customer_id = c.customer_id
where c.country = 'USA'
group by t.name,ar.name, g.name
order by sum(il.quantity) desc
limit 10;

-- Q3 What is the customer demographic breakdown (age, gender, location) of Chinook's customer base?
SELECT Country, City, COUNT(*) AS num_customers
FROM Customer
GROUP BY Country, City
ORDER BY Country, num_customers DESC;

-- Q4 Calculate the total revenue and number of invoices for each country, state, and city:

select 
    billing_country,
    billing_state,
    billing_city,
    count(invoice_id) as total_invoices,
    sum(total) as total_revenue
from invoice
group by billing_country, billing_state, billing_city
order by total_revenue desc;

-- Q5 Find the top 5 customers by total revenue in each country

with customer_rev as (
 select c.customer_id, concat(c.first_name,' ', last_name) as customer_name , c.country, sum(total) as total_revenue 
 from customer c
join invoice i on c.customer_id = i.customer_id
group by c.customer_id, concat(c.first_name,' ', last_name) , c.country
),
country_rank as (
select * ,
rank() over (partition by country order by total_revenue desc) as `rank`
from customer_rev)

select * 
from country_rank
where `rank` <= 5;

-- Q6 Identify the top-selling track for each customer

SELECT 
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    t.name AS track_name,
    SUM(il.quantity) AS total_quantity
FROM
    track t
        JOIN
    invoice_line il ON il.track_id = t.track_id
        JOIN
    invoice i ON il.invoice_id = i.invoice_id
        JOIN
    customer c ON c.customer_id = i.customer_id
WHERE
    c.country = 'USA'
GROUP BY customer_name , t.name;

-- Q7 Are there any patterns or trends in customer purchasing behavior (e.g., frequency of purchases, preferred payment methods, average order value)?

-- frequency of purchases
SELECT 
    DATE_FORMAT(i.Invoice_Date, '%Y-%m') AS month_year,
    COUNT(DISTINCT i.Customer_Id) AS total_customers,
    COUNT(*) AS total_purchases,
    COUNT( distinct CASE 
        WHEN DATE_FORMAT(i.Invoice_Date, '%Y-%m') = DATE_FORMAT(first_purchase.first_invoice_date, '%Y-%m')
        THEN i.Customer_Id
    END) AS new_customers
FROM Invoice i
JOIN (
    SELECT 
        Customer_Id, 
        MIN(Invoice_Date) AS first_invoice_date
    FROM Invoice
    GROUP BY Customer_Id
) AS first_purchase
ON i.Customer_Id = first_purchase.Customer_Id
GROUP BY month_year
ORDER BY month_year;

-- average order value 
SELECT 
    Customer_Id,
    SUM(Total) AS total_revenue,
    COUNT(*) AS total_orders,
    ROUND(SUM(Total)/COUNT(*), 2) AS avg_order_value,
    NTILE(4) OVER (ORDER BY SUM(Total)) AS revenue_quartile
FROM Invoice
GROUP BY Customer_Id;

-- Q8 What is the customer churn rate?

with fistnlast_month as (
select customer_id ,
date_format(min(invoice_date),'%Y-%m') as first_month,
date_format(max(invoice_date),'%Y-%m') as last_month
from  invoice
group by customer_id
),

churned_cx as (select last_month as churned_month, count(*) as churned_customer
from fistnlast_month
group by last_month
),
activee as (
select date_format(invoice_date,'%Y-%m') as month_year,
count(distinct customer_id) as active_customers
from invoice
group by month_year 
)

select a.month_year, coalesce(c.churned_customer,0) ,
a.active_customers, 
ROUND(COALESCE(c.churned_customer, 0) / a.active_customers * 100, 2) AS churn_rate_percent
FROM activee a
LEFT JOIN churned_cx c ON a.month_year = c.churned_month
ORDER BY a.month_year;

-- Q9 Calculate the percentage of total sales contributed by each genre in the USA and identify the best-selling genres and artists.

-- Total contribution by each genre in USA

select (g.name) as genre_name, sum(il.Unit_Price * il.Quantity) as total_sales_per_genre
from invoice i join customer c on c.customer_id = i.customer_id
join invoice_line il on il.invoice_id = i.invoice_id
join track t on t.track_id = il.track_id
join genre g on g.genre_id = t.genre_id
where c.country =  'USA'
group by g.name
order by total_sales_per_genre desc;

-- Best selling genre and artist 

select ar.name as artist_name ,(g.name) as genre_name, sum(il.Unit_Price * il.Quantity) as total_sales
from invoice i join customer c on c.customer_id = i.customer_id
join invoice_line il on il.invoice_id = i.invoice_id
join track t on t.track_id = il.track_id
join genre g on g.genre_id = t.genre_id
join album al on al.album_id = t.album_id
join artist ar on ar.artist_id = al.album_id
where c.country =  'USA'
group by g.name, artist_name
order by total_sales desc
limit 10;

-- Q10 Find customers who have purchased tracks from at least 3 different genres

select concat(c.first_name,' ', c.last_name) as customer_name, count(distinct g.name) as genre_count
from invoice i join customer c on c.customer_id = i.customer_id
join invoice_line il on il.invoice_id = i.invoice_id
join track t on t.track_id = il.track_id
join genre g on g.genre_id = t.genre_id  
group by concat(c.first_name,' ', c.last_name)
having genre_count >= 3
order by genre_count desc ;

-- Q11 Rank genres based on their sales performance in the USA

with genre_sales as (
select g.name as genre_name , sum(il.Unit_Price * il.Quantity) as sales_per_genre
from invoice i join customer c on c.customer_id = i.customer_id
join invoice_line il on il.invoice_id = i.invoice_id
join track t on t.track_id = il.track_id
join genre g on g.genre_id = t.genre_id  
where c.country = 'USA'
group by genre_name
)
select * ,
rank() over(order by sales_per_genre desc) `rank`
from genre_sales;

-- Q12 Identify customers who have not made a purchase in the last 3 months

WITH last_invoice AS (
    SELECT MAX(Invoice_Date) AS last_date
    FROM Invoice
),
cutoff_date_cte AS (
    SELECT DATE_SUB(last_date, INTERVAL 3 MONTH) AS cutoff_date
    FROM last_invoice
),
customers_active_recently AS (
    SELECT DISTINCT i.Customer_Id
    FROM Invoice i
    JOIN cutoff_date_cte cd ON 1=1
    WHERE i.Invoice_Date >= cd.cutoff_date
)

SELECT c.Customer_Id, CONCAT(c.First_Name, ' ', c.Last_Name) AS customer_name
FROM Customer c
LEFT JOIN customers_active_recently ar ON c.Customer_Id = ar.Customer_Id
WHERE ar.Customer_Id IS NULL;

-- Subjective Question 
-- Q1 Recommend the three albums from the new record label that should be prioritised for advertising and promotion in the USA based on genre sales analysis.

WITH genre_sales AS (
    SELECT 
        g.name AS genre_name,
        al.title as album_name,
        SUM(il.unit_price * il.quantity) AS sales
    FROM invoice i
    JOIN customer c ON c.customer_id = i.customer_id
    JOIN invoice_line il ON il.invoice_id = i.invoice_id
    JOIN track t ON t.track_id = il.track_id
    JOIN genre g ON g.genre_id = t.genre_id
    join album al on al.album_id = t.album_id
    WHERE c.country = 'USA'
    GROUP BY g.name,al.title
),
rank_genre as (
SELECT 
    genre_name, 
    album_name,
    sales,
    row_number() OVER (partition by genre_name ORDER BY sales DESC) AS genre_rank
FROM genre_sales
)
select distinct genre_name, 
    album_name,
    sales 
    from rank_genre
    where genre_rank = 1 and   genre_name IN ('Rock', 'Alternative & Punk', 'Metal')
    order by sales desc;
    
SELECT 
        g.name AS genre_name,
        SUM(il.unit_price * il.quantity) AS sales
    FROM invoice i
    JOIN customer c ON c.customer_id = i.customer_id
    JOIN invoice_line il ON il.invoice_id = i.invoice_id
    JOIN track t ON t.track_id = il.track_id
    JOIN genre g ON g.genre_id = t.genre_id
    join album al on al.album_id = t.album_id
    WHERE c.country = 'USA'
    GROUP BY g.name
    order by sales desc;
    
-- Q2 Determine the top-selling genres in countries other than the USA and identify any commonalities or differences.
    
    WITH genre_sales AS (
    SELECT 
        c.country,
        g.name AS genre_name,
        SUM(il.unit_price * il.quantity) AS total_sales
    FROM invoice i
    JOIN customer c ON c.customer_id = i.customer_id
    JOIN invoice_line il ON il.invoice_id = i.invoice_id
    JOIN track t ON t.track_id = il.track_id
    JOIN genre g ON g.genre_id = t.genre_id
    WHERE c.country <> 'USA'
    GROUP BY c.country, g.name
),
ranked_genres AS (
    SELECT 
        country,
        genre_name,
        total_sales,
        RANK() OVER (PARTITION BY country ORDER BY total_sales DESC) AS genre_rank
    FROM genre_sales
)
SELECT * 
FROM ranked_genres
WHERE genre_rank = 1
ORDER BY country;

-- Q3 Customer Purchasing Behavior Analysis: How do the purchasing habits (frequency, basket size, spending amount) of long-term customers differ from those of new customers? What insights can these patterns provide about customer loyalty and retention strategies?


WITH customer_first_purchase AS (
    SELECT 
        customer_id,
        MIN(invoice_date) AS first_purchase_date,
        max(invoice_date) as last_purchase_date
    FROM invoice
    GROUP BY customer_id
),
customer_type AS (
    SELECT 
        c.customer_id,
        CASE 
            WHEN first_purchase_date >= DATE_SUB(last_purchase_date, INTERVAL 3 MONTH) THEN 'New'
            WHEN first_purchase_date < DATE_SUB(last_purchase_date, INTERVAL 12 MONTH) THEN 'Long-Term'
            ELSE 'Mid-Term'
        END AS customer_category
    FROM customer_first_purchase c
),
customer_behavior AS (
    SELECT 
        c.customer_id,
        ct.customer_category,
        COUNT(DISTINCT i.invoice_id) AS purchase_count,
        SUM(il.quantity) AS total_items,
        SUM(i.total) AS total_spent,
        AVG(i.total) AS avg_spent_per_order
    FROM customer c
    JOIN customer_type ct ON ct.customer_id = c.customer_id
    JOIN invoice i ON i.customer_id = c.customer_id
    JOIN invoice_line il ON il.invoice_id = i.invoice_id
    GROUP BY c.customer_id, ct.customer_category
)
SELECT 
    customer_category,
    COUNT(*) AS num_customers,
    ROUND(AVG(purchase_count), 2) AS avg_purchase_frequency,
    ROUND(AVG(total_items) / AVG(purchase_count), 2) AS avg_basket_size,
    ROUND(AVG(total_spent), 2) AS avg_total_spent,
    ROUND(AVG(avg_spent_per_order), 2) AS avg_spent_per_order
FROM customer_behavior
GROUP BY customer_category;

-- Q4 Product Affinity Analysis: Which music genres, artists, or albums are frequently purchased together by customers? How can this information guide product recommendations and cross-selling initiatives?

-- By Album
WITH invoice_album AS (
    SELECT 
        il.invoice_id,
        al.album_id,
        al.title AS album_title
    FROM invoice_line il
    JOIN track t ON t.track_id = il.track_id
    JOIN album al ON al.album_id = t.album_id
),
album_pairs AS (
    SELECT 
        a1.album_title AS album_1,
        a2.album_title AS album_2,
        COUNT(*) AS times_purchased_together
    FROM invoice_album a1
    JOIN invoice_album a2 
        ON a1.invoice_id = a2.invoice_id 
        AND a1.album_id < a2.album_id
    GROUP BY album_1, album_2
    HAVING COUNT(*) >= 10
    ORDER BY times_purchased_together DESC
)
SELECT * FROM album_pairs;

-- By Genre

WITH invoice_genre AS (
    SELECT 
        il.invoice_id,
        g.genre_id,
        g.name AS genre_name
    FROM invoice_line il
    JOIN track t ON t.track_id = il.track_id
    JOIN genre g ON g.genre_id = t.genre_id
    
),
genre_pairs AS (
    SELECT 
        g1.genre_name AS genre_1,
        g2.genre_name AS genre_2,
        COUNT(*) AS times_purchased_together
    FROM invoice_genre g1
    JOIN invoice_genre g2 
        ON g1.invoice_id = g2.invoice_id 
        AND g1.genre_id < g2.genre_id
    GROUP BY genre_1, genre_2
    HAVING COUNT(*) >= 150
    ORDER BY times_purchased_together DESC
)
SELECT * FROM genre_pairs;

-- By Artist
WITH invoice_artist AS (
    SELECT 
        il.invoice_id,
        ar.artist_id,
        ar.name  artist_name
    FROM invoice_line il
    JOIN track t ON t.track_id = il.track_id
    JOIN album al ON al.album_id = t.album_id
    join artist ar on ar.artist_id = al.artist_id
),
album_pairs AS (
    SELECT 
        a1.artist_name AS artist_1,
        a2.artist_name AS artist_2,
        COUNT(*) AS times_purchased_together
    FROM invoice_artist a1
    JOIN invoice_artist a2 
        ON a1.invoice_id = a2.invoice_id 
        AND a1.artist_id < a2.artist_id
    GROUP BY artist_1, artist_2
    HAVING COUNT(*) > 15
    ORDER BY times_purchased_together DESC
)
SELECT * FROM album_pairs;

-- Q5 Regional Market Analysis: Do customer purchasing behaviors and churn rates vary across different geographic regions or store locations? How might these correlate with local demographic or economic factors.

WITH last_invoice AS (
  SELECT MAX(invoice_date) AS last_date FROM invoice
),
cutoff AS (
  SELECT DATE_SUB(last_date, INTERVAL 3 MONTH) AS cutoff_date FROM last_invoice
),
active_customers AS (
  SELECT DISTINCT customer_id FROM invoice
  WHERE invoice_date >= (SELECT cutoff_date FROM cutoff)
)
SELECT 
    c.country,
    COUNT(c.customer_id) AS total_customers,
    COUNT(a.customer_id) AS active_customers,
    COUNT(c.customer_id) - COUNT(a.customer_id) AS churned_customers,
    ROUND((COUNT(c.customer_id) - COUNT(a.customer_id)) * 100.0 / COUNT(c.customer_id), 2) AS churn_rate_pct,
    SUM(total) AS total_revenue,
    AVG(total) AS avg_order_value,
    SUM(il.quantity) AS total_units_sold
FROM customer c
LEFT JOIN active_customers a ON c.customer_id = a.customer_id
JOIN invoice i ON c.customer_id = i.customer_id
JOIN invoice_line il ON il.invoice_id = i.invoice_id
JOIN track t ON t.track_id = il.track_id
GROUP BY c.country;

-- Q6 Customer Risk Profiling: Based on customer profiles (age, gender, location, purchase history), which customer segments are more likely to churn or pose a higher risk of reduced spending? What factors contribute to this risk?

WITH last_invoice AS (
  SELECT MAX(invoice_date) AS last_date FROM invoice
),
cutoff AS (
  SELECT DATE_SUB(last_date, INTERVAL 3 MONTH) AS cutoff_date FROM last_invoice
),
active_customers AS (
  SELECT DISTINCT customer_id FROM invoice
  WHERE invoice_date >= (SELECT cutoff_date FROM cutoff)
)
SELECT 
    c.country,
    COUNT(c.customer_id) AS total_customers,
    COUNT(a.customer_id) AS active_customers,
    COUNT(c.customer_id) - COUNT(a.customer_id) AS churned_customers,
    ROUND((COUNT(c.customer_id) - COUNT(a.customer_id)) * 100.0 / COUNT(c.customer_id), 2) AS churn_rate_pct
FROM customer c
LEFT JOIN active_customers a ON c.customer_id = a.customer_id
JOIN invoice i ON c.customer_id = i.customer_id
JOIN invoice_line il ON il.invoice_id = i.invoice_id
JOIN track t ON t.track_id = il.track_id
GROUP BY c.country;

-- Q8.If data on promotional campaigns (discounts, events, email marketing) is available, how could you measure their impact on customer acquisition, retention, and overall sales?

-- New customer trend
WITH first_purchases AS (
  SELECT 
    customer_id,
    MIN(invoice_date) AS first_purchase_date
  FROM invoice
  GROUP BY customer_id
)
SELECT 
    DATE_FORMAT(first_purchase_date, '%Y-%m') AS acquisition_month,
    COUNT(*) AS new_customers
FROM first_purchases
GROUP BY acquisition_month
ORDER BY acquisition_month;

-- revenue uplift
WITH monthly_revenue AS (
  SELECT 
    DATE_FORMAT(invoice_date, '%Y-%m') AS month,
    SUM(total) AS revenue
  FROM invoice
  WHERE invoice_date BETWEEN '2017-01-01' AND '2018-04-30'
  GROUP BY month
),
campaign_data AS (
  SELECT 
    c.month AS campaign_month,
    c.revenue AS campaign_revenue,
    b.month AS baseline_month,
    b.revenue AS baseline_revenue,
    (c.revenue - b.revenue) AS revenue_uplift,
    ROUND(100.0 * (c.revenue - b.revenue) / b.revenue, 2) AS uplift_percent
  FROM monthly_revenue c
  JOIN monthly_revenue b 
    ON (
      (c.month = '2017-11' AND b.month = '2017-10') OR
      (c.month = '2018-04' AND b.month = '2018-01')
    )
)
SELECT * FROM campaign_data;

-- Q10 How can you alter the "Albums" table to add a new column named "ReleaseYear" of type INTEGER to store the release year of each album?

ALTER TABLE album
ADD COLUMN ReleaseYear INTEGER;

select * from album;

-- Q11Chinook is interested in understanding the purchasing behavior of customers based on their geographical location. They want to know the average total amount spent by customers from each country, along with the number of customers and the average number of tracks purchased per customer. Write an SQL query to provide this information.

WITH customer_totals AS (
    SELECT 
        c.customer_id,
        c.Country,
        SUM(i.total) AS total_spent,
        COUNT(il.track_id) AS total_tracks
    FROM Customer c
    JOIN Invoice i ON c.Customer_Id = i.Customer_Id
    JOIN Invoice_Line il ON i.Invoice_Id = il.Invoice_Id
    GROUP BY c.Customer_Id, c.Country
),
country_summary AS (
    SELECT 
        Country,
        COUNT(*) AS number_of_customers,
        ROUND(AVG(total_spent), 2) AS avg_total_spent_per_customer,
        ROUND(AVG(total_tracks), 2) AS avg_tracks_per_customer
    FROM customer_totals
    GROUP BY Country
)

SELECT * FROM country_summary
ORDER BY avg_total_spent_per_customer DESC;
