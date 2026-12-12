drop table if exists stg_transactions;
create table stg_transactions as
with unique_trx as (
    -- get single record for exact duplicate records
    -- get latest version of the transaction having latest loaded date (loaded_at)
    select t.*
      from (select *, row_number() over (partition by transaction_id order by loaded_at desc) as version_rnk from raw_transactions) t
     where version_rnk = 1
)
select t.*,
       case when trim(t.amount_usd) GLOB '*[^0-9.]*'
            then 'INVALID_AMOUNT'
            when trim(t.type) not in ('SALE','REFUND')
            then 'INVALID_TRX_TYPE'
            when trim(t.merchant_id) = ''
            then 'MISSING_MERCHANT_ID'
            when trim(t.type) = 'REFUND' and trim(t.original_transaction_id) = ''
            then 'MISSING_ORIG_TRX_ID'
            when ot.merchant_id is not null and trim(t.merchant_id) <> trim(ot.merchant_id)
            then 'INVALID_MERCHANT_ON_REFUND_TRX'
        end as data_issues
  from unique_trx t
left join unique_trx ot on t.original_transaction_id = ot.transaction_id and ot.type = 'SALE' and t.type = 'REFUND';

insert into transactions_quarantined (transaction_id, merchant_id, type, transaction_date, loaded_at, amount_usd, status, original_transaction_id, quarantine_reason)
select transaction_id, merchant_id, type, transaction_date, loaded_at, amount_usd, status, original_transaction_id, data_issues
from stg_transactions where data_issues is not null;

insert into transactions (transaction_id, merchant_id, type, transaction_date, loaded_at, amount_usd, status, original_transaction_id)
select transaction_id, merchant_id, type, transaction_date, loaded_at, amount_usd, status, nullif(original_transaction_id, '')
from stg_transactions where data_issues is null;

