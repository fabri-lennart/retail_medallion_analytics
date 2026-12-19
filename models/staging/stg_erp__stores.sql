-- depends_on: {{ ref('erp_stores') }}
with
    source as (select * from {{ source("erp", "stores") }}),

    renamed as (
        select
            store_id,
            trim(store_name) as store_name,
            trim(region) as region,
            trim(city) as city,
            upper(trim(country_code)) as country_code,
            lower(trim(store_type)) as store_type,
            opened_date
        from source
    )

select *
from renamed
