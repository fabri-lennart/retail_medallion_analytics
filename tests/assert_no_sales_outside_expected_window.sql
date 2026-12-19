{# A row here means a date defect upstream, or a time-zone bug casting order_ts. #}
select sales_key, sales_date
from {{ ref("fct_sales") }}
where sales_date < date '{{ var("sales_start_date") }}' or sales_date > current_date
