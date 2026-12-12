drop view if exists reporting_date;
create view reporting_date as
select max(substr(loaded_at, 1, 10)) as report_as_of_date from transactions;

drop table if exists merchant_summary;
create table merchant_summary as
with merchant_risk_totals as (
    select m.merchant_id,
           m.merchant_name,
           m.risk_level,
           sum(case when type = 'SALE' and status = 'COMPLETED'
                    then amount_usd else 0 end) as completed_sales_usd,
           sum(case when type = 'REFUND' and status = 'COMPLETED'
                    then amount_usd else 0 end) as completed_refund_usd,
           sum(case when type = 'REFUND' and status = 'PENDING'
                    then amount_usd else 0 end) as pending_refund_usd,
           sum(case when type = 'SALE' and status = 'COMPLETED'
                    then 1 else 0 end) as completed_sales_count,
           sum(case when type = 'REFUND' and status = 'COMPLETED'
                    then 1 else 0 end) as completed_refund_count,
           sum(case when type = 'REFUND' and status = 'PENDING'
                    then 1 else 0 end) as pending_refund_count
      from merchants m
 left join transactions t
        on t.merchant_id = m.merchant_id and (t.transaction_date >= m.valid_from and (m.valid_to is null or t.transaction_date <= m.valid_to))
     group by m.merchant_id,
              m.merchant_name,
              m.risk_level
),
merchant_latest_screening as (
    select merchant_id, result, checked_at
    from (
        select s.*,
               row_number() over (partition by merchant_id order by checked_at desc) as rnk
          from screening_results s
    cross join reporting_date r
         where substr(s.checked_at, 1, 10) <= r.report_as_of_date
    ) where rnk = 1
)
select mt.merchant_id,
       mt.merchant_name,
       coalesce(mt.completed_sales_usd, 0) as completed_sales_usd,
       coalesce(mt.completed_refund_usd, 0) as completed_refund_usd,
       coalesce(mt.pending_refund_usd, 0) as pending_refund_usd,
       coalesce(mt.completed_sales_count, 0) as completed_sales_count,
       coalesce(mt.completed_refund_count, 0) as completed_refund_count,
       coalesce(mt.pending_refund_count, 0) as pending_refund_count,
       case when coalesce(mt.completed_sales_usd, 0) > 0
            then round(100 * coalesce(mt.completed_refund_usd, 0) / mt.completed_sales_usd, 2)
        end as refund_percentage,
       coalesce(mt.risk_level, 'UNKNOWN') as relevant_risk_level,
       coalesce(s.result, 'UNKNOWN') as latest_screening_result,
       s.checked_at AS latest_screening_date
  from merchant_risk_totals mt
left join merchant_latest_screening s on s.merchant_id = mt.merchant_id;
