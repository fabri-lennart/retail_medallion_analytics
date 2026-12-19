with
    orders as (select * from {{ ref("stg_pos__sales") }}),

    order_lines as (select * from {{ ref("stg_pos__sales_lines") }}),

    products as (select * from {{ ref("stg_erp__products") }}),

    joined as (
        select
            order_lines.order_line_id,
            order_lines.order_id,
            orders.store_id,
            orders.customer_id,
            orders.order_date,
            orders.ordered_at,
            orders.channel,
            orders.payment_method,
            orders.order_status,
            orders.currency_code,
            order_lines.product_id,
            products.category,
            products.subcategory,
            products.brand,
            order_lines.quantity,
            order_lines.unit_price_amount,
            order_lines.discount_amount,
            order_lines.tax_amount,
            order_lines.is_returned,
            products.unit_cost_amount
        from order_lines
        inner join orders on order_lines.order_id = orders.order_id
        inner join products on order_lines.product_id = products.product_id
    ),

    with_amounts as (
        select
            *,
            round(quantity * unit_price_amount, 2) as gross_amount,
            round(quantity * unit_price_amount - discount_amount, 2) as net_amount,
            round(quantity * unit_cost_amount, 2) as cost_amount,
            (order_status = 'completed' and not is_returned) as is_revenue_recognised
        from joined
    ),

    final as (
        select
            order_line_id,
            order_id,
            store_id,
            customer_id,
            order_date,
            ordered_at,
            channel,
            payment_method,
            order_status,
            currency_code,
            product_id,
            category,
            subcategory,
            brand,
            quantity,
            unit_price_amount,
            discount_amount,
            tax_amount,
            is_returned,
            is_revenue_recognised,
            gross_amount,
            net_amount,
            cost_amount,
            round(net_amount - cost_amount, 2) as gross_margin_amount,
            case when is_revenue_recognised then quantity else 0 end as recognised_quantity,
            case
                when is_revenue_recognised then gross_amount else 0
            end as recognised_gross_amount,
            case
                when is_revenue_recognised then discount_amount else 0
            end as recognised_discount_amount,
            case when is_revenue_recognised then net_amount else 0 end as recognised_net_amount,
            case when is_revenue_recognised then cost_amount else 0 end as recognised_cost_amount
        from with_amounts
    )

select *
from final
