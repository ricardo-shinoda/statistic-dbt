{{ config(materialized='table') }}

with monthly_income as (
    select
        date_trunc('month', income_date)::date as month_date,
        sum(amount_brl) as total_income_brl
    from {{ ref('fct_income') }}
    where income_date is not null
    group by 1
),

monthly_expenses as (
    select
        date_trunc('month', purchased_at)::date as month_date,
        sum(abs(amount_brl)) as total_expense_brl
    from {{ ref('fct_unified_payments') }}
    where purchased_at is not null
      and coalesce(is_internal_transfer, false) = false
    group by 1
),

calendar_months as (
    select distinct month_date from monthly_income
    union
    select distinct month_date from monthly_expenses
)

select
    m.month_date,
    coalesce(i.total_income_brl, 0) as total_income_brl,
    coalesce(e.total_expense_brl, 0) as total_expense_brl,
    coalesce(i.total_income_brl, 0) - coalesce(e.total_expense_brl, 0) as net_savings_brl,
    round(
        (
            (coalesce(i.total_income_brl, 0) - coalesce(e.total_expense_brl, 0))
            / nullif(i.total_income_brl, 0)
        )::numeric,
        4
    ) as savings_rate_pct
from calendar_months m
left join monthly_income i
    on m.month_date = i.month_date
left join monthly_expenses e
    on m.month_date = e.month_date
where m.month_date <= date_trunc('month', current_date)::date
order by m.month_date desc