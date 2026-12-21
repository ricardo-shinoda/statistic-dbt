{{ config(materialized='table') }}

-- Uma linha por mês, pessoa e fluxo.
-- Todos os ativos (dólar, renda fixa, variável) entram líquidos no mês (compra menos venda).
-- Receita é consolidada por mês e pessoa a partir de fct_income.

with income as (
  select
    date_trunc('month', income_date)::date as month_date,
    coalesce(nullif(lower(trim(receiver)), ''), 'nao informado') as person,
    'receita' as flow_type,
    'renda' as category,
    null::text as ticker,
    sum(amount_brl) as amount_brl
  from {{ ref('fct_income') }}
  where income_date is not null
  group by 1, 2
),

investments as (
  select
    date_trunc('month', traded_at)::date as month_date,
    coalesce(nullif(lower(trim(investor)), ''), 'nao informado') as person,
    'investimento' as flow_type,
    case
      when upper(trim(ticker)) in ('DOLAR', 'DÓLAR', 'USD', 'USDBRL=X') then 'dolar'
      else 'outros'
    end as category,
    upper(trim(ticker)) as ticker,
    sum(
      case
        when lower(trim(transaction_type)) = 'venda' then -abs(total_amount)
        else abs(total_amount)
      end
    ) as amount_brl
  from {{ ref('stg_investments') }}
  where traded_at is not null
    and lower(trim(transaction_type)) in ('compra', 'venda')
  group by 1, 2, 4, 5
)

select * from income
union all
select * from investments