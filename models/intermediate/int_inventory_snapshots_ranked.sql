with
    snapshots as (select * from {{ ref("stg_erp__inventory_snapshots") }}),

    ranked as (
        select
            snapshot_date,
            store_id,
            product_id,
            quantity_on_hand,
            reorder_point,
            row_number() over (
                partition by store_id, product_id order by snapshot_date desc
            ) as recency_rank
        from snapshots
    )

select *
from ranked
