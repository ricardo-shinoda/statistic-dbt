{{ config(materialized='table') }}

with flows as (
    select
        month_date,
        person,
        flow_type,
        amount_brl
    from {{ ref('fct_savings_flows') }}
    where month_date is not null
),

monthly_income as (
    select
        month_date,
        sum(amount_brl) as family_income_brl
    from flows
    where flow_type = 'receita'
    group by 1
),

people as (
    select distinct person
    from flows
    where flow_type = 'investimento'
),

months as (
    select distinct month_date
    from flows
),

monthly_investments as (
    select
        m.month_date,
        p.person,
        coalesce(sum(f.amount_brl), 0) as net_investment_brl
    from months m
    cross join people p
    left join flows f
        on f.month_date = m.month_date
       and f.person = p.person
       and f.flow_type = 'investimento'
    group by 1, 2
),

enriched as (
    select
        inv.month_date,
        inv.person,
        inv.net_investment_brl,
        coalesce(inc.family_income_brl, 0) as family_income_brl,

        sum(inv.net_investment_brl) over (
            partition by inv.person
            order by inv.month_date
            rows between 2 preceding and current row
        ) as rolling_3m_investment_brl,

        sum(coalesce(inc.family_income_brl, 0)) over (
            partition by inv.person
            order by inv.month_date
            rows between 2 preceding and current row
        ) as rolling_3m_income_brl,

        sum(inv.net_investment_brl) over (
            partition by inv.person, date_trunc('year', inv.month_date)
            order by inv.month_date
            rows between unbounded preceding and current row
        ) as ytd_investment_brl,

        sum(coalesce(inc.family_income_brl, 0)) over (
            partition by inv.person, date_trunc('year', inv.month_date)
            order by inv.month_date
            rows between unbounded preceding and current row
        ) as ytd_income_brl
    from monthly_investments inv
    left join monthly_income inc
        on inv.month_date = inc.month_date
)

select
    month_date,
    person,
    net_investment_brl,
    family_income_brl,
    rolling_3m_investment_brl,
    ytd_investment_brl,
    round(
        (rolling_3m_investment_brl / nullif(rolling_3m_income_brl, 0))::numeric,
        4
    ) as pct_investment_rolling_3m,
    round(
        (ytd_investment_brl / nullif(ytd_income_brl, 0))::numeric,
        4
    ) as pct_investment_ytd
from enriched
order by month_date desc, person