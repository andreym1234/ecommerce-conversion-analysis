select
    count(*) as total_rows,
    count(distinct cohort_date) as total_cohorts,
    count(distinct day_number) as total_days
from analytics.cohort_retention;


select
    cohort_date,
    day_number,
    count(*)
from analytics.cohort_retention
group by cohort_date, day_number
having count(*) > 1;


select count(*) as invalid_d0
from analytics.cohort_retention
where day_number = 0
    and (
        returned_users is distinct from cohort_size
        or rolling_users is distinct from cohort_size
        or (
            cohort_date + 14 <= date '2019-11-30'
            and rolling_users_14 is distinct from cohort_size
        )
    );


select
    count(*) filter (
        where cohort_size <= 0
    ) as invalid_cohort_size,

    count(*) filter (
        where returned_users not between 0 and cohort_size
    ) as invalid_classic,

    count(*) filter (
        where rolling_users not between 0 and cohort_size
    ) as invalid_rolling,

    count(*) filter (
        where rolling_users_14 not between 0 and cohort_size
    ) as invalid_bounded,

    count(*) filter (
        where returned_users > rolling_users
    ) as classic_above_rolling,

    count(*) filter (
        where returned_users > rolling_users_14
    ) as classic_above_bounded,

    count(*) filter (
        where rolling_users_14 > rolling_users
    ) as bounded_above_rolling

from analytics.cohort_retention;



select
    count(*) filter (
        where (returned_users is null)
            <> (cohort_date + day_number > date '2019-11-30')
    ) as invalid_classic_nulls,

    count(*) filter (
        where (rolling_users is null)
            <> (cohort_date + day_number > date '2019-11-30')
    ) as invalid_rolling_nulls,

    count(*) filter (
        where (rolling_users_14 is null)
            <> (cohort_date + 14 > date '2019-11-30')
    ) as invalid_bounded_nulls

from analytics.cohort_retention;



with retention_comparison as (
    select
        *,
        lag(rolling_users) over (
            partition by cohort_date
            order by day_number
        ) as previous_rolling,

        lag(rolling_users_14) over (
            partition by cohort_date
            order by day_number
        ) as previous_bounded

    from analytics.cohort_retention
)

select
    count(*) filter (
        where rolling_users > previous_rolling
    ) as invalid_rolling_growth,

    count(*) filter (
        where rolling_users_14 > previous_bounded
    ) as invalid_bounded_growth

from retention_comparison;



select count(*) as invalid_d14
from analytics.cohort_retention
where day_number = 14
    and returned_users is distinct from rolling_users_14;



select
    (
        select count(distinct user_id)
        from analytics.session_events
    ) as source_users,

    (
        select sum(cohort_size)
        from analytics.cohort_retention
        where day_number = 0
    ) as cohort_users;



