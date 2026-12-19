with
    customers as (select * from {{ ref("stg_crm__customers") }}),

    order_history as (select * from {{ ref("int_customer_orders_aggregated") }}),

    joined as (
        select
            customers.customer_id,
            customers.first_name,
            customers.last_name,
            customers.first_name || ' ' || customers.last_name as full_name,
            customers.email,
            customers.signup_date,
            customers.loyalty_tier,
            customers.birth_date,
            customers.city,
            customers.country_code,
            order_history.first_order_date,
            order_history.most_recent_order_date,
            coalesce(order_history.order_count, 0) as order_count,
            coalesce(order_history.lifetime_units, 0) as lifetime_units,
            coalesce(order_history.lifetime_revenue_amount, 0) as lifetime_revenue_amount,
            coalesce(order_history.lifetime_margin_amount, 0) as lifetime_margin_amount,
            order_history.average_order_value_amount,
            order_history.days_since_last_order
        from customers
        left join order_history on customers.customer_id = order_history.customer_id
    ),

    final as (
        select
            *,
            case
                when order_count = 0
                then 'never_ordered'
                when days_since_last_order <= 90
                then 'active'
                when days_since_last_order <= 180
                then 'cooling'
                else 'lapsed'
            end as customer_status
        from joined
    )

select *
from final
