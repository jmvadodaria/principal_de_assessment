-- Bronze layer tables to capure "as-is" data
drop table if exists raw_transactions;
create table raw_transactions (
    transaction_id text,
    merchant_id text,
    type text,
    transaction_date text,
    loaded_at text,
    amount_usd text,
    status text,
    original_transaction_id text
);
drop table if exists raw_merchants;
create table raw_merchants (
    merchant_id text,
    merchant_name text,
    risk_level text,
    valid_from text,
    valid_to text
);
drop table if exists raw_screening_results;
create table raw_screening_results (
    screening_id text,
    merchant_id text,
    result text,
    checked_at text
);

-- Silver layer tables with clean data
drop table if exists transactions;
create table transactions (
    transaction_id text primary key,
    merchant_id text not null,
    type text not null check(type in ('SALE','REFUND')),
    transaction_date text not null,
    loaded_at text not null,
    amount_usd float not null check(amount_usd > 0),
    status text not null,
    original_transaction_id text
);
drop table if exists merchants;
create table merchants (
    merchant_id text not null,
    merchant_name text not null,
    risk_level text not null check(risk_level in ('LOW','MEDIUM','HIGH')),
    valid_from text not null,
    valid_to text,
    primary key (merchant_id, valid_from)
);
drop table if exists screening_results;
create table screening_results (
    screening_id text primary key,
    merchant_id text not null,
    result text not null check(result in ('CLEAR','POSSIBLE_MATCH','CONFIRMED_MATCH')),
    checked_at text not null
);

-- Audit tables to hold quarantined records for audit purpose
drop table if exists transactions_quarantined;
create table transactions_quarantined (
    transaction_id text,
    merchant_id text,
    type text,
    transaction_date text,
    loaded_at text,
    amount_usd integer,
    status text,
    original_transaction_id text,
    quarantine_reason text not null
);
drop table if exists merchants_quarantined;
create table merchants_quarantined (
    merchant_id text,
    merchant_name text,
    risk_level text,
    valid_from text,
    valid_to text,
    quarantine_reason text not null
);
drop table if exists screening_results_quarantined;
create table screening_results_quarantined (
    screening_id text,
    merchant_id text,
    result text,
    checked_at text,
    quarantine_reason text not null
);

