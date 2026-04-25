# 1. список клиентов с непрерывной историей за год, 
# то есть каждый месяц на регулярной основе без пропусков за указанный годовой период, 
# средний чек за период с 01.06.2015 по 01.06.2016, 
# средняя сумма покупок за месяц, 
# количество всех операций по клиенту за период;

select * from customers;
select * from transactions;

with continuous_clients as (
	select 
		id_client
        from(
			select distinct
				id_client,
                date_format(date_new, '%Y-%m') as ym
                from transactions)
                client_month
                group by id_client
                having count(*)=13)

select 
	t.id_client,
    avg(t.sum_payments) as avg_transaction_amount,
    sum(t.sum_payments) as total_amount,
    count(*) as total_transactions,
    sum(t.sum_payments) / 13 as avg_monthly_spend,
    avg(check_sum) as avg_check_amount,
    count(distinct id_check) as total_receipts

from ( select
		id_client,
        id_check,
        sum(sum_payments) as check_sum,
        sum(sum_payments) as sum_payments
        from transactions
        group by id_client, id_check
        ) t
        join continuous_clients c
        on t.id_client = c.id_client
        group by t.id_client;
        
        
# 2. информацию в разрезе месяцев:
# средняя сумма чека в месяц;

select 
	ym,
    avg(receipt) as avg_receipt
    from(
		select
        date_format(date_new, '%Y-%m') as ym,
        id_client,
        id_check,
        sum(sum_payments) as receipt
	from transactions
    group by ym, id_client, id_check
    order by ym)
     as receipts_by_month
     group by ym
     order by ym;
     
# среднее количество операций в месяц;

select 
	ym,
    avg(receipt) as avg_receipt,
    avg(ops_per_client) as avg_ops_per_client
    from
(select 
	date_format(date_new, '%Y-%m') as ym,
    id_client,
    id_check,
    sum(sum_payments) as receipt,
    count(*) over (partition by date_format(date_new, '%Y-%m'), id_client) as ops_per_client
    from transactions
    group by ym, id_check, id_client
    order by ym) as receipts_by_month
    group by ym
    order by ym
    ;
    
# среднее количество клиентов, которые совершали операции;

select 
	ym,
    avg(receipt) as avg_receipt,
    avg(ops_per_client) as avg_ops_per_client,
    count(distinct id_client) as avg_clinets_per_month
    from
(select 
	date_format(date_new, '%Y-%m') as ym,
    id_client,
    id_check,
    sum(sum_payments) as receipt,
    count(*) over (partition by date_format(date_new, '%Y-%m'), id_client) as ops_per_client
    from transactions
    group by ym, id_check, id_client
    order by ym) as receipts_by_month
    group by ym
    order by ym
    ;

# долю от общего количества операций за год и долю в месяц от общей суммы операций;

select 
	ym,
    avg(receipt) as avg_receipt,
    avg(ops_per_client) as avg_ops_per_client,
    count(distinct id_client) as avg_clinets_per_month,
	concat(round(sum(receipt) / sum(sum(receipt)) over () * 100,1),'%') as share_of_money_year,
    concat(round(count(*) / sum(count(*)) over() * 100,1),'%') as share_of_ops_year
    from
(select 
	date_format(date_new, '%Y-%m') as ym,
    id_client,
    id_check,
    sum(sum_payments) as receipt,
    count(*) over (partition by date_format(date_new, '%Y-%m'), id_client) as ops_per_client
    from transactions
    group by ym, id_check, id_client
    order by ym) as receipts_by_month
    group by ym
    order by ym
    ;
    
    # вывести % соотношение M/F/NA в каждом месяце с их долей затрат;
    
select
	r.ym,
    avg(r.receipt) as avg_receipt,
    avg(r.ops_per_client) as avg_ops_per_client,
    count(distinct r.id_client) as avg_client_per_month,
    
    concat(round(sum(r.receipt) / sum(sum(r.receipt)) over () * 100,1) , '%') as share_of_money_year,
    concat(round(count(*) / sum(count(*)) over() *100 ,1), '%') as share_of_ops_year,
    
	round(max(g.txn_f) / max(g.txn_total) * 100, 1) as pct_transaction_F,
    round(max(g.txn_m) / max(g.txn_total) * 100, 1) as pct_transaction_M,
    round(max(g.txn_na) / max(g.txn_total) * 100, 1) as pct_transaction_NA
    
    from(
		select
			date_format(t.date_new, '%Y-%m') as ym,
            t.id_client,
            t.id_check,
            sum(t.sum_payments) as receipt,
            count(*) over (partition by date_format(t.date_new, '%Y-%m'), t.id_client) as ops_per_client
		from transactions t
        group by date_format(t.date_new, '%Y-%m'), t.id_client, t.id_check
        order by ym) 
        as r
        
        left join(
        select
			date_format(t.date_new, '%Y-%m') as ym,
            
            sum(case when c.gender = 'F' then 1 else 0 end) as txn_f,
            sum(case when c.gender = 'M' then 1 else 0 end) as txn_m,
            sum(case when c.gender is null then 1 else 0 end) as txn_na,
            count(*) as txn_total,
            
            sum(case when c.gender = 'F' then 1 else 0 end) as money_f,
			sum(case when c.gender = 'M' then 1 else 0 end) as money_m,
            sum(case when c.gender is null then 1 else 0 end) as money_na,
            sum(t.sum_payments) as money_total
            
		from transactions t 
        left join customers c
			on t.id_client = c.id_client
		group by date_format(date_new, '%Y-%m')) as g
        on r.ym = g.ym
        
        group by r.ym
        
        order by r.ym;
        
# возрастные группы клиентов с шагом 10 лет и отдельно клиентов, у которых нет данной информации, 
# с параметрами сумма и количество операций за весь период, и поквартально - средние показатели и %.

with prepared_transactions as (
	select 
		t.id_check,
        t.sum_payments,
        
        concat(extract(year from t.date_new),'_Q', extract(quarter from t.date_new)) as quarter,
        
        case when c.age is null then 'unknown'
		else concat(floor(c.age /10) * 10 , '-', floor(c.age / 10) * 10 + 9 )
        end as age_group
        
	from transactions t
    join customers c
		on c.id_client = t.id_client),
        
	age_quarter_stats as (
        select
			age_group,
            quarter,
            count(*) as cnt,
            sum(sum_payments) as sum_amt
		from prepared_transactions
        group by age_group, quarter)
        
	select
		a.age_group,
		
        sum(a.sum_amt) as total_sum,
        sum(a.cnt) as total_cnt,
        sum(a.sum_amt) / 5 as avg_q_sum,
        sum(a.cnt) / 5 as avg_q_cnt,
        
        concat(round(sum(case when a.quarter = '2015_Q2' then a.sum_amt end) / (select sum(sum_amt) from age_quarter_stats where quarter = '2015_Q2')*100,1),'%') as pct_sum_2015_q2,
        
        concat(round(sum(case when a.quarter = '2015_Q3' then a.sum_amt end) / (select sum(sum_amt) from age_quarter_stats where quarter = '2015_Q3')*100,1),'%') as pct_sum_2015_q3,
        
        concat(round(sum(case when a.quarter = '2015_Q4' then a.sum_amt end) / (select sum(sum_amt) from age_quarter_stats where quarter = '2015_Q4')*100,1),'%') as pct_sum_2015_q4,
        
        concat(round(sum(case when a.quarter = '2016_Q1' then a.sum_amt end) / (select sum(sum_amt) from age_quarter_stats where quarter = '2016_Q1')*100,1),'%') as pct_sum_2016_q1,
        
        concat(round(sum(case when a.quarter = '2016_Q2' then a.sum_amt end) / (select sum(sum_amt) from age_quarter_stats where quarter = '2016_Q2')*100,1),'%') as pct_sum_2016_q2
        
	from age_quarter_stats a
    group by age_group
    order by age_group;