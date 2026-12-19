-- depends_on: {{ ref('pos_sales_lines') }}
with
    source as (select * from {{ source("pos", "sales_lines") }}),

    renamed as (
        select
            order_line_id,
            order_id,
            product_id,
            quantity,
            unit_price_amount,
            discount_amount,
            tax_amount,
            coalesce(is_returned, false) as is_returned
        from source
    )

select *
from renamed
