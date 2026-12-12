drop table if exists stg_screening_results;

create table stg_screening_results as
select *,
       case when not exists (select 1 from merchants m where m.merchant_id = scr.merchant_id)
            then 'UNKNOWN_MERCHANT'
            when result not in ('CLEAR','POSSIBLE_MATCH','CONFIRMED_MATCH') then 'INVALID_SCREENING_RESULT'
        end as data_issues
  from raw_screening_results scr;

insert into screening_results_quarantined (screening_id, merchant_id, result, checked_at, quarantine_reason)
select screening_id, merchant_id, result, checked_at, data_issues
from stg_screening_results where data_issues is not null;

insert into screening_results (screening_id, merchant_id, result, checked_at)
select screening_id, merchant_id, result, checked_at
from stg_screening_results where data_issues is null;
