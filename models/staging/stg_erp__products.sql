-- depends_on: {{ ref('erp_products') }}
with
    source as (select * from {{ source("erp", "products") }}),

    renamed as (
        select
            product_id,
            trim(product_name) as product_name,
            lower(trim(category)) as category,
            lower(trim(subcategory)) as subcategory,
            trim(brand) as brand,
            unit_cost_amount,
            list_price_amount,
            coalesce(is_active, false) as is_active
        from source
    )

select *
from renamed
