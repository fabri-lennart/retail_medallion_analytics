{{
    config(
        materialized="incremental",
        unique_key="sales_key",
        incremental_strategy="merge" if target.type == "bigquery" else "delete+insert",
        partition_by=(
            {"field": "sales_date", "data_type": "date", "granularity": "day"}
            if target.type == "bigquery"
            else none
        ),
        cluster_by=["store_id", "product_id"] if target.type == "bigquery" else none,
        on_schema_change="sync_all_columns",
    )
}}

with
    sales_lines as (

        select *
        from {{ ref("int_sales_lines_enriched") }}

        {# Three-day look-back so late-arriving lines are not lost. #}
        {% if is_incremental() %}
            where
                order_date >= (
                    select
                        coalesce(
                            {{ dbt.dateadd("day", -3, "max(sales_date)") }}, date '1900-01-01'
                        )
                    from {{ this }}
                )
        {% endif %}
    ),

    aggregated as (
        select
            store_id,
            product_id,
            order_date as sales_date,
            count(distinct order_id) as order_count,
            count(*) as order_line_count,
            sum(recognised_quantity) as units_sold,
            round(sum(recognised_gross_amount), 2) as gross_revenue_amount,
            round(sum(recognised_discount_amount), 2) as discount_amount,
            round(sum(recognised_net_amount), 2) as revenue_amount,
            round(sum(recognised_cost_amount), 2) as cost_amount,
            sum(case when is_returned then quantity else 0 end) as returned_units,
            round(sum(case when is_returned then net_amount else 0 end), 2) as returned_amount,
            sum(case when order_status = 'cancelled' then quantity else 0 end) as cancelled_units
        from sales_lines
        group by store_id, product_id, order_date
    ),

    final as (
        select
            {{ dbt_utils.generate_surrogate_key(["store_id", "product_id", "sales_date"]) }}
            as sales_key,
            store_id,
            product_id,
            sales_date,
            order_count,
            order_line_count,
            units_sold,
            gross_revenue_amount,
            discount_amount,
            revenue_amount,
            cost_amount,
            round(revenue_amount - cost_amount, 2) as gross_margin_amount,
            round(
                (revenue_amount - cost_amount) / nullif(revenue_amount, 0) * 100, 2
            ) as gross_margin_pct,
            returned_units,
            returned_amount,
            cancelled_units
        from aggregated
    )

select *
from final
