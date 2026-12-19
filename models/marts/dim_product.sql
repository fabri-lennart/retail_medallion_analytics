with
    products as (select * from {{ ref("stg_erp__products") }}),

    final as (
        select
            product_id,
            product_name,
            category,
            subcategory,
            brand,
            unit_cost_amount,
            list_price_amount,
            round(
                (list_price_amount - unit_cost_amount) / nullif(list_price_amount, 0) * 100, 2
            ) as list_margin_pct,
            case
                when list_price_amount < 25
                then 'value'
                when list_price_amount < 100
                then 'mid'
                else 'premium'
            end as price_band,
            is_active
        from products
    )

select *
from final
