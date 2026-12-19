-- depends_on: {{ ref('pos_sales') }}
with
    source as (select * from {{ source("pos", "sales") }}),

    renamed as (
        select
            order_id,
            store_id,
            nullif(trim(customer_id), '') as customer_id,
            cast(order_ts as date) as order_date,
            order_ts as ordered_at,
            lower(trim(channel)) as channel,
            lower(trim(payment_method)) as payment_method,
            lower(trim(order_status)) as order_status,
            upper(trim(currency_code)) as currency_code
        from source
    )

select *
from renamed
where order_date >= date '{{ var("sales_start_date") }}'
