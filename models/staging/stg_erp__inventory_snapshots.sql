-- depends_on: {{ ref('erp_inventory_snapshots') }}
with
    source as (select * from {{ source("erp", "inventory_snapshots") }}),

    renamed as (
        select snapshot_date, store_id, product_id, quantity_on_hand, reorder_point from source
    )

select *
from renamed
