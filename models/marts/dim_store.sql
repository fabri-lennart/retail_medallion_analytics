with
    stores as (select * from {{ ref("stg_erp__stores") }}),

    final as (
        select
            store_id,
            store_name,
            region,
            city,
            country_code,
            store_type,
            opened_date,
            (store_type = 'flagship') as is_flagship
        from stores
    )

select *
from final
