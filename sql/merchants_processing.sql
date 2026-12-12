drop table if exists stg_merchants;
create table stg_merchants as
select *,
       case when trim(risk_level) not in ('LOW', 'MEDIUM', 'HIGH') then 'INVALID_RISK_LEVEL'
            when trim(valid_to) <> '' and valid_to < valid_from then 'INVALID_RISK_PERIOD'
        end as data_issues
from raw_merchants;

insert into merchants_quarantined (merchant_id, merchant_name, risk_level, valid_from, valid_to, quarantine_reason)
select merchant_id, merchant_name, risk_level, valid_from, valid_to, data_issues
from stg_merchants where data_issues is not null;

insert into merchants (merchant_id, merchant_name, risk_level, valid_from, valid_to)
select merchant_id, merchant_name, risk_level, valid_from, nullif(valid_to, '')
from stg_merchants where data_issues is null;
