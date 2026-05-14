create database Customers_transactions;
update customers set Gender = null where Gender = '';
update customers set Age = null where Age = '';
SET SQL_SAFE_UPDATES = 0;

alter table	customers modify age INT NULL;

SELECT * FROM Transactions;

CREATE TABLE customers
(data_new DATE,
Id_check int,
ID_client int,
Count_products decimal(10,3),
Sum_payment decimal (10,2));

LOAD DATA INFILE "C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\TRANSACTIONS_final.csv"
INTO TABLE Transactions
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

SHOW VARIABLES LIKE 'secure_file_priv';

-- задания SQL
SELECT 
    t1.ID_client,
    
    -- Это общие данные за год (мы их берем из подзапроса t_year)
    ROUND(t_year.avg_check_year, 2) AS avg_check_year,
    ROUND(t_year.avg_month_amount, 2) AS avg_month_amount,
    t_year.total_operations_year,
    
    --  данные за каждый месяц
    DATE_FORMAT(t1.data_new, '%Y-%m') AS month_year,
    ROUND(SUM(t1.Sum_payment), 2) AS month_total_amount,
    ROUND(SUM(t1.Sum_payment) / COUNT(DISTINCT t1.Id_check), 2) AS month_avg_check,
    COUNT(DISTINCT t1.Id_check) AS month_operations_count

FROM transactions t1

-- Присоединяем таблицу, которую собираем прямо здесь, в скобках (это и есть подзапрос)
JOIN (
    SELECT 
        ID_client,
        SUM(Sum_payment) / COUNT(DISTINCT Id_check) AS avg_check_year,
        SUM(Sum_payment) / 12 AS avg_month_amount,
        COUNT(DISTINCT Id_check) AS total_operations_year
    FROM transactions
    WHERE data_new >= '2015-06-01' AND data_new < '2016-06-01'
    GROUP BY ID_client
    -- Просто считаем, чтобы уникальных месяцев было ровно 12
    HAVING COUNT(DISTINCT MONTH(data_new)) = 12
) AS t_year 
  ON t1.ID_client = t_year.ID_client

-- Снова фильтруем основную таблицу по датам
WHERE t1.data_new >= '2015-06-01' AND t1.data_new < '2016-06-01'

-- Группируем всё, чтобы вывести по клиентам и по месяцам
GROUP BY 
    t1.ID_client, 
    DATE_FORMAT(t1.data_new, '%Y-%m'),
    t_year.avg_check_year,
    t_year.avg_month_amount,
    t_year.total_operations_year

ORDER BY 
    t1.ID_client, 
    month_year;

-- 2 задания
-- а) средняя сумма чека в месяц;

WITH TargetClients AS (
    SELECT ID_client FROM transactions
    WHERE data_new >= '2015-06-01' AND data_new < '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(data_new, '%Y-%m')) = 12
)

SELECT 
    DATE_FORMAT(data_new, '%Y-%m') AS month_year,
    ROUND(SUM(Sum_payment) / COUNT(DISTINCT Id_check), 2) AS avg_check_monthly
FROM transactions
WHERE ID_client IN (SELECT ID_client FROM TargetClients)
  AND data_new >= '2015-06-01' AND data_new < '2016-06-01'
GROUP BY DATE_FORMAT(data_new, '%Y-%m')
ORDER BY month_year;

-- b) среднее количество операций в месяц;

WITH TargetClients AS (
    SELECT ID_client FROM transactions
    WHERE data_new >= '2015-06-01' AND data_new < '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(data_new, '%Y-%m')) = 12
)

SELECT 
    COUNT(DISTINCT Id_check) / 12 AS avg_operations_per_month
FROM transactions
WHERE ID_client IN (SELECT ID_client FROM TargetClients)
  AND data_new >= '2015-06-01' AND data_new < '2016-06-01';

-- c) среднее количество клиентов, которые совершали операции;

WITH TargetClients AS (
    SELECT ID_client FROM transactions
    WHERE data_new >= '2015-06-01' AND data_new < '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(data_new, '%Y-%m')) = 12
)

SELECT 
    COUNT(DISTINCT ID_client) AS active_clients_per_month
FROM TargetClients;

-- d) долю от общего количества операций за год и долю в месяц от общей суммы операций;

WITH TargetClients AS (
    SELECT ID_client FROM transactions
    WHERE data_new >= '2015-06-01' AND data_new < '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(data_new, '%Y-%m')) = 12
),
AnnualTotals AS (
    -- Считаем общую базу за год, чтобы было на что делить
    SELECT 
        COUNT(DISTINCT Id_check) AS total_ops,
        SUM(Sum_payment) AS total_sum
    FROM transactions
    WHERE ID_client IN (SELECT ID_client FROM TargetClients)
      AND data_new >= '2015-06-01' AND data_new < '2016-06-01'
)

SELECT 
    DATE_FORMAT(t.data_new, '%Y-%m') AS month_year,
    -- Доля чеков (кол-во в месяце / общее кол-во за год * 100)
    ROUND((COUNT(DISTINCT t.Id_check) / a.total_ops) * 100, 2) AS ops_share_pct,
    -- Доля суммы (сумма в месяце / общая сумма за год * 100)
    ROUND((SUM(t.Sum_payment) / a.total_sum) * 100, 2) AS sum_share_pct
FROM transactions t
CROSS JOIN AnnualTotals a
WHERE t.ID_client IN (SELECT ID_client FROM TargetClients)
  AND t.data_new >= '2015-06-01' AND t.data_new < '2016-06-01'
GROUP BY DATE_FORMAT(t.data_new, '%Y-%m'), a.total_ops, a.total_sum
ORDER BY month_year;

-- e) вывести % соотношение M/F/NA в каждом месяце с их долей затрат;
WITH TargetClients AS (
    SELECT ID_client FROM transactions
    WHERE data_new >= '2015-06-01' AND data_new < '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(data_new, '%Y-%m')) = 12
)

SELECT 
    DATE_FORMAT(t.data_new, '%Y-%m') AS month_year,
    c.Gender,
    
    -- Процент чеков этого пола от всех чеков в ЭТОМ месяце
    ROUND(COUNT(DISTINCT t.Id_check) / SUM(COUNT(DISTINCT t.Id_check)) OVER(PARTITION BY DATE_FORMAT(t.data_new, '%Y-%m')) * 100, 2) AS gender_ops_pct,
    
    -- Процент затрат этого пола от всех затрат в ЭТОМ месяце
    ROUND(SUM(t.Sum_payment) / SUM(SUM(t.Sum_payment)) OVER(PARTITION BY DATE_FORMAT(t.data_new, '%Y-%m')) * 100, 2) AS gender_spend_pct

FROM transactions t
JOIN customers c ON t.ID_client = c.Id_client
WHERE t.ID_client IN (SELECT ID_client FROM TargetClients)
  AND t.data_new >= '2015-06-01' AND t.data_new < '2016-06-01'
GROUP BY DATE_FORMAT(t.data_new, '%Y-%m'), c.Gender
ORDER BY month_year, c.Gender;




-- 3 задания

-- возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации, 
-- с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и % 

WITH TargetClients AS (
    SELECT ID_client FROM transactions
    WHERE data_new >= '2015-06-01' AND data_new < '2016-06-01'
    GROUP BY ID_client
    HAVING COUNT(DISTINCT DATE_FORMAT(data_new, '%Y-%m')) = 12
)

SELECT 
    -- Создаем возрастные группы с шагом 10 лет
    CASE 
        WHEN c.age IS NULL OR c.age = '' OR c.age = 0 THEN 'Не указан'
        WHEN c.age < 20 THEN '< 20'
        ELSE CONCAT(FLOOR(c.age / 10) * 10, '-', FLOOR(c.age / 10) * 10 + 9)
    END AS age_group,
    
    -- Общее количество операций за год
    COUNT(DISTINCT t.Id_check) AS total_operations,
    
    -- Общая сумма покупок за год
    ROUND(SUM(t.Sum_payment), 2) AS total_sum

FROM transactions t
LEFT JOIN customers c ON t.ID_client = c.Id_client
WHERE t.ID_client IN (SELECT ID_client FROM TargetClients)
  AND t.data_new >= '2015-06-01' AND t.data_new < '2016-06-01'
GROUP BY age_group
ORDER BY age_group;