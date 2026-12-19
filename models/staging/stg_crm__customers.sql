-- depends_on: {{ ref('crm_customers') }}
with
    source as (select * from {{ source("crm", "customers") }}),

    renamed as (
        select
            customer_id,
            trim(first_name) as first_name,
            trim(last_name) as last_name,
            lower(trim(email)) as email,
            signup_date,
            lower(trim(loyalty_tier)) as loyalty_tier,
            birth_date,
            trim(city) as city,
            upper(trim(country_code)) as country_code
        from source
    )

select *
from renamed
