{{ config(materialized='table') }}

with monthly_income as (
  select
    month_date,
    sum(amount_brl) as total_income
  from {{ ref('fct_savings_flows') }}
  where flow_type = 'receita'
  group by 1
),

investor_investments as (
  select
    month_date,
    person,
    sum(amount_brl) as invested_amount
  from {{ ref('fct_savings_flows') }}
  where flow_type = 'investimento'
  group by 1, 2
),

investors as (
  select distinct person
  from investor_investments
),

grid as (
  select
    i.month_date,
    p.person,
    coalesce(i.total_income, 0) as total_income,
    coalesce(v.invested_amount, 0) as invested_amount
  from monthly_income i
  cross join investors p
  left join investor_investments v
    on v.month_date = i.month_date
   and v.person = p.person
)

select
  month_date,
  person,
  total_income,
  invested_amount,
  invested_amount / nullif(total_income, 0) as pct_of_total_income
from grid