{{ config(materialized='table') }}

with base as (
  select
    income_date,
    description,
    receiver,
    company_paying,
    amount,
    dollar_cotation,
    intermediate_bank,
    arquivo_origem
  from {{ ref('stg_income') }}
)

select
  income_date,
  description,
  receiver,
  company_paying,
  intermediate_bank,
  arquivo_origem,
  amount as original_amount,
  dollar_cotation,
  case
    when dollar_cotation is not null and dollar_cotation > 0 then 'USD'
    else 'BRL'
  end as currency,
  case
    when dollar_cotation is not null and dollar_cotation > 0
      then round((amount * dollar_cotation)::numeric, 2)
    else round(amount::numeric, 2)
  end as amount_brl
from base