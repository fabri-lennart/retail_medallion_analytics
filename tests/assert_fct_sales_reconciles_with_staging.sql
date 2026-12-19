{# Roll staging up to the mart's grain independently; units and revenue must agree. #}
with
    from_staging as (
        select
            orders.store_id,
            lines.product_id,
            orders.order_date as sales_date,
            sum(
                case
                    when orders.order_status = 'completed' and not lines.is_returned
                    then lines.quantity
                    else 0
                end
            ) as units_sold,
            sum(
                case
                    when orders.order_status = 'completed' and not lines.is_returned
                    then round(lines.quantity * lines.unit_price_amount - lines.discount_amount, 2)
                    else 0
                end
            ) as revenue_amount
        from {{ ref("stg_pos__sales_lines") }} as lines
        inner join {{ ref("stg_pos__sales") }} as orders on lines.order_id = orders.order_id
        group by orders.store_id, lines.product_id, orders.order_date
    ),

    from_mart as (
        select store_id, product_id, sales_date, units_sold, revenue_amount
        from {{ ref("fct_sales") }}
    )

select
    coalesce(from_mart.store_id, from_staging.store_id) as store_id,
    coalesce(from_mart.product_id, from_staging.product_id) as product_id,
    coalesce(from_mart.sales_date, from_staging.sales_date) as sales_date,
    from_staging.units_sold as expected_units_sold,
    from_mart.units_sold as actual_units_sold,
    from_staging.revenue_amount as expected_revenue_amount,
    from_mart.revenue_amount as actual_revenue_amount
from from_mart
full outer join
    from_staging
    on from_mart.store_id = from_staging.store_id
    and from_mart.product_id = from_staging.product_id
    and from_mart.sales_date = from_staging.sales_date
where
    from_mart.store_id is null
    or from_staging.store_id is null
    or from_mart.units_sold != from_staging.units_sold
    or abs(from_mart.revenue_amount - from_staging.revenue_amount) > 0.01
