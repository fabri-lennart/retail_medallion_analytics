with
    sales_lines as (select * from {{ ref("int_sales_lines_enriched") }}),

    recognised as (
        select * from sales_lines where is_revenue_recognised and customer_id is not null
    ),

    as_of as (select max(order_date) as as_of_date from recognised),

    aggregated as (
        select
            customer_id,
            count(distinct order_id) as order_count,
            min(order_date) as first_order_date,
            max(order_date) as most_recent_order_date,
            sum(recognised_quantity) as lifetime_units,
            round(sum(recognised_net_amount), 2) as lifetime_revenue_amount,
            round(sum(recognised_net_amount - recognised_cost_amount), 2) as lifetime_margin_amount
        from recognised
        group by customer_id
    ),

    final as (
        select
            aggregated.customer_id,
            aggregated.order_count,
            aggregated.first_order_date,
            aggregated.most_recent_order_date,
            aggregated.lifetime_units,
            aggregated.lifetime_revenue_amount,
            aggregated.lifetime_margin_amount,
            round(
                aggregated.lifetime_revenue_amount / nullif(aggregated.order_count, 0), 2
            ) as average_order_value_amount,
            {{ dbt.datediff("aggregated.most_recent_order_date", "as_of.as_of_date", "day") }}
            as days_since_last_order,
            as_of.as_of_date
        from aggregated
        cross join as_of
    )

select *
from final
