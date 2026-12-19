with
    latest_snapshot as (

        select snapshot_date, store_id, product_id, quantity_on_hand, reorder_point
        from {{ ref("int_inventory_snapshots_ranked") }}
        where recency_rank = 1
    ),

    as_of as (select max(snapshot_date) as as_of_date from latest_snapshot),

    trailing_sales as (
        select
            sales_lines.store_id,
            sales_lines.product_id,
            sum(sales_lines.recognised_quantity) as units_sold_28d
        from {{ ref("int_sales_lines_enriched") }} as sales_lines
        cross join as_of
        where
            sales_lines.order_date <= as_of.as_of_date
            and sales_lines.order_date > {{ dbt.dateadd("day", -28, "as_of.as_of_date") }}
        group by sales_lines.store_id, sales_lines.product_id
    ),

    joined as (
        select
            latest_snapshot.snapshot_date,
            latest_snapshot.store_id,
            latest_snapshot.product_id,
            latest_snapshot.quantity_on_hand,
            latest_snapshot.reorder_point,
            coalesce(trailing_sales.units_sold_28d, 0) as units_sold_28d
        from latest_snapshot
        left join
            trailing_sales
            on latest_snapshot.store_id = trailing_sales.store_id
            and latest_snapshot.product_id = trailing_sales.product_id
    ),

    final as (
        select
            {{ dbt_utils.generate_surrogate_key(["store_id", "product_id"]) }}
            as inventory_position_key,
            snapshot_date,
            store_id,
            product_id,
            quantity_on_hand,
            reorder_point,
            units_sold_28d,
            round(units_sold_28d / 28.0, 3) as average_daily_units_sold,
            round(quantity_on_hand / nullif(units_sold_28d / 28.0, 0), 1) as days_of_cover,
            (quantity_on_hand <= reorder_point) as is_below_reorder_point,
            case
                when quantity_on_hand = 0
                then 'out_of_stock'
                when quantity_on_hand <= reorder_point
                then 'reorder_now'
                when units_sold_28d > 0 and quantity_on_hand / (units_sold_28d / 28.0) < 14
                then 'low_cover'
                else 'healthy'
            end as stock_status
        from joined
    )

select *
from final
