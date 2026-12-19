{# Every fct_sales key must resolve in its dimension, or a mart skipped one. #}
select fct_sales.sales_key, fct_sales.store_id, fct_sales.product_id
from {{ ref("fct_sales") }} as fct_sales
left join {{ ref("dim_product") }} as dim_product on fct_sales.product_id = dim_product.product_id
left join {{ ref("dim_store") }} as dim_store on fct_sales.store_id = dim_store.store_id
where dim_product.product_id is null or dim_store.store_id is null
