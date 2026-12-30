{{ config(materialized='view') }}

with source_data as (
    select
        upper(trim(ticker)) as ticker,
        cast(current_price as numeric) as current_price,
        updated_at,
        row_number() over (
            partition by upper(trim(ticker))
            order by updated_at desc nulls last
        ) as rn
    from {{ source('postgres_raw', 'current_prices') }}
)

select
    ticker,
    current_price,
    updated_at
from source_data
where rn = 1