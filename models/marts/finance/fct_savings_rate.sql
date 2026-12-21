{{ config(materialized='table') }}

with monthly_income as (
  select
    date_trunc('month', income_date)::date as month_date,
    sum(amount_brl) as total_income
  from {{ ref('fct_income') }}
  where lower(trim(receiver)) = 'ricardo'
  group by 1
),

monthly_investments as (
  select
    date_trunc('month', traded_at)::date as month_date,
    sum(abs(total_amount)) as total_invested
  from {{ ref('stg_investments') }}
  where lower(trim(investor)) = 'ricardo'
    and lower(trim(transaction_type)) = 'compra'
  group by 1
),

monthly as (
  select
    coalesce(i.month_date, v.month_date) as month_date,
    coalesce(i.total_income, 0) as total_income,
    coalesce(v.total_invested, 0) as total_invested,
    case
      when coalesce(i.total_income, 0) > 0
        then round((coalesce(v.total_invested, 0) / i.total_income * 100)::numeric, 2)
    end as investment_percent
  from monthly_income i
  full outer join monthly_investments v
    on i.month_date = v.month_date
)

select
  month_date,
  total_income,
  total_invested,
  investment_percent
from monthly

union all

-- Linha de total geral: tudo que recebeu vs tudo que investiu
select
  null::date as month_date,
  sum(total_income) as total_income,
  sum(total_invested) as total_invested,
  round((sum(total_invested) / nullif(sum(total_income), 0) * 100)::numeric, 2) as investment_percent
from monthly

order by month_date desc nulls last
